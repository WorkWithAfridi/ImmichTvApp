import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import 'ble_remote_channel.dart';
import '../domain/pairing_crypto.dart';
import '../domain/pairing_protocol.dart';
import '../domain/pairing_service.dart';
import '../domain/phone_pairing_config.dart';
import '../domain/remote_command.dart';

/// The TV hosts the companion page on its own LAN address. The phone loads the
/// page directly from the TV and talks to that same origin, so no external web
/// host is involved.
PhonePairingService createPhonePairingService() =>
    IoPhonePairingService(selfHostedCompanion: true);

/// One phone that connected to the TV-hosted companion. Each device keeps its
/// own command sequence so several phones can control the TV at once.
class _LocalClient {
  final RemoteCommandSequence commands = RemoteCommandSequence();
  int lastInputSequence = 0;
}

class IoPhonePairingService implements PhonePairingService {
  IoPhonePairingService({
    PairingProtocol? protocol,
    Future<List<String>> Function()? addressProvider,
    Uri? companionBaseUri,
    String? companionOrigin,
    this.selfHostedCompanion = false,
    this.assetLoader,
    BleRemoteChannel? bleChannel,
  }) : _protocol = protocol ?? PairingProtocol(),
       _bleChannel = bleChannel,
       _addressProvider = addressProvider,
       _companionBaseUri =
           companionBaseUri ?? Uri.parse(PhonePairingConfig.companionUrl),
       _companionOrigin =
           companionOrigin ?? Uri.parse(PhonePairingConfig.companionUrl).origin;

  /// When true the TV serves the companion assets itself over plain HTTP and
  /// uses the local-only plaintext transport instead of the external HTTPS
  /// companion flow.
  final bool selfHostedCompanion;

  /// Injectable for tests; defaults to the bundled Flutter assets.
  final Future<List<int>> Function(String name)? assetLoader;

  static final _companionAssetTypes = <String, ContentType>{
    'index.html': ContentType('text', 'html', charset: 'utf-8'),
    'app.js': ContentType('text', 'javascript', charset: 'utf-8'),
    'styles.css': ContentType('text', 'css', charset: 'utf-8'),
    'crypto.js': ContentType('text', 'javascript', charset: 'utf-8'),
    'commands.js': ContentType('text', 'javascript', charset: 'utf-8'),
    'plain.js': ContentType('text', 'javascript', charset: 'utf-8'),
  };

  static const _maxBodyBytes = 24 * 1024;
  static const _apiPaths = {
    '/api/pair',
    '/api/status',
    '/api/input',
    '/api/command',
    '/api/disconnect',
  };
  // Live typing sends one command per pause and a held D-pad repeats about
  // six times a second; this still stops a runaway client.
  static const _maxCommandsPerWindow = 120;
  static const _commandWindow = Duration(seconds: 10);
  static const _commandResolutionTimeout = Duration(seconds: 3);

  final PairingProtocol _protocol;
  BleRemoteChannel? _bleChannel;
  BleRemoteChannel get _ble => _bleChannel ??= BleRemoteChannel();
  final Future<List<String>> Function()? _addressProvider;
  final Uri _companionBaseUri;
  final String _companionOrigin;
  final StreamController<PairingSnapshot?> _updates =
      StreamController<PairingSnapshot?>.broadcast();
  final StreamController<PhoneOnboardingInput> _onboardingInputs =
      StreamController<PhoneOnboardingInput>.broadcast();
  final StreamController<RemoteCommandRequest> _remoteCommands =
      StreamController<RemoteCommandRequest>.broadcast();
  final Map<String, RemoteCommandRequest> _pendingCommands = {};
  HttpServer? _server;
  PairingSnapshot? _snapshot;
  List<String> _allowedHosts = const [];
  PairingCryptoHandshake? _cryptoHandshake;
  PairingCryptoSession? _cryptoSession;
  final Map<String, _LocalClient> _localClients = {};
  String? _selfHostedBootstrapToken;
  PairingConnection? _activeConnection;
  Timer? _expiryTimer;
  StreamSubscription<Uint8List>? _bleMessageSubscription;
  bool _pairRequestPending = false;
  TextEntryStatus _textEntry = TextEntryStatus.inactive;
  int _commandWindowCount = 0;
  DateTime _commandWindowStart = DateTime.fromMillisecondsSinceEpoch(0);
  int _nextCommandId = 0;
  PhoneRemoteTransport _activeTransport = PhoneRemoteTransport.wifiServer;

  @override
  bool get isSupported => true;

  @override
  PairingSnapshot? get snapshot => _snapshot;

  @override
  Stream<PairingSnapshot?> get updates => _updates.stream;

  @override
  Stream<PhoneOnboardingInput> get onboardingInputs => _onboardingInputs.stream;

  @override
  Stream<RemoteCommandRequest> get remoteCommands => _remoteCommands.stream;

  @override
  TextEntryStatus get textEntry => _textEntry;

  @override
  void setTextEntry(TextEntryStatus status) {
    if (_textEntry == status) return;
    _textEntry = status;
    if (_activeTransport == PhoneRemoteTransport.bluetooth &&
        _localClients.isNotEmpty) {
      unawaited(
        _sendBleMessage({'v': 1, 'type': 'status', ...status.toJson()}),
      );
    }
  }

