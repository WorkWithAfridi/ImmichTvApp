import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../domain/remote_command.dart';

enum PhoneRemoteClientFailure {
  invalidInvitation,
  pairingRejected,
  disconnected,
  invalidResponse,
  requestFailed,
}

class PhoneRemoteClientException implements Exception {
  const PhoneRemoteClientException(this.failure);

  final PhoneRemoteClientFailure failure;

  @override
  String toString() => 'PhoneRemoteClientException($failure)';
}

/// A validated QR invitation for a TV-hosted Wi-Fi remote session.
class PhoneRemoteInvitation {
  const PhoneRemoteInvitation({
    required this.endpoint,
    required this.sessionId,
  });

  final Uri endpoint;
  final String sessionId;

  factory PhoneRemoteInvitation.parse(String qrValue) {
    try {
      final qrUri = Uri.parse(qrValue);
      if (qrUri.scheme != 'http' ||
          qrUri.userInfo.isNotEmpty ||
          qrUri.hasQuery ||
          qrUri.port < 1 ||
          (qrUri.path.isNotEmpty && qrUri.path != '/')) {
        throw const PhoneRemoteClientException(
          PhoneRemoteClientFailure.invalidInvitation,
        );
      }

      final host = qrUri.host.toLowerCase();
      if (!_isPrivateIpv4(host) && !host.endsWith('.local')) {
        throw const PhoneRemoteClientException(
          PhoneRemoteClientFailure.invalidInvitation,
        );
      }

      final decoded = utf8.decode(
        base64Url.decode(base64Url.normalize(qrUri.fragment)),
        allowMalformed: false,
      );
      final payload = jsonDecode(decoded);
      if (payload is! Map<String, dynamic> ||
          payload['v'] != 1 ||
          payload['mode'] != 'remote' ||
          (payload['transport'] != null &&
              payload['transport'] != 'wifiServer') ||
          payload['sessionId'] is! String ||
          payload['endpoint'] is! String) {
        throw const PhoneRemoteClientException(
          PhoneRemoteClientFailure.invalidInvitation,
        );
      }

      final sessionId = payload['sessionId']! as String;
      if (sessionId.isEmpty ||
          sessionId.length > 128 ||
          !RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(sessionId)) {
        throw const PhoneRemoteClientException(
          PhoneRemoteClientFailure.invalidInvitation,
        );
      }

      final endpoint = Uri.parse(payload['endpoint']! as String);
      if (endpoint.scheme != 'http' ||
          endpoint.userInfo.isNotEmpty ||
          endpoint.hasQuery ||
          endpoint.hasFragment ||
          endpoint.path.isNotEmpty ||
          endpoint.host.toLowerCase() != host ||
          endpoint.port != qrUri.port) {
        throw const PhoneRemoteClientException(
          PhoneRemoteClientFailure.invalidInvitation,
        );
      }

      return PhoneRemoteInvitation(endpoint: endpoint, sessionId: sessionId);
    } on PhoneRemoteClientException {
      rethrow;
    } on Object {
      throw const PhoneRemoteClientException(
        PhoneRemoteClientFailure.invalidInvitation,
      );
    }
  }

  static bool _isPrivateIpv4(String host) {
    final parts = host.split('.');
    if (parts.length != 4) return false;
    final octets = parts.map(int.tryParse).toList(growable: false);
    if (octets.any((part) => part == null || part < 0 || part > 255)) {
      return false;
    }
    final first = octets[0]!;
    final second = octets[1]!;
    return first == 10 ||
        (first == 172 && second >= 16 && second <= 31) ||
        (first == 192 && second == 168);
  }
}

class PhoneRemoteStatus {
  const PhoneRemoteStatus({
    required this.isConnected,
    required this.isTextEntryActive,
  });

  final bool isConnected;
  final bool isTextEntryActive;
}

/// Minimal injectable HTTP boundary used by the native remote client.
abstract interface class PhoneRemoteHttpTransport {
  Future<Map<String, Object?>> post(
    Uri uri,
    Map<String, Object?> body, {
    required Duration timeout,
  });

