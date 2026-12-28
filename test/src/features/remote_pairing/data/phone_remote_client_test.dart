import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:immichtv/src/features/remote_pairing/data/phone_remote_client.dart';
import 'package:immichtv/src/features/remote_pairing/domain/phone_remote.dart';
import 'package:immichtv/src/features/remote_pairing/domain/remote_command.dart';

void main() {
  group('PhoneRemoteInvitation', () {
    test('accepts a remote Wi-Fi invitation from a private LAN endpoint', () {
      final invitation = PhoneRemoteInvitation.parse(_qrValue());

      expect(invitation.endpoint, Uri.parse('http://192.168.1.40:36043'));
      expect(invitation.sessionId, 'tv-session_123');
    });

    test('accepts .local hosts and an omitted transport field', () {
      final invitation = PhoneRemoteInvitation.parse(
        _qrValue(host: 'immichtv.local', includeTransport: false),
      );

      expect(invitation.endpoint!.host, 'immichtv.local');
    });

    test(
      'rejects untrusted, malformed, wrong-mode, and Bluetooth invitations',
      () {
        final cases = [
          _qrValue(host: 'example.com'),
          _qrValue(mode: 'setup'),
          _qrValue(transport: 'bluetooth'),
          _qrValue(endpoint: 'http://user:pass@192.168.1.40:36043'),
          'not a URI',
          'http://192.168.1.40:36043/#not-base64',
        ];

        for (final value in cases) {
          expect(
            () => PhoneRemoteInvitation.parse(value),
            throwsA(
              isA<PhoneRemoteClientException>().having(
                (error) => error.failure,
                'failure',
                PhoneRemoteClientFailure.invalidInvitation,
              ),
            ),
            reason: value,
          );
        }
      },
    );
  });

  group('PhoneRemoteClient', () {
    late _FakeHttpTransport http;
    late PhoneRemoteClient client;

    setUp(() {
      http = _FakeHttpTransport();
      client = PhoneRemoteClient(
        transport: http,
        pollInterval: const Duration(hours: 1),
      );
    });

    tearDown(() async {
      await client.dispose();
    });

    test('reads which TV field has focus and whether it is masked', () async {
      http.handler = (uri, body) async {
        if (uri.path == '/api/pair') {
          return {'phase': 'active', 'sessionToken': _sessionToken};
        }
        if (uri.path == '/api/status') {
          return {
            'phase': 'active',
            'textEntryActive': true,
            'textField': 7,
            'textObscured': true,
            'textNumeric': false,
          };
        }
        if (uri.path == '/api/disconnect') return {'disconnected': true};
        fail('Unexpected endpoint ${uri.path}');
      };

      await client.connect(_qrValue());

      expect(client.status.textEntry.field, 7);
      expect(client.status.textEntry.obscured, isTrue);
      expect(client.status.textEntry.numeric, isFalse);
    });

    test('pairs and publishes TV text focus state', () async {
      http.handler = (uri, body) async {
        if (uri.path == '/api/pair') {
          expect(body, {'sessionId': 'tv-session_123'});
          return {'phase': 'active', 'sessionToken': _sessionToken};
        }
        if (uri.path == '/api/status') {
          expect(body['sessionToken'], _sessionToken);
          return {'phase': 'active', 'textEntryActive': true};
        }
        fail('Unexpected endpoint ${uri.path}');
      };

      final values = <PhoneRemoteStatus>[];
      final subscription = client.statusUpdates.listen(values.add);
      await client.connect(_qrValue());
      await Future<void>.delayed(Duration.zero);

      expect(client.isConnected, isTrue);
      expect(client.status.isTextEntryActive, isTrue);
      expect(values.last.isTextEntryActive, isTrue);
      await subscription.cancel();
    });

    test(
      'sends allowlisted commands with monotonic sequence numbers',
      () async {
        var ackSequence = 0;
        http.handler = (uri, body) async {
          if (uri.path == '/api/pair') {
            return {'phase': 'active', 'sessionToken': _sessionToken};
          }
          if (uri.path == '/api/status') {
            return {'phase': 'active', 'textEntryActive': false};
          }
          if (uri.path == '/api/command') {
            ackSequence++;
            expect(body['v'], 1);
            expect(body['type'], 'remoteCommand');
            expect(body['seq'], ackSequence);
            return {
              'v': 1,
              'type': 'ack',
              'seq': ackSequence,
              'accepted': true,
              'outcome': 'ok',
            };
          }
          if (uri.path == '/api/disconnect') return {'disconnected': true};
          fail('Unexpected endpoint ${uri.path}');
        };

        await client.connect(_qrValue());
        final first = await client.sendCommand(
          const PhoneCommand.navigate(RemoteDirection.left),
        );
        final second = await client.sendCommand(
          const PhoneCommand.editText(0, 'hello'),
        );

        expect(first.sequence, 1);
        expect(second.sequence, 2);
        expect(
          http.requests.where((request) => request.uri.path == '/api/command'),
          hasLength(2),
        );
      },
    );

    test(
      'status refresh updates focus state and a terminal phase disconnects',
      () async {
        var active = true;
        http.handler = (uri, body) async {
          if (uri.path == '/api/pair') {
            return {'phase': 'active', 'sessionToken': _sessionToken};
          }
          if (uri.path == '/api/status') {
            return {
              'phase': active ? 'active' : 'revoked',
              'textEntryActive': active,
            };
          }
          if (uri.path == '/api/disconnect') return {'disconnected': true};
          fail('Unexpected endpoint ${uri.path}');
        };

        await client.connect(_qrValue());
        expect(client.status.isTextEntryActive, isTrue);

        active = false;
        final terminal = await client.refreshStatus();
        expect(terminal.isConnected, isFalse);
        expect(client.isConnected, isFalse);
      },
    );

    test('rejects a pairing response with no valid token', () async {
      http.handler = (uri, body) async => {
        'phase': 'active',
        'sessionToken': 'short',
      };

      await expectLater(
        client.connect(_qrValue()),
        throwsA(
          isA<PhoneRemoteClientException>().having(
            (error) => error.failure,
            'failure',
            PhoneRemoteClientFailure.pairingRejected,
          ),
        ),
      );
    });

    test(
      'does not send commands while disconnected and closes transport',
      () async {
        await expectLater(
          client.sendCommand(const PhoneCommand.select()),
          throwsA(isA<PhoneRemoteClientException>()),
        );

        await client.dispose();
        expect(http.isClosed, isTrue);
      },
    );
  });
}