  Future<PairingConnection> _startBluetoothRemote() async {
    final readiness = await _ble.startHosting();
    if (readiness != BleRemoteReadiness.ready) {
      await _ble.stopHosting();
      throw PairingServiceException(switch (readiness) {
        BleRemoteReadiness.permissionDenied =>
          PairingServiceFailure.bluetoothPermissionDenied,
        BleRemoteReadiness.bluetoothOff => PairingServiceFailure.bluetoothOff,
        BleRemoteReadiness.unsupported =>
          PairingServiceFailure.bluetoothUnsupported,
        BleRemoteReadiness.unavailable => PairingServiceFailure.listenerFailed,
        BleRemoteReadiness.ready => PairingServiceFailure.listenerFailed,
      });
    }

    _expiryTimer?.cancel();
    _localClients.clear();
    final invitation = _protocol.start();
    _selfHostedBootstrapToken = invitation.bootstrapToken;
    _activeTransport = PhoneRemoteTransport.bluetooth;
    _resetCommandBudget();
    _bleMessageSubscription = _ble.messages.listen(
      (bytes) => unawaited(_handleBleMessage(bytes)),
      onError: (_) {},
    );
    final qrPayload = <String, Object?>{
      'v': 1,
      'mode': PhonePairingMode.remote.name,
      'transport': PhoneRemoteTransport.bluetooth.name,
      'sessionId': invitation.sessionId,
      'bootstrapToken': invitation.bootstrapToken,
      'serviceUuid': BleRemoteChannel.serviceUuid,
    };
    final fragment = base64Url
        .encode(utf8.encode(jsonEncode(qrPayload)))
        .replaceAll('=', '');
    final uri = Uri(scheme: 'immichtv', host: 'pair', fragment: fragment);
    _publish(_protocol.snapshot);
    _activeConnection = PairingConnection(
      invitation: invitation,
      qrUri: uri,
      manualUris: [uri],
      mode: PhonePairingMode.remote,
      transport: PhoneRemoteTransport.bluetooth,
    );
    return _activeConnection!;
  }