  void close();
}

class IoPhoneRemoteHttpTransport implements PhoneRemoteHttpTransport {
  IoPhoneRemoteHttpTransport({HttpClient? client})
    : _client = client ?? HttpClient();

  final HttpClient _client;

  @override
  Future<Map<String, Object?>> post(
    Uri uri,
    Map<String, Object?> body, {
    required Duration timeout,
  }) async {
    final request = await _client.postUrl(uri).timeout(timeout);
    request.headers.contentType = ContentType.json;
    request.headers.set(HttpHeaders.cacheControlHeader, 'no-store');
    request.followRedirects = false;
    request.add(utf8.encode(jsonEncode(body)));
    final response = await request.close().timeout(timeout);
    final responseText = await response
        .transform(utf8.decoder)
        .join()
        .timeout(timeout);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw const PhoneRemoteClientException(
        PhoneRemoteClientFailure.requestFailed,
      );
    }
    final decoded = jsonDecode(responseText);
    if (decoded is! Map<String, Object?>) {
      throw const PhoneRemoteClientException(
        PhoneRemoteClientFailure.invalidResponse,
      );
    }
    return decoded;
  }

  @override
  void close() => _client.close(force: true);
}

/// Native app client for the TV's local HTTP remote endpoint.
///
/// The bearer token is held in memory only. Sequence numbers advance before
/// each request so a timeout can never cause a command to be replayed.
class PhoneRemoteClient {
  PhoneRemoteClient({
    PhoneRemoteHttpTransport? transport,
    this.requestTimeout = const Duration(seconds: 4),
    this.pollInterval = const Duration(milliseconds: 500),
  }) : _transport = transport ?? IoPhoneRemoteHttpTransport();

  final PhoneRemoteHttpTransport _transport;
  final Duration requestTimeout;
  final Duration pollInterval;
  final StreamController<PhoneRemoteStatus> _statusController =
      StreamController<PhoneRemoteStatus>.broadcast();
  PhoneRemoteInvitation? _invitation;
  String? _sessionToken;
  Timer? _pollTimer;
  int _sequence = 0;
  bool _disposed = false;
  PhoneRemoteStatus _status = const PhoneRemoteStatus(
    isConnected: false,
    isTextEntryActive: false,
  );

  Stream<PhoneRemoteStatus> get statusUpdates => _statusController.stream;
  PhoneRemoteStatus get status => _status;
  bool get isConnected => _sessionToken != null;

  Future<void> connect(String qrValue) async {
    _requireNotDisposed();
    await disconnect();
    final invitation = PhoneRemoteInvitation.parse(qrValue);
    final response = await _post(invitation, '/api/pair', {
      'sessionId': invitation.sessionId,
    });
    final token = response['sessionToken'];
    if (response['phase'] != 'active' ||
        token is! String ||
        token.length < 32 ||
        token.length > 256) {
      throw const PhoneRemoteClientException(
        PhoneRemoteClientFailure.pairingRejected,
      );
    }
    _invitation = invitation;
    _sessionToken = token;
    _sequence = 0;
    _setStatus(
      const PhoneRemoteStatus(isConnected: true, isTextEntryActive: false),
    );
    await refreshStatus();
    _pollTimer = Timer.periodic(pollInterval, (_) {
      unawaited(refreshStatus().then<void>((_) {}, onError: (Object _) {}));
    });
  }

