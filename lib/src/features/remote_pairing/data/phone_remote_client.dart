import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../domain/pairing_service.dart';
import '../domain/phone_remote.dart';
import '../domain/phone_remote_invitation.dart';
import '../domain/remote_command.dart';

export '../domain/phone_remote.dart'
    show PhoneRemoteClientException, PhoneRemoteClientFailure;
export '../domain/phone_remote_invitation.dart' show PhoneRemoteInvitation;

class PhoneRemoteStatus {
  const PhoneRemoteStatus({
    required this.isConnected,
    this.textEntry = TextEntryStatus.inactive,
  });

  static const disconnected = PhoneRemoteStatus(isConnected: false);

  final bool isConnected;
  final TextEntryStatus textEntry;

  bool get isTextEntryActive => textEntry.active;

  /// Reads the TV's status reply. An older TV sends only `textEntryActive`.
  static TextEntryStatus textEntryFrom(Map<String, Object?> json) {
    final active = json['textEntryActive'] == true;
    if (!active) return TextEntryStatus.inactive;
    final field = json['textField'];
    return TextEntryStatus(
      active: true,
      field: field is int ? field : 1,
      obscured: json['textObscured'] == true,
      numeric: json['textNumeric'] == true,
    );
  }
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
  PhoneRemoteStatus _status = PhoneRemoteStatus.disconnected;

  Stream<PhoneRemoteStatus> get statusUpdates => _statusController.stream;
  PhoneRemoteStatus get status => _status;
  bool get isConnected => _sessionToken != null;

  Future<void> connect(String qrValue) async {
    _requireNotDisposed();
    await disconnect();
    final invitation = PhoneRemoteInvitation.parse(qrValue);
    if (invitation.endpoint == null) {
      throw const PhoneRemoteClientException(
        PhoneRemoteClientFailure.invalidInvitation,
      );
    }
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
    _setStatus(const PhoneRemoteStatus(isConnected: true));
    await refreshStatus();
    _pollTimer = Timer.periodic(pollInterval, (_) {
      unawaited(refreshStatus().then<void>((_) {}, onError: (Object _) {}));
    });
  }

  Future<RemoteCommandAck> sendCommand(PhoneCommand command) async {
    final invitation = _invitation;
    final token = _sessionToken;
    if (invitation == null || token == null) {
      throw const PhoneRemoteClientException(
        PhoneRemoteClientFailure.disconnected,
      );
    }
    final Map<String, Object?> payload;
    try {
      payload = command.toJson(_sequence + 1);
    } on RemoteCommandException {
      throw const PhoneRemoteClientException(
        PhoneRemoteClientFailure.invalidResponse,
      );
    }
    // Consume the number before sending so a timeout never replays it.
    ++_sequence;
    final response = await _post(invitation, '/api/command', {
      'sessionId': invitation.sessionId,
      'sessionToken': token,
      ...payload,
    });
    final ack = _parseAck(response);
    if (command.type == RemoteCommandType.disconnect) {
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
        textEntry: PhoneRemoteStatus.textEntryFrom(response),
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
    invitation.endpoint!.replace(path: path, query: null, fragment: null),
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
    _setStatus(PhoneRemoteStatus.disconnected);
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
