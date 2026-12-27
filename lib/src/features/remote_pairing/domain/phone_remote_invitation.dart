import 'dart:convert';

import '../data/ble_remote_channel.dart';
import '../data/phone_remote_client.dart' as phone_client;

enum PhoneRemoteTransportKind { wifiServer, bluetooth }

/// Normalized, validated invitation scanned by the native phone app.
class PhoneRemoteInvitation {
  const PhoneRemoteInvitation({
    required this.transport,
    required this.sessionId,
    this.qrValue,
    this.bootstrapToken,
  });

  final PhoneRemoteTransportKind transport;
  final String sessionId;
  final String? qrValue;
  final String? bootstrapToken;

  factory PhoneRemoteInvitation.parse(String value) {
    if (value.startsWith('http://')) {
      final serverInvitation = phone_client.PhoneRemoteInvitation.parse(value);
      return PhoneRemoteInvitation(
        transport: PhoneRemoteTransportKind.wifiServer,
        sessionId: serverInvitation.sessionId,
        qrValue: value,
      );
    }

    try {
      final uri = Uri.parse(value);
      if (uri.scheme != 'immichtv' ||
          uri.host != 'pair' ||
          uri.userInfo.isNotEmpty ||
          uri.hasQuery ||
          uri.fragment.isEmpty) {
        throw const FormatException();
      }
      final decoded = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(uri.fragment))),
      );
      if (decoded is! Map<String, Object?> ||
          decoded['v'] != 1 ||
          decoded['mode'] != 'remote' ||
          decoded['transport'] != 'bluetooth' ||
          decoded['serviceUuid'] != BleRemoteChannel.serviceUuid ||
          decoded['sessionId'] is! String ||
          decoded['bootstrapToken'] is! String) {
        throw const FormatException();
      }
      final sessionId = decoded['sessionId']! as String;
      final token = decoded['bootstrapToken']! as String;
      if (sessionId.isEmpty ||
          sessionId.length > 128 ||
          !RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(sessionId) ||
          token.length < 32 ||
          token.length > 128 ||
          !RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(token)) {
        throw const FormatException();
      }
      return PhoneRemoteInvitation(
        transport: PhoneRemoteTransportKind.bluetooth,
        sessionId: sessionId,
        bootstrapToken: token,
      );
    } on Object {
      throw const phone_client.PhoneRemoteClientException(
        phone_client.PhoneRemoteClientFailure.invalidInvitation,
      );
    }
  }
}