  Future<void> _handleBleMessage(Uint8List bytes) async {
    if (bytes.isEmpty || bytes.length > BleRemoteFrameCodec.maxMessageBytes) {
      return;
    }
    final Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(bytes, allowMalformed: false));
    } on Object {
      return;
    }
    if (decoded is! Map<String, Object?>) return;

    if (decoded['type'] == 'pair') {
      final sessionId = decoded['sessionId'];
      final bootstrapToken = decoded['bootstrapToken'];
      final snapshot = _protocol.snapshot;
      if (decoded.length != 4 ||
          decoded['v'] != 1 ||
          sessionId is! String ||
          bootstrapToken is! String ||
          snapshot == null ||
          snapshot.sessionId != sessionId ||
          bootstrapToken != _selfHostedBootstrapToken ||
          (snapshot.phase != PairingPhase.waitingForPhone &&
              snapshot.phase != PairingPhase.active)) {
        return;
      }
      try {
        if (snapshot.phase == PairingPhase.waitingForPhone) {
          _protocol.verifyBootstrapToken(
            sessionId: sessionId,
            bootstrapToken: bootstrapToken,
          );
          _protocol.requestApproval(
            sessionId: sessionId,
            bootstrapToken: bootstrapToken,
          );
          final sessionToken = base64Url
              .encode(SecurePairingEntropy().bytes(32))
              .replaceAll('=', '');
          final grant = _protocol.approve(
            sessionId: sessionId,
            sessionToken: sessionToken,
          );
          _scheduleExpiry(grant.expiresAt);
        }
        final clientToken = base64Url
            .encode(SecurePairingEntropy().bytes(32))
            .replaceAll('=', '');
        _localClients[clientToken] = _LocalClient();
        _publish(_protocol.snapshot);
        await _sendBleMessage({
          'v': 1,
          'type': 'paired',
          'sessionToken': clientToken,
          ..._textEntry.toJson(),
        });
      } on PairingProtocolException {
        // Pairing errors are intentionally indistinguishable to nearby peers.
      }
      return;
    }

    final token = decoded['sessionToken'];
    final sessionId = decoded['sessionId'];
    final client = token is String ? _localClients[token] : null;
    if (client == null ||
        sessionId != _protocol.snapshot?.sessionId ||
        decoded['type'] != 'remoteCommand' ||
        decoded['seq'] is! int ||
        _protocol.snapshot?.phase != PairingPhase.active) {
      return;
    }

    RemoteCommandRequest? request;
    try {
      if (_isRateLimited()) return;
      final payload = Map<String, Object?>.from(decoded)
        ..remove('sessionId')
        ..remove('sessionToken');
      final command = RemoteCommand.fromJson(payload);
      client.commands.accept(command);
      request = RemoteCommandRequest(
        id: 'ble:${_nextCommandId++}',
        sessionId: sessionId! as String,
        command: command,
      );
      _pendingCommands[request.id] = request;
      if (!_remoteCommands.isClosed) _remoteCommands.add(request);
      final outcome = await request.outcome.timeout(
        _commandResolutionTimeout,
        onTimeout: () => RemoteCommandOutcome.unavailable,
      );
      await _sendBleMessage({
        ...RemoteCommandAck(
          sequence: command.sequence,
          accepted: outcome == RemoteCommandOutcome.ok,
          outcome: outcome,
        ).toJson(),
        'command': command.type.name,
      });
      if (command.type == RemoteCommandType.disconnect) {
        _localClients.remove(token);
      }
    } on PairingProtocolException {
      // Sequence/token errors receive no acknowledgement and cannot dispatch.
    } on RemoteCommandException {
      // Malformed commands are dropped before reaching the app controller.
    } finally {
      if (request != null) _pendingCommands.remove(request.id);
    }
  }

  Future<void> _sendBleMessage(Map<String, Object?> message) async {
    try {
      await _ble.notifyMessage(utf8.encode(jsonEncode(message)));
    } on Object {
      // A central may disconnect between a write and its acknowledgement.
    }
  }

  @override
  Future<PairingConnection> start({
    PhonePairingMode mode = PhonePairingMode.setup,
    PhoneRemoteTransport transport = PhoneRemoteTransport.wifiServer,
  }) async {
    if (transport == PhoneRemoteTransport.bluetooth &&
        mode != PhonePairingMode.remote) {
      throw const PairingServiceException(
        PairingServiceFailure.unsupportedPlatform,
      );
    }
    final currentConnection = _activeConnection;
    final currentPhase = _snapshot?.phase;
    final canReuseSession =
        currentPhase == PairingPhase.waitingForPhone ||
        currentPhase == PairingPhase.active;
    if (currentConnection != null && canReuseSession) {
      if (transport == _activeTransport && currentConnection.mode == mode) {
        return currentConnection;
      }
      // In particular, never reuse a setup QR for a remote request: the
      // companion uses the invitation mode to choose its initial interface.
      await stop();
    }
    if (_server != null) {
      if (!selfHostedCompanion) {
        throw const PairingServiceException(
          PairingServiceFailure.listenerFailed,
        );
      }
      await stop();
    }

    if (transport == PhoneRemoteTransport.bluetooth) {
      return _startBluetoothRemote();
    }

    if (!selfHostedCompanion) {
      _validateCompanionUri();
    }
    _expiryTimer?.cancel();
    _destroyCrypto();
    _localClients.clear();
    final addresses =
        await (_addressProvider?.call() ?? _findPrivateIpv4Addresses());
    if (addresses.isEmpty) {
      throw const PairingServiceException(PairingServiceFailure.noLocalNetwork);
    }

    final invitation = _protocol.start();
    _selfHostedBootstrapToken = invitation.bootstrapToken;
    _resetCommandBudget();
    HttpServer? server;
    try {
      if (!selfHostedCompanion) {
        final handshake = await PairingCryptoSession.createForTv(
          sessionId: invitation.sessionId,
        );
        _cryptoHandshake = handshake;
      }
      final boundServer = await HttpServer.bind(
        InternetAddress.anyIPv4,
        0,
        shared: false,
      );
      server = boundServer;
      _server = boundServer;
      _allowedHosts = addresses;
      boundServer.listen(_handleRequest, onError: (_) {});

      final manualUris = addresses
          .map((address) {
            final endpoint = Uri(
              scheme: 'http',
              host: address,
              port: boundServer.port,
            );
            final invite = <String, Object?>{
              'v': PairingCryptoSession.protocolVersion,
              'sessionId': invitation.sessionId,
              if (!selfHostedCompanion)
                'bootstrapToken': invitation.bootstrapToken,
              'endpoint': endpoint.origin,
              if (!selfHostedCompanion)
                'tvPublicKey': PairingCryptoSession.encodeBytes(
                  _cryptoHandshake!.publicKeyBytes,
                ),
              'mode': mode.name,
              'transport': transport.name,
            };
            final fragment = PairingCryptoSession.encodeBytes(
              utf8.encode(jsonEncode(invite)),
            );
            final base = selfHostedCompanion
                ? Uri(
                    scheme: 'http',
                    host: address,
                    port: boundServer.port,
                    path: '/',
                  )
                : _companionBaseUri;
            return base.replace(fragment: fragment);
          })
          .toList(growable: false);
      final qrUri = manualUris.first;
      if (!selfHostedCompanion) {
        _scheduleExpiry(invitation.expiresAt);
      }
      _publish(_protocol.snapshot);
      _activeConnection = PairingConnection(
        invitation: invitation,
        qrUri: qrUri,
        manualUris: manualUris,
        mode: mode,
        transport: transport,
      );
      _activeTransport = transport;
      return _activeConnection!;
    } catch (_) {
      _protocol.stop();
      _cryptoHandshake?.destroy();
      _cryptoHandshake = null;
      _server = null;
      _activeConnection = null;
      _allowedHosts = const [];
      await server?.close(force: true);
      throw const PairingServiceException(PairingServiceFailure.listenerFailed);
    }
  }

  @override
  PairingSnapshot approve() {
    final sessionId = _snapshot?.sessionId;
    if (sessionId == null) {
      throw const PairingProtocolException(PairingFailure.noSession);
    }
    if (selfHostedCompanion) {
      // Already approved when the server started; nothing to do on TV.
      return _publish(_protocol.snapshot)!;
    }
    final cryptoSession = _cryptoSession;
    if (cryptoSession == null) {
      throw const PairingServiceException(PairingServiceFailure.listenerFailed);
    }
    final grant = _protocol.approve(
      sessionId: sessionId,
      sessionToken: PairingCryptoSession.encodeBytes(
        cryptoSession.sessionToken,
      ),
    );
    _scheduleExpiry(grant.expiresAt);
    return _publish(_protocol.snapshot)!;
  }

  @override
  PairingSnapshot deny() {
    final sessionId = _snapshot?.sessionId;
    if (sessionId == null) {
      throw const PairingProtocolException(PairingFailure.noSession);
    }
    _protocol.deny(sessionId: sessionId);
    _localClients.clear();
    _destroyCrypto();
    _expiryTimer?.cancel();
    return _publish(_protocol.snapshot)!;
  }

  @override
  void resolveRemoteCommand(
    RemoteCommandRequest request,
    RemoteCommandOutcome outcome,
  ) {
    if (!identical(_pendingCommands[request.id], request)) return;
    _pendingCommands.remove(request.id);
    request.complete(outcome);
  }

  @override
  Future<void> stop() async {
    _expiryTimer?.cancel();
    _protocol.stop();
    _publish(_protocol.snapshot);
    _localClients.clear();
    _selfHostedBootstrapToken = null;
    _destroyCrypto();
    _completePendingCommands(RemoteCommandOutcome.unavailable);
    final server = _server;
    _server = null;
    _activeConnection = null;
    _allowedHosts = const [];
    await server?.close(force: true);
    await _bleMessageSubscription?.cancel();
    _bleMessageSubscription = null;
    if (_activeTransport == PhoneRemoteTransport.bluetooth) {
      await _ble.stopHosting();
    }
    _activeTransport = PhoneRemoteTransport.wifiServer;
  }

  @override
  Future<void> dispose() async {
    await stop();
    await _bleChannel?.dispose();
    await _updates.close();
    await _onboardingInputs.close();
    await _remoteCommands.close();
  }

  Future<void> _handleRequest(HttpRequest request) async {
    _applySecurityHeaders(request.response);
    if (!_isAllowedHost(request)) {
      await _respond(request.response, HttpStatus.forbidden, {
        'error': 'forbidden',
      });
      return;
    }

    if (selfHostedCompanion) {
      // The page and the API share one origin, so no CORS or Origin check is
      // needed. GET requests serve the bundled companion files.
      if (request.method == 'GET' && !request.uri.hasQuery) {
        await _serveCompanionAsset(request);
        return;
      }
    } else {
      if (!_isAllowedOrigin(request)) {
        await _respond(request.response, HttpStatus.forbidden, {
          'error': 'origin',
        });
        return;
      }
      _applyCorsHeaders(request.response);
    }

    if (request.method == 'OPTIONS') {
      if (selfHostedCompanion) {
        await _respond(request.response, HttpStatus.notFound, {
          'error': 'not_found',
        });
        return;
      }
      if (!_apiPaths.contains(request.uri.path) ||
          request.uri.hasQuery ||
          request.headers.value('access-control-request-method') != 'POST' ||
          request.headers
                  .value('access-control-request-headers')
                  ?.toLowerCase() !=
              'content-type') {
        await _respond(request.response, HttpStatus.forbidden, {
          'error': 'preflight',
        });
        return;
      }
      request.response.statusCode = HttpStatus.noContent;
      await request.response.close();
      return;
    }
    if (request.method != 'POST' ||
        !_apiPaths.contains(request.uri.path) ||
        request.uri.hasQuery) {
      await _respond(request.response, HttpStatus.notFound, {
        'error': 'not_found',
      });
      return;
    }
    if (request.headers.contentType?.mimeType != 'application/json') {
      await _respond(request.response, HttpStatus.unsupportedMediaType, {
        'error': 'content_type',
      });
      return;
    }

    final Map<String, Object?> body;
    try {
      body = await _readJsonBody(request);
    } on Object {
      await _respond(request.response, HttpStatus.badRequest, {
        'error': 'invalid_message',
      });
      return;
    }

    if (selfHostedCompanion) {
      switch (request.uri.path) {
        case '/api/pair':
          await _handlePlainPairRequest(request.response, body);
        case '/api/status':
          await _handlePlainStatusRequest(request.response, body);
        case '/api/input':
          await _handlePlainInputRequest(request.response, body);
        case '/api/command':
          await _handlePlainCommandRequest(request.response, body);
        case '/api/disconnect':
          await _handlePlainDisconnectRequest(request.response, body);
      }
      return;
    }

    switch (request.uri.path) {
      case '/api/pair':
        await _handlePairRequest(request.response, body);
      case '/api/status':
        await _handleStatusRequest(request.response, body);
      case '/api/input':
        await _handleInputRequest(request.response, body);
      case '/api/command':
        await _handleCommandRequest(request.response, body);
    }
  }

  Future<void> _serveCompanionAsset(HttpRequest request) async {
    final path = request.uri.path;
    final name = path == '/' || path == '/index.html'
        ? 'index.html'
        : path.startsWith('/')
        ? path.substring(1)
        : '';
    final contentType = _companionAssetTypes[name];
    if (contentType == null) {
      await _respond(request.response, HttpStatus.notFound, {
        'error': 'not_found',
      });
      return;
    }
    try {
      final loader = assetLoader;
      final bytes = loader != null
          ? await loader(name)
          : await _loadBundledAsset(name);
      request.response.statusCode = HttpStatus.ok;
      request.response.headers.contentType = contentType;
      request.response.add(bytes);
      await request.response.close();
    } on Object {
      await _respond(request.response, HttpStatus.notFound, {
        'error': 'not_found',
      });
    }
  }

  Future<List<int>> _loadBundledAsset(String name) async {
    final data = await rootBundle.load('phone_companion/$name');
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  }

  Future<void> _handlePlainPairRequest(
    HttpResponse response,
    Map<String, Object?> body,
  ) async {
    // Scanning the QR connects immediately. Every phone gets its own token and
    // sequence counter, so several devices can control the TV at the same time.
    final sessionId = body['sessionId'];
    final snapshot = _protocol.snapshot;
    if (body.length != 1 ||
        sessionId is! String ||
        snapshot == null ||
        snapshot.sessionId != sessionId ||
        (snapshot.phase != PairingPhase.waitingForPhone &&
            snapshot.phase != PairingPhase.active)) {
      await _respond(response, HttpStatus.forbidden, {
        'error': 'connect_unavailable',
      });
      return;
    }
    final token = base64Url
        .encode(SecurePairingEntropy().bytes(32))
        .replaceAll('=', '');
    _localClients[token] = _LocalClient();
    if (snapshot.phase == PairingPhase.waitingForPhone) {
      // First scan activates the session. There is no TV-side approval step.
      _protocol.requestApproval(
        sessionId: sessionId,
        bootstrapToken: _selfHostedBootstrapToken ?? '',
      );
      _protocol.approve(sessionId: sessionId);
      _publish(_protocol.snapshot);
    }
    await _respond(response, HttpStatus.ok, {
      'phase': PairingPhase.active.name,
      'sessionToken': token,
      'clients': _localClients.length,
    });
  }

  Future<void> _handlePlainDisconnectRequest(
    HttpResponse response,
    Map<String, Object?> body,
  ) async {
    final token = body['sessionToken'];
    if (token is! String || !_localClients.containsKey(token)) {
      await _respond(response, HttpStatus.notFound, {
        'error': 'session_not_found',
      });
      return;
    }
    _localClients.remove(token);
    await _respond(response, HttpStatus.ok, {
      'disconnected': true,
      'clients': _localClients.length,
    });
  }

  Future<void> _handlePlainStatusRequest(
    HttpResponse response,
    Map<String, Object?> body,
  ) async {
    final sessionId = body['sessionId'];
    final token = body['sessionToken'];
    final snapshot = _protocol.snapshot;
    if (sessionId is! String ||
        token is! String ||
        snapshot == null ||
        snapshot.sessionId != sessionId ||
        !_localClients.containsKey(token)) {
      await _respond(response, HttpStatus.forbidden, {
        'error': 'session_not_found',
      });
      return;
    }
    await _respond(response, HttpStatus.ok, {
      'phase': PairingPhase.active.name,
      'clients': _localClients.length,
      ..._textEntry.toJson(),
    });
  }

  Future<void> _handlePlainInputRequest(
    HttpResponse response,
    Map<String, Object?> body,
  ) async {
    final token = body['sessionToken'];
    final sequence = body['seq'];
    final client = token is String ? _localClients[token] : null;
    if (client == null ||
        sequence is! int ||
        sequence <= client.lastInputSequence) {
      await _respond(response, HttpStatus.forbidden, {
        'error': 'invalid_message',
      });
      return;
    }
    try {
      final payload = Map<String, Object?>.from(body)
        ..remove('sessionId')
        ..remove('sessionToken')
        ..remove('seq');
      final input = PhoneOnboardingInput.fromJson(payload);
      client.lastInputSequence = sequence;
      // The companion shares one sequence counter between setup input and
      // remote commands. Keep the command watermark in step so the first
      // command after a successful setup is not rejected as a sequence gap.
      client.commands.advanceTo(sequence);
      if (!_onboardingInputs.isClosed) _onboardingInputs.add(input);
      await _respond(response, HttpStatus.ok, {'accepted': true});
    } on PairingProtocolException catch (error) {
      await _respond(response, HttpStatus.badRequest, {
        'error': error.failure.name,
      });
    } on Object {
      await _respond(response, HttpStatus.badRequest, {
        'error': 'invalid_message',
      });
    }
  }

  Future<void> _handlePlainCommandRequest(
    HttpResponse response,
    Map<String, Object?> body,
  ) async {
    final sessionId = _snapshot?.sessionId ?? '';
    final token = body['sessionToken'];
    final client = token is String ? _localClients[token] : null;
    if (client == null || _protocol.snapshot?.phase != PairingPhase.active) {
      await _respond(response, HttpStatus.forbidden, {
        'error': 'no_active_session',
      });
      return;
    }

    RemoteCommandRequest? request;
    try {
      if (_isRateLimited()) {
        await _respond(response, HttpStatus.tooManyRequests, {
          'error': 'rate_limited',
        });
        return;
      }
      final payload = Map<String, Object?>.from(body)
        ..remove('sessionId')
        ..remove('sessionToken');
      final command = RemoteCommand.fromJson(payload);
      client.commands.accept(command);
      request = RemoteCommandRequest(
        id: '$sessionId:${_nextCommandId++}',
        sessionId: sessionId,
        command: command,
      );
      _pendingCommands[request.id] = request;
      if (!_remoteCommands.isClosed) _remoteCommands.add(request);
      final outcome = await request.outcome.timeout(
        _commandResolutionTimeout,
        onTimeout: () => RemoteCommandOutcome.unavailable,
      );
      final ack = RemoteCommandAck(
        sequence: command.sequence,
        accepted: outcome == RemoteCommandOutcome.ok,
        outcome: outcome,
      );
      if (command.type == RemoteCommandType.disconnect) {
        _localClients.remove(token);
        await _respond(response, HttpStatus.ok, ack.toJson());
        return;
      }
      await _respond(response, HttpStatus.ok, ack.toJson());
    } on PairingProtocolException catch (error) {
      final status = error.failure == PairingFailure.rateLimited
          ? HttpStatus.tooManyRequests
          : HttpStatus.forbidden;
      await _respond(response, status, {'error': error.failure.name});
    } on RemoteCommandException catch (error) {
      await _respond(response, HttpStatus.badRequest, {
        'error': error.failure.name,
      });
    } on Object {
      await _respond(response, HttpStatus.badRequest, {
        'error': 'invalid_message',
      });
    } finally {
      if (request != null) _pendingCommands.remove(request.id);
    }
  }

  Future<void> _handlePairRequest(
    HttpResponse response,
    Map<String, Object?> body,
  ) async {
    final sessionId = body['sessionId'];
    final token = body['bootstrapToken'];
    final phonePublicKey = body['phonePublicKey'];
    if (body.length != 3 ||
        sessionId is! String ||
        token is! String ||
        phonePublicKey is! String) {
      await _respond(response, HttpStatus.badRequest, {
        'error': 'invalid_message',
      });
      return;
    }
    if (_pairRequestPending) {
      await _respond(response, HttpStatus.conflict, {'error': 'pairing_busy'});
      return;
    }
    _pairRequestPending = true;
    PairingCryptoSession? cryptoSession;
    try {
      _protocol.verifyBootstrapToken(
        sessionId: sessionId,
        bootstrapToken: token,
      );
      final handshake = _cryptoHandshake;
      if (handshake == null || handshake.sessionId != sessionId) {
        await _respond(response, HttpStatus.conflict, {
          'error': 'pairing_unavailable',
        });
        return;
      }
      cryptoSession = await PairingCryptoSession.deriveForTv(
        sessionId: sessionId,
        tvHandshake: handshake,
        phonePublicKeyBytes: PairingCryptoSession.decodeBytes(phonePublicKey),
      );
      final code = await cryptoSession.approvalCode();
      final snapshot = _protocol.requestApproval(
        sessionId: sessionId,
        bootstrapToken: token,
        verificationCode: code,
      );
      _cryptoSession = cryptoSession;
      _cryptoHandshake = null;
      _publish(snapshot);
      await _respond(response, HttpStatus.ok, {'phase': snapshot.phase.name});
    } on PairingProtocolException catch (error) {
      if (cryptoSession != null) {
        _cryptoHandshake = null;
        cryptoSession.destroy();
      }
      final status = error.failure == PairingFailure.rateLimited
          ? HttpStatus.tooManyRequests
          : HttpStatus.forbidden;
      await _respond(response, status, {'error': error.failure.name});
    } on PairingCryptoException catch (error) {
      await _respond(response, HttpStatus.badRequest, {'error': error.code});
    } on Object {
      await _respond(response, HttpStatus.badRequest, {
        'error': 'invalid_message',
      });
    } finally {
      _pairRequestPending = false;
    }
  }

  Future<void> _handleStatusRequest(
    HttpResponse response,
    Map<String, Object?> body,
  ) async {
    final sessionId = body['sessionId'];
    final snapshot = _protocol.snapshot;
    if (sessionId is! String ||
        snapshot == null ||
        snapshot.sessionId != sessionId) {
      await _respond(response, HttpStatus.notFound, {
        'error': 'session_not_found',
      });
      return;
    }
    _publish(snapshot);
    await _respond(response, HttpStatus.ok, {
      'phase': snapshot.phase.name,
      ..._textEntry.toJson(),
    });
  }

  Future<void> _handleInputRequest(
    HttpResponse response,
    Map<String, Object?> body,
  ) async {
    final PairingCryptoSession? cryptoSession = _cryptoSession;
    final sessionId = body['sessionId'];
    final sequence = body['seq'];
    if (cryptoSession == null) {
      await _respond(response, HttpStatus.badRequest, {
        'error': 'invalid_message',
      });
      return;
    }
    if (sessionId is! String || sessionId != cryptoSession.sessionId) {
      await _respond(response, HttpStatus.badRequest, {
        'error': 'invalid_message',
      });
      return;
    }
    if (sequence is! int || body['type'] != 'onboardingInput') {
      _revokeCryptoSession();
      await _respond(response, HttpStatus.badRequest, {
        'error': 'invalid_message',
      });
      return;
    }

    try {
      final sessionToken = PairingCryptoSession.encodeBytes(
        cryptoSession.sessionToken,
      );
      _protocol.requireActiveSession(
        sessionId: sessionId,
        sessionToken: sessionToken,
      );
      final message = EncryptedPairingMessage.fromJson(body);
      final plaintext = await cryptoSession.decryptFromPhone(message);
      _protocol.acceptSequence(
        sessionId: sessionId,
        sessionToken: sessionToken,
        sequence: sequence,
      );
      try {
        final decoded = jsonDecode(utf8.decode(plaintext));
        if (decoded is! Map<String, Object?>) {
          throw const PairingProtocolException(PairingFailure.invalidMessage);
        }
        final input = PhoneOnboardingInput.fromJson(decoded);
        if (!_onboardingInputs.isClosed) _onboardingInputs.add(input);
      } finally {
        plaintext.fillRange(0, plaintext.length, 0);
      }
      // Publish the advanced sequence so a controller that continues this
      // session as a remote does not reject the next command as a gap.
      _publish(_protocol.snapshot);
      await _respond(response, HttpStatus.ok, {'accepted': true});
    } on PairingCryptoException catch (error) {
      _revokeCryptoSession();
      await _respond(response, HttpStatus.badRequest, {'error': error.code});
    } on PairingProtocolException catch (error) {
      if (error.failure == PairingFailure.invalidMessage ||
          error.failure == PairingFailure.invalidSequence ||
          error.failure == PairingFailure.replayedMessage) {
        _revokeCryptoSession();
      }
      final status = error.failure == PairingFailure.rateLimited
          ? HttpStatus.tooManyRequests
          : HttpStatus.forbidden;
      await _respond(response, status, {'error': error.failure.name});
    } on FormatException {
      _revokeCryptoSession();
      await _respond(response, HttpStatus.badRequest, {
        'error': 'invalid_message',
      });
    } on Object {
      _revokeCryptoSession();
      await _respond(response, HttpStatus.badRequest, {
        'error': 'invalid_message',
      });
    }
  }

  Future<void> _handleCommandRequest(
    HttpResponse response,
    Map<String, Object?> body,
  ) async {
    final cryptoSession = _cryptoSession;
    final snapshot = _protocol.snapshot;
    if (cryptoSession == null ||
        snapshot == null ||
        snapshot.phase != PairingPhase.active) {
      await _respond(response, HttpStatus.forbidden, {
        'error': 'no_active_session',
      });
      return;
    }
    final sessionId = body['sessionId'];
    if (sessionId is! String || sessionId != cryptoSession.sessionId) {
      await _respond(response, HttpStatus.badRequest, {
        'error': 'invalid_message',
      });
      return;
    }
    if (body['type'] != 'remoteCommand' || body['seq'] is! int) {
      _revokeCryptoSession();
      await _respond(response, HttpStatus.badRequest, {
        'error': 'invalid_message',
      });
      return;
    }

    RemoteCommandRequest? request;
    try {
      if (_isRateLimited()) {
        await _respond(response, HttpStatus.tooManyRequests, {
          'error': 'rate_limited',
        });
        return;
      }
      final sessionToken = PairingCryptoSession.encodeBytes(
        cryptoSession.sessionToken,
      );
      final message = EncryptedPairingMessage.fromJson(body);
      final plaintext = await cryptoSession.decryptFromPhone(message);
      try {
        _protocol.requireActiveSession(
          sessionId: sessionId,
          sessionToken: sessionToken,
        );
        _protocol.acceptSequence(
          sessionId: sessionId,
          sessionToken: sessionToken,
          sequence: message.sequence,
        );
        final decoded = jsonDecode(utf8.decode(plaintext));
        if (decoded is! Map<String, Object?>) {
          throw const PairingProtocolException(PairingFailure.invalidMessage);
        }
        final command = RemoteCommand.fromJson(decoded);
        if (command.sequence != message.sequence) {
          throw const PairingProtocolException(PairingFailure.invalidMessage);
        }
        request = RemoteCommandRequest(
          id: '$sessionId:${_nextCommandId++}',
          sessionId: sessionId,
          command: command,
        );
        _pendingCommands[request.id] = request;
        if (!_remoteCommands.isClosed) _remoteCommands.add(request);
      } finally {
        plaintext.fillRange(0, plaintext.length, 0);
      }

      final outcome = await request.outcome.timeout(
        _commandResolutionTimeout,
        onTimeout: () => RemoteCommandOutcome.unavailable,
      );
      final ack = RemoteCommandAck(
        sequence: request.command.sequence,
        accepted: outcome == RemoteCommandOutcome.ok,
        outcome: outcome,
      );
      final encrypted = await cryptoSession.encryptToPhone(
        type: 'ack',
        plaintext: utf8.encode(jsonEncode(ack.toJson())),
      );
      await _respond(response, HttpStatus.ok, encrypted.toJson());
      if (request.command.type == RemoteCommandType.disconnect) {
        await stop();
      }
    } on PairingCryptoException catch (error) {
      _revokeCryptoSession();
      await _respond(response, HttpStatus.badRequest, {'error': error.code});
    } on PairingProtocolException catch (error) {
      if (error.failure == PairingFailure.invalidMessage ||
          error.failure == PairingFailure.invalidSequence ||
          error.failure == PairingFailure.replayedMessage ||
          error.failure == PairingFailure.invalidCredential) {
        _revokeCryptoSession();
      }
      final status = error.failure == PairingFailure.rateLimited
          ? HttpStatus.tooManyRequests
          : HttpStatus.forbidden;
      await _respond(response, status, {'error': error.failure.name});
    } on RemoteCommandException catch (error) {
      _revokeCryptoSession();
      await _respond(response, HttpStatus.badRequest, {
        'error': error.failure.name,
      });
    } on FormatException {
      _revokeCryptoSession();
      await _respond(response, HttpStatus.badRequest, {
        'error': 'invalid_message',
      });
    } on Object {
      _revokeCryptoSession();
      await _respond(response, HttpStatus.badRequest, {
        'error': 'invalid_message',
      });
    } finally {
      if (request != null) _pendingCommands.remove(request.id);
    }
  }

  bool _isRateLimited() {
    final now = DateTime.now();
    if (now.difference(_commandWindowStart) >= _commandWindow) {
      _resetCommandBudget();
    }
    _commandWindowCount++;
    return _commandWindowCount > _maxCommandsPerWindow;
  }

  void _resetCommandBudget() {
    _commandWindowCount = 0;
    _commandWindowStart = DateTime.now();
  }

  void _completePendingCommands(RemoteCommandOutcome outcome) {
    final pending = _pendingCommands.values.toList(growable: false);
    _pendingCommands.clear();
    for (final request in pending) {
      request.complete(outcome);
    }
  }

  Future<Map<String, Object?>> _readJsonBody(HttpRequest request) async {
    if (request.contentLength > _maxBodyBytes) {
      throw const FormatException('Request too large.');
    }
    final bytes = <int>[];
    await for (final chunk in request) {
      if (bytes.length + chunk.length > _maxBodyBytes) {
        throw const FormatException('Request too large.');
      }
      bytes.addAll(chunk);
    }
    final decoded = jsonDecode(utf8.decode(bytes));
    if (decoded is! Map<String, Object?>) {
      throw const FormatException('Expected a JSON object.');
    }
    return decoded;
  }

  bool _isAllowedHost(HttpRequest request) {
    final authority = request.headers.host;
    final port = _server?.port;
    if (authority == null || port == null) return false;
    final uri = Uri.tryParse('http://$authority');
    if (uri == null || uri.host.isEmpty || uri.userInfo.isNotEmpty) {
      return false;
    }
    // Some embedded HTTP clients omit the non-default port from Host. The
    // socket's local port is authoritative; keep the hostname allowlist exact.
    return request.connectionInfo?.localPort == port &&
        (uri.port == port || uri.port == 80) &&
        _allowedHosts.contains(uri.host);
  }

  bool _isAllowedOrigin(HttpRequest request) =>
      request.headers.value('origin') == _companionOrigin;

  void _applyCorsHeaders(HttpResponse response) {
    response.headers
      ..set('access-control-allow-origin', _companionOrigin)
      ..set('access-control-allow-methods', 'POST, OPTIONS')
      ..set('access-control-allow-headers', 'content-type')
      ..set('access-control-max-age', '120')
      ..set('vary', 'Origin');
  }

  void _applySecurityHeaders(HttpResponse response) {
    response.headers
      ..set('x-content-type-options', 'nosniff')
      ..set('referrer-policy', 'no-referrer')
      ..set(HttpHeaders.cacheControlHeader, 'no-store, max-age=0')
      ..set('x-frame-options', 'DENY');
  }

  void _validateCompanionUri() {
    if (_companionBaseUri.scheme != 'https' ||
        _companionBaseUri.host.isEmpty ||
        _companionBaseUri.userInfo.isNotEmpty ||
        _companionBaseUri.query.isNotEmpty ||
        _companionBaseUri.hasFragment ||
        _companionBaseUri.origin != _companionOrigin) {
      throw const PairingServiceException(
        PairingServiceFailure.companionUnavailable,
      );
    }
  }

  void _scheduleExpiry(DateTime expiresAt) {
    _expiryTimer?.cancel();
    final delay = expiresAt.difference(DateTime.now());
    _expiryTimer = Timer(delay.isNegative ? Duration.zero : delay, () {
      final snapshot = _protocol.snapshot;
      _publish(snapshot);
      if (snapshot == null ||
          snapshot.phase == PairingPhase.expired ||
          snapshot.phase == PairingPhase.revoked) {
        _destroyCrypto();
        _completePendingCommands(RemoteCommandOutcome.unavailable);
        return;
      }
      _scheduleExpiry(snapshot.expiresAt);
    });
  }

  void _destroyCrypto() {
    _cryptoHandshake?.destroy();
    _cryptoHandshake = null;
    _cryptoSession?.destroy();
    _cryptoSession = null;
  }

  void _revokeCryptoSession() {
    final sessionId = _cryptoSession?.sessionId;
    if (sessionId != null) {
      try {
        _protocol.revoke(sessionId: sessionId);
      } on PairingProtocolException {
        // Expiry or shutdown can race a malformed request; still clear keys.
      }
    }
    _expiryTimer?.cancel();
    _localClients.clear();
    _destroyCrypto();
    _completePendingCommands(RemoteCommandOutcome.invalid);
    _publish(_protocol.snapshot);
  }

  Future<void> _respond(
    HttpResponse response,
    int status,
    Map<String, Object?> body,
  ) async {
    response.statusCode = status;
    response.headers.contentType = ContentType.json;
    response.write(jsonEncode(body));
    await response.close();
  }

  PairingSnapshot? _publish(PairingSnapshot? snapshot) {
    _snapshot = snapshot;
    if (!_updates.isClosed) _updates.add(snapshot);
    return snapshot;
  }

  Future<List<String>> _findPrivateIpv4Addresses() async {
    final interfaces = await NetworkInterface.list(
      type: InternetAddressType.IPv4,
      includeLoopback: false,
      includeLinkLocal: false,
    );
    final addresses = <String>{};
    for (final interface in interfaces) {
      for (final address in interface.addresses) {
        if (_isPrivateIpv4(address)) addresses.add(address.address);
      }
    }
    return addresses.toList(growable: false)..sort();
  }

  bool _isPrivateIpv4(InternetAddress address) {
    final parts = address.rawAddress;
    return parts.length == 4 &&
        (parts[0] == 10 ||
            (parts[0] == 172 && parts[1] >= 16 && parts[1] <= 31) ||
            (parts[0] == 192 && parts[1] == 168));
  }
}
