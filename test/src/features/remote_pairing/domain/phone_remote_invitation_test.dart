import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:immichtv/src/features/remote_pairing/data/ble_remote_channel.dart';
import 'package:immichtv/src/features/remote_pairing/data/phone_remote_client.dart'
    show PhoneRemoteClientException;
import 'package:immichtv/src/features/remote_pairing/domain/phone_remote_invitation.dart';

String _encode(Map<String, Object?> payload) =>
    base64Url.encode(utf8.encode(jsonEncode(payload))).replaceAll('=', '');

void main() {
  group('PhoneRemoteInvitation', () {
    test('accepts a TV Server remote QR', () {
      final payload = _encode({
        'v': 1,
        'mode': 'remote',
        'transport': 'wifiServer',
        'sessionId': 'session-123',
        'endpoint': 'http://192.168.1.10:34567',
      });
      final invitation = PhoneRemoteInvitation.parse(
        'http://192.168.1.10:34567/#$payload',
      );

      expect(invitation.transport, PhoneRemoteTransportKind.wifiServer);
      expect(invitation.sessionId, 'session-123');
      expect(invitation.qrValue, contains('#$payload'));
    });

    test('accepts Bluetooth QR and exposes bootstrap capability', () {
      final token = 'a' * 43;
      final payload = _encode({
        'v': 1,
        'mode': 'remote',
        'transport': 'bluetooth',
        'sessionId': 'session_123',
        'bootstrapToken': token,
        'serviceUuid': BleRemoteChannel.serviceUuid,
      });
      final invitation = PhoneRemoteInvitation.parse(
        'immichtv://pair/#$payload',
      );

      expect(invitation.transport, PhoneRemoteTransportKind.bluetooth);
      expect(invitation.sessionId, 'session_123');
      expect(invitation.bootstrapToken, token);
      expect(invitation.qrValue, isNull);
    });

    test('rejects setup, unknown UUIDs, and malformed links', () {
      final wrongMode = _encode({
        'v': 1,
        'mode': 'setup',
        'transport': 'bluetooth',
        'sessionId': 'session-123',
        'bootstrapToken': 'a' * 43,
        'serviceUuid': BleRemoteChannel.serviceUuid,
      });
      final wrongService = _encode({
        'v': 1,
        'mode': 'remote',
        'transport': 'bluetooth',
        'sessionId': 'session-123',
        'bootstrapToken': 'a' * 43,
        'serviceUuid': '0000180f-0000-1000-8000-00805f9b34fb',
      });

      expect(
        () => PhoneRemoteInvitation.parse('immichtv://pair/#$wrongMode'),
        throwsA(isA<PhoneRemoteClientException>()),
      );
      expect(
        () => PhoneRemoteInvitation.parse('immichtv://pair/#$wrongService'),
        throwsA(isA<PhoneRemoteClientException>()),
      );
      expect(
        () => PhoneRemoteInvitation.parse('https://example.com/'),
        throwsA(isA<PhoneRemoteClientException>()),
      );
    });
  });
}