  Future<RemoteCommandAck> sendCommand({
    required String command,
    String? direction,
    String? text,
    int? seconds,
  }) async {
    final invitation = _invitation;
    final token = _sessionToken;
    if (invitation == null || token == null) {
      throw const PhoneRemoteClientException(
        PhoneRemoteClientFailure.disconnected,
      );
    }
    final sequence = ++_sequence;
    final payload = <String, Object?>{
      'v': RemoteCommand.protocolVersion,
      'type': 'remoteCommand',
      'seq': sequence,
      'command': command,
    };
    switch (command) {
      case 'navigate':
        if (!const {'up', 'down', 'left', 'right'}.contains(direction)) {
          throw const PhoneRemoteClientException(
            PhoneRemoteClientFailure.invalidResponse,
          );
        }
        payload['direction'] = direction;
      case 'textInput':
        if (text == null ||
            text.isEmpty ||
            text.length > RemoteCommand.maxTextLength) {
          throw const PhoneRemoteClientException(
            PhoneRemoteClientFailure.invalidResponse,
          );
        }
        payload['text'] = text;
      case 'seekBy':
        if (seconds == null ||
            seconds == 0 ||
            seconds.abs() > RemoteCommand.maxSeekSeconds) {
          throw const PhoneRemoteClientException(
            PhoneRemoteClientFailure.invalidResponse,
          );
        }
        payload['seconds'] = seconds;
      case 'select':
      case 'back':
      case 'backspace':
      case 'clearText':
      case 'submitText':
      case 'togglePlayback':
      case 'disconnect':
        break;
      default:
        throw const PhoneRemoteClientException(
          PhoneRemoteClientFailure.invalidResponse,
        );
    }
    final response = await _post(invitation, '/api/command', {
      'sessionId': invitation.sessionId,
      'sessionToken': token,
      ...payload,
    });
    final ack = _parseAck(response);
    if (command == 'disconnect') {
      _clearConnection();
    }
    return ack;
  }

  Future<PhoneRemoteStatus> refreshStatus() async {
    final invitation = _invitation;
    final token = _sessionToken;
    if (invitation == null || token == null) {
      return _status;
    }
    try {
      final response = await _post(invitation, '/api/status', {
        'sessionId': invitation.sessionId,
        'sessionToken': token,
      });
      if (response['phase'] != 'active') {
        _clearConnection();
        return _status;
      }
      final status = PhoneRemoteStatus(
        isConnected: true,
        isTextEntryActive: response['textEntryActive'] == true,
      );
      _setStatus(status);
      return status;
    } on Object {
      _clearConnection();
      rethrow;
    }
  }

  Future<void> disconnect() async {
    final invitation = _invitation;
    final token = _sessionToken;
    if (invitation != null && token != null) {
      try {
        await _post(invitation, '/api/disconnect', {
          'sessionId': invitation.sessionId,
          'sessionToken': token,
        });
      } on Object {
        // The TV may already have revoked or stopped the session.
      }
    }
    _clearConnection();
  }

  Future<Map<String, Object?>> _post(
    PhoneRemoteInvitation invitation,
    String path,
    Map<String, Object?> body,
  ) => _transport.post(
    invitation.endpoint.replace(path: path, query: null, fragment: null),
    body,
    timeout: requestTimeout,
  );

  RemoteCommandAck _parseAck(Map<String, Object?> json) {
    if (json['v'] != RemoteCommandAck.protocolVersion ||
        json['type'] != 'ack' ||
        json['seq'] is! int ||
        json['seq'] != _sequence ||
        json['accepted'] is! bool ||
        !RemoteCommandOutcome.values.any(
          (outcome) => outcome.name == json['outcome'],
        )) {
      throw const PhoneRemoteClientException(
        PhoneRemoteClientFailure.invalidResponse,
      );
    }
    return RemoteCommandAck(
      sequence: json['seq']! as int,
      accepted: json['accepted']! as bool,
      outcome: RemoteCommandOutcome.values.byName(json['outcome']! as String),
    );
  }

  void _setStatus(PhoneRemoteStatus status) {
    _status = status;
    if (!_statusController.isClosed) _statusController.add(status);
  }

  void _clearConnection() {
    _pollTimer?.cancel();
    _pollTimer = null;
    _invitation = null;
    _sessionToken = null;
    _sequence = 0;
    _setStatus(
      const PhoneRemoteStatus(isConnected: false, isTextEntryActive: false),
    );
  }

  void _requireNotDisposed() {
    if (_disposed) {
      throw const PhoneRemoteClientException(
        PhoneRemoteClientFailure.disconnected,
      );
    }
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await disconnect();
    await _statusController.close();
    _transport.close();
  }
}
