import 'dart:convert';

import 'phone_remote.dart';

enum PhoneRemoteTransportKind { wifiServer, bluetooth }

/// A validated pairing QR scanned by the native phone app: a TV Server link
/// (`http://<lan-ip>:<port>/#…`) or a Bluetooth invitation
/// (`immichtv://pair/#…`).
class PhoneRemoteInvitation {
  const PhoneRemoteInvitation({
    required this.transport,
    required this.sessionId,
    this.endpoint,
    this.qrValue,
    this.bootstrapToken,
  });

  /// The GATT service the TV advertises for the Bluetooth remote.
  static const bleServiceUuid = '4cb8e75d-1441-4d8f-8b0a-01a330e5b2c1';

  final PhoneRemoteTransportKind transport;
  final String sessionId;

  /// TV Server origin, for Wi-Fi.
  final Uri? endpoint;

  /// The scanned TV Server link, for Wi-Fi.
  final String? qrValue;

  /// Bearer secret proving the phone saw the QR, for Bluetooth.
  final String? bootstrapToken;

  static final _idPattern = RegExp(r'^[A-Za-z0-9_-]+$');

  factory PhoneRemoteInvitation.parse(String value) {
    try {
      return value.startsWith('http://')
          ? _parseWifi(value)
          : _parseBluetooth(value);
    } on Object {
      throw const PhoneRemoteClientException(
        PhoneRemoteClientFailure.invalidInvitation,
      );
    }
  }

  static PhoneRemoteInvitation _parseWifi(String value) {
    final qrUri = Uri.parse(value);
    if (qrUri.scheme != 'http' ||
        qrUri.userInfo.isNotEmpty ||
        qrUri.hasQuery ||
        qrUri.port < 1 ||
        (qrUri.path.isNotEmpty && qrUri.path != '/')) {
      throw const FormatException();
    }
    final host = qrUri.host.toLowerCase();
    if (!_isPrivateIpv4(host) && !host.endsWith('.local')) {
      throw const FormatException();
    }
    final payload = _decodeFragment(qrUri.fragment);
    if (payload['mode'] != 'remote' ||
        (payload['transport'] != null &&
            payload['transport'] != 'wifiServer') ||
        payload['endpoint'] is! String) {
      throw const FormatException();
    }
    final sessionId = _sessionId(payload);
    final endpoint = Uri.parse(payload['endpoint']! as String);
    if (endpoint.scheme != 'http' ||
        endpoint.userInfo.isNotEmpty ||
        endpoint.hasQuery ||
        endpoint.hasFragment ||
        endpoint.path.isNotEmpty ||
        endpoint.host.toLowerCase() != host ||
        endpoint.port != qrUri.port) {
      throw const FormatException();
    }
    return PhoneRemoteInvitation(
      transport: PhoneRemoteTransportKind.wifiServer,
      sessionId: sessionId,
      endpoint: endpoint,
      qrValue: value,
    );
  }

  static PhoneRemoteInvitation _parseBluetooth(String value) {
    final uri = Uri.parse(value);
    if (uri.scheme != 'immichtv' ||
        uri.host != 'pair' ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.fragment.isEmpty) {
      throw const FormatException();
    }
    final payload = _decodeFragment(uri.fragment);
    if (payload['mode'] != 'remote' ||
        payload['transport'] != 'bluetooth' ||
        payload['serviceUuid'] != bleServiceUuid ||
        payload['bootstrapToken'] is! String) {
      throw const FormatException();
    }
    final token = payload['bootstrapToken']! as String;
    if (token.length < 32 ||
        token.length > 128 ||
        !_idPattern.hasMatch(token)) {
      throw const FormatException();
    }
    return PhoneRemoteInvitation(
      transport: PhoneRemoteTransportKind.bluetooth,
      sessionId: _sessionId(payload),
      bootstrapToken: token,
    );
  }

  static Map<String, Object?> _decodeFragment(String fragment) {
    final decoded = jsonDecode(
      utf8.decode(base64Url.decode(base64Url.normalize(fragment))),
    );
    if (decoded is! Map<String, Object?> || decoded['v'] != 1) {
      throw const FormatException();
    }
    return decoded;
  }

  static String _sessionId(Map<String, Object?> payload) {
    final sessionId = payload['sessionId'];
    if (sessionId is! String ||
        sessionId.isEmpty ||
        sessionId.length > 128 ||
        !_idPattern.hasMatch(sessionId)) {
      throw const FormatException();
    }
    return sessionId;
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

  @override
  String toString() =>
      'PhoneRemoteInvitation(transport: $transport, sessionId: $sessionId)';
}