final _sessionToken = List<String>.filled(43, 't').join();

String _qrValue({
  String host = '192.168.1.40',
  String? endpoint,
  String mode = 'remote',
  String? transport = 'wifiServer',
  bool includeTransport = true,
}) {
  final endpointValue = endpoint ?? 'http://$host:36043';
  final payload = <String, Object?>{
    'v': 1,
    'sessionId': 'tv-session_123',
    'endpoint': endpointValue,
    'mode': mode,
    if (includeTransport && transport != null) 'transport': transport,
  };
  final encoded = base64Url
      .encode(utf8.encode(jsonEncode(payload)))
      .replaceAll('=', '');
  return 'http://$host:36043/#$encoded';
}

class _FakeHttpTransport implements PhoneRemoteHttpTransport {
  Future<Map<String, Object?>> Function(Uri, Map<String, Object?>)? handler;
  final requests = <({Uri uri, Map<String, Object?> body})>[];
  bool isClosed = false;

  @override
  Future<Map<String, Object?>> post(
    Uri uri,
    Map<String, Object?> body, {
    required Duration timeout,
  }) async {
    requests.add((uri: uri, body: Map<String, Object?>.from(body)));
    final currentHandler = handler;
    if (currentHandler == null) throw StateError('No fake response handler.');
    return currentHandler(uri, body);
  }

  @override
  void close() => isClosed = true;
}
