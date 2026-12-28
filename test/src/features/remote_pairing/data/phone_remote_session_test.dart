import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_ble_central/flutter_ble_central.dart' as central;
import 'package:flutter_ble_peripheral/flutter_ble_peripheral.dart'
    as peripheral;
import 'package:flutter_test/flutter_test.dart';
import 'package:immichtv/src/features/remote_pairing/data/ble_remote_channel.dart';
import 'package:immichtv/src/features/remote_pairing/data/phone_remote_client.dart';
import 'package:immichtv/src/features/remote_pairing/data/phone_remote_session.dart';
import 'package:immichtv/src/features/remote_pairing/domain/phone_remote.dart';
import 'package:immichtv/src/features/remote_pairing/domain/phone_remote_invitation.dart';
import 'package:immichtv/src/features/remote_pairing/domain/remote_command.dart';

void main() {
  late _Tv tv;
  late PhoneRemoteSession session;

  setUp(() {
    tv = _Tv();
    session = PhoneRemoteSession(
      wifi: PhoneRemoteClient(
        transport: tv,
        pollInterval: const Duration(hours: 1),
      ),
      ble: BleRemoteChannel(
        peripheralGateway: _NoPeripheral(),
        centralGateway: _NoCentral(),
      ),
    );
  });

  tearDown(() => session.dispose());

  test('pairs over Wi-Fi and carries the TV field status', () async {
    final links = <PhoneRemoteLink>[];
    final subscription = session.snapshots.listen((s) => links.add(s.link));

    await session.connect(PhoneRemoteInvitation.parse(_qrValue()));
    await pumpEventQueue();

    expect(links.first, PhoneRemoteLink.connecting);
    expect(links.skip(1), everyElement(PhoneRemoteLink.connected));
    expect(session.snapshot.transport, PhoneRemoteTransportKind.wifiServer);
    expect(session.snapshot.textEntry.active, isTrue);
    expect(session.snapshot.textEntry.field, 3);
    await subscription.cancel();
  });

  test('sends commands one at a time, in order', () async {
    await session.connect(PhoneRemoteInvitation.parse(_qrValue()));
    tv.holdCommands = Completer<void>();

    final results = [
      session.send(const PhoneCommand.navigate(RemoteDirection.down)),
      session.send(const PhoneCommand.editText(0, 'hi')),
      session.send(const PhoneCommand.select()),
    ];
    await pumpEventQueue();
    expect(tv.inFlight, 1);

    tv.holdCommands!.complete();
    expect(await Future.wait(results), everyElement(RemoteCommandOutcome.ok));
    expect(tv.commands, ['navigate', 'editText', 'select']);
    expect(tv.maxInFlight, 1);
  });

  test('drops surplus moves so a held arrow never lags', () async {
    await session.connect(PhoneRemoteInvitation.parse(_qrValue()));
    tv.holdCommands = Completer<void>();

    final moves = [
      for (var i = 0; i < 8; i++)
        session.send(const PhoneCommand.navigate(RemoteDirection.right)),
    ];
    final select = session.send(const PhoneCommand.select());
    tv.holdCommands!.complete();
    await Future.wait([...moves, select]);

    expect(tv.commands.where((c) => c == 'navigate'), hasLength(4));
    expect(tv.commands.last, 'select');
  });

  test('an unreachable TV is reported as a problem', () async {
    tv.unreachable = true;

    await session.connect(PhoneRemoteInvitation.parse(_qrValue()));

    expect(session.snapshot.link, PhoneRemoteLink.idle);
    expect(session.snapshot.problem, PhoneRemoteProblem.unreachable);
  });

  test('disconnecting goes idle without reporting a loss', () async {
    await session.connect(PhoneRemoteInvitation.parse(_qrValue()));
    final problems = <PhoneRemoteProblem?>[];
    final subscription = session.snapshots.listen(
      (s) => problems.add(s.problem),
    );

    await session.disconnect();
    await pumpEventQueue();

    expect(session.snapshot.link, PhoneRemoteLink.idle);
    expect(problems, everyElement(isNull));
    expect(tv.disconnected, isTrue);
    expect(
      await session.send(const PhoneCommand.select()),
      isNull,
      reason: 'nothing is sent once idle',
    );
    await subscription.cancel();
  });
}

const _sessionToken = 'session-token-abcdefghijklmnopqrstuvwxyz0123456789';

String _qrValue() {
  final payload = base64Url
      .encode(
        utf8.encode(
          jsonEncode({
            'v': 1,
            'sessionId': 'tv-session_123',
            'endpoint': 'http://192.168.1.40:36043',
            'mode': 'remote',
            'transport': 'wifiServer',
          }),
        ),
      )
      .replaceAll('=', '');
  return 'http://192.168.1.40:36043/#$payload';
}

/// A TV Server that acknowledges every command.
class _Tv implements PhoneRemoteHttpTransport {
  final commands = <String>[];
  Completer<void>? holdCommands;
  bool unreachable = false;
  bool disconnected = false;
  int inFlight = 0;
  int maxInFlight = 0;

  @override
  Future<Map<String, Object?>> post(
    Uri uri,
    Map<String, Object?> body, {
    required Duration timeout,
  }) async {
    if (unreachable) throw TimeoutException('no route');
    switch (uri.path) {
      case '/api/pair':
        return {'phase': 'active', 'sessionToken': _sessionToken};
      case '/api/status':
        return {
          'phase': 'active',
          'textEntryActive': true,
          'textField': 3,
          'textObscured': false,
          'textNumeric': false,
        };
      case '/api/disconnect':
        disconnected = true;
        return {'disconnected': true};
      case '/api/command':
        inFlight++;
        if (inFlight > maxInFlight) maxInFlight = inFlight;
        await holdCommands?.future;
        inFlight--;
        commands.add(body['command']! as String);
        return {
          'v': 1,
          'type': 'ack',
          'seq': body['seq'],
          'accepted': true,
          'outcome': 'ok',
        };
    }
    throw StateError('Unexpected ${uri.path}');
  }

  @override
  void close() {}
}

class _NoPeripheral implements BlePeripheralGateway {
  @override
  Stream<Uint8List> get incomingFrames => const Stream.empty();

  @override
  Future<peripheral.PeripheralBluetoothState> stop() async =>
      peripheral.PeripheralBluetoothState.ready;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _NoCentral implements BleCentralGateway {
  @override
  Stream<BleRemoteCandidate> get scanResults => const Stream.empty();

  @override
  Stream<Uint8List> get notifications => const Stream.empty();

  @override
  Stream<BleCentralConnectionState> get connectionStates =>
      const Stream.empty();

  @override
  Future<central.CentralBluetoothState> stopScan() async =>
      central.CentralBluetoothState.ready;

  @override
  Future<void> disconnect(String address) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
