import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import '../domain/phone_remote.dart';
import '../domain/phone_remote_invitation.dart';
import '../domain/remote_command.dart';
import 'ble_remote_channel.dart';
import 'phone_remote_client.dart';

/// The phone's remote session over the transport the TV's QR chose: the TV
/// Server's HTTP API on Wi-Fi, or the TV's GATT service over Bluetooth.
///
/// Session values stay in memory and are never logged. Neither transport
/// adds app-layer encryption (see docs/features/mobile-remote.md).
class PhoneRemoteSession implements PhoneRemote {
  PhoneRemoteSession({PhoneRemoteClient? wifi, BleRemoteChannel? ble})
    : _wifi = wifi ?? PhoneRemoteClient(),
      _ble = ble ?? BleRemoteChannel() {
    _subscriptions.addAll([
      _wifi.statusUpdates.listen(_onWifiStatus),
      _ble.candidates.listen(_onBleCandidate),
      _ble.messages.listen(_onBleMessage),
      _ble.states.listen(_onBleState),
    ]);
  }

  static const _maxQueuedMoves = 4;
  static const _pairTimeout = Duration(seconds: 4);

  final PhoneRemoteClient _wifi;
  final BleRemoteChannel _ble;
  final List<StreamSubscription<Object?>> _subscriptions = [];
  final StreamController<PhoneRemoteSnapshot> _snapshots =
      StreamController<PhoneRemoteSnapshot>.broadcast();
  PhoneRemoteSnapshot _snapshot = const PhoneRemoteSnapshot();
  Future<void> _queue = Future<void>.value();
  int _queuedMoves = 0;

  // Bluetooth session, in memory only.
  final Set<String> _attemptedCandidates = <String>{};
  Completer<Map<String, Object?>>? _bleReply;
  String? _bleSessionId;
  String? _bleBootstrapToken;
  String? _bleSessionToken;
  int _bleSequence = 0;
  bool _bleConnecting = false;

  @override
  PhoneRemoteSnapshot get snapshot => _snapshot;

  @override
  Stream<PhoneRemoteSnapshot> get snapshots => _snapshots.stream;

  bool get _onBluetooth => _bleSessionToken != null;

  @override
  Future<void> connect(PhoneRemoteInvitation invitation) async {
    if (invitation.transport == PhoneRemoteTransportKind.wifiServer) {
      await _stopBleScan();
      _emit(
        const PhoneRemoteSnapshot(
          link: PhoneRemoteLink.connecting,
          transport: PhoneRemoteTransportKind.wifiServer,
        ),
      );
      try {
        await _wifi.connect(invitation.qrValue!);
        _emit(
          PhoneRemoteSnapshot(
            link: PhoneRemoteLink.connected,
            transport: PhoneRemoteTransportKind.wifiServer,
            textEntry: _wifi.status.textEntry,
          ),
        );
      } on PhoneRemoteClientException catch (error) {
        _emit(PhoneRemoteSnapshot(problem: _problemFor(error.failure)));
      } on Object {
        _emit(
          const PhoneRemoteSnapshot(problem: PhoneRemoteProblem.unreachable),
        );
      }
      return;
    }

    await _wifi.disconnect();
    _bleSessionId = invitation.sessionId;
    _bleBootstrapToken = invitation.bootstrapToken;
    _bleSessionToken = null;
    _bleSequence = 0;
    _attemptedCandidates.clear();
    final readiness = await _ble.startScanning();
    if (readiness != BleRemoteReadiness.ready) {
      _clearBleSession();
      _emit(PhoneRemoteSnapshot(problem: _problemForReadiness(readiness)));
      return;
    }
    _emit(
      const PhoneRemoteSnapshot(
        link: PhoneRemoteLink.finding,
        transport: PhoneRemoteTransportKind.bluetooth,
      ),
    );
  }

  @override
  Future<RemoteCommandOutcome?> send(PhoneCommand command) {
    if (!_snapshot.isConnected) return Future.value();
    if (command.isMove) {
      if (_queuedMoves >= _maxQueuedMoves) return Future.value();
      _queuedMoves++;
    }
    final result = _queue.then((_) => _sendNow(command)).whenComplete(() {
      if (command.isMove) _queuedMoves--;
    });
    _queue = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  Future<RemoteCommandOutcome?> _sendNow(PhoneCommand command) async {
    if (!_snapshot.isConnected) return null;
    try {
      if (!_onBluetooth) {
        final ack = await _wifi.sendCommand(command);
        return ack.outcome;
      }
      final payload = command.toJson(++_bleSequence)
        ..['sessionId'] = _bleSessionId
        ..['sessionToken'] = _bleSessionToken;
      await _ble.writeMessage(utf8.encode(jsonEncode(payload)));
      if (command.type == RemoteCommandType.disconnect) await disconnect();
      // Bluetooth acknowledgements are not awaited; the write succeeded.
      return RemoteCommandOutcome.ok;
    } on PhoneRemoteClientException catch (error) {
      if (error.failure == PhoneRemoteClientFailure.disconnected) {
        _emit(
          const PhoneRemoteSnapshot(problem: PhoneRemoteProblem.connectionLost),
        );
      }
      return null;
    } on Object {
      return null;
    }
  }

  @override
  Future<void> cancel() async {
    await _stopBleScan();
    _clearBleSession();
    _emit(const PhoneRemoteSnapshot());
  }

  @override
  Future<void> disconnect() async {
    final bluetooth = _onBluetooth;
    // Idle first, so the transports going quiet doesn't read as a loss.
    _emit(const PhoneRemoteSnapshot());
    if (bluetooth) {
      _clearBleSession();
      await _ble.disconnect();
    } else {
      await _wifi.disconnect();
    }
    await _stopBleScan();
  }

  @override
  Future<void> dispose() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    _clearBleSession();
    await _wifi.dispose();
    await _ble.dispose();
    await _snapshots.close();
  }

  void _onWifiStatus(PhoneRemoteStatus status) {
    if (_onBluetooth ||
        _snapshot.transport != PhoneRemoteTransportKind.wifiServer) {
      return;
    }
    if (status.isConnected) {
      if (_snapshot.isConnected) {
        _emit(
          PhoneRemoteSnapshot(
            link: PhoneRemoteLink.connected,
            transport: PhoneRemoteTransportKind.wifiServer,
            textEntry: status.textEntry,
          ),
        );
      }
    } else if (_snapshot.isConnected) {
      _emit(
        const PhoneRemoteSnapshot(problem: PhoneRemoteProblem.connectionLost),
      );
    }
  }

  void _onBleCandidate(BleRemoteCandidate candidate) {
    if (_bleConnecting ||
        _snapshot.link != PhoneRemoteLink.finding ||
        !_attemptedCandidates.add(candidate.address)) {
      return;
    }
    unawaited(_tryBleCandidate(candidate));
  }

  Future<void> _tryBleCandidate(BleRemoteCandidate candidate) async {
    if (_bleSessionId == null || _bleBootstrapToken == null) return;
    _bleConnecting = true;
    _emit(
      const PhoneRemoteSnapshot(
        link: PhoneRemoteLink.connecting,
        transport: PhoneRemoteTransportKind.bluetooth,
      ),
    );
    try {
      await _ble.connect(candidate);
      final reply = Completer<Map<String, Object?>>();
      _bleReply = reply;
      await _ble.writeMessage(
        utf8.encode(
          jsonEncode({
            'v': 1,
            'type': 'pair',
            'sessionId': _bleSessionId,
            'bootstrapToken': _bleBootstrapToken,
          }),
        ),
      );
      final response = await reply.future.timeout(_pairTimeout);
      final token = response['sessionToken'];
      if (response['type'] != 'paired' || token is! String) {
        throw const PhoneRemoteClientException(
          PhoneRemoteClientFailure.pairingRejected,
        );
      }
      _bleSessionToken = token;
      _emit(
        PhoneRemoteSnapshot(
          link: PhoneRemoteLink.connected,
          transport: PhoneRemoteTransportKind.bluetooth,
          tvName: candidate.name?.isNotEmpty == true ? candidate.name : null,
          textEntry: PhoneRemoteStatus.textEntryFrom(response),
        ),
      );
      await _ble.stopScanning();
    } on Object {
      _bleReply = null;
      await _ble.disconnect();
      if (_bleSessionToken == null && _bleSessionId != null) {
        // Keep looking: another advertiser may be the right TV.
        _emit(
          const PhoneRemoteSnapshot(
            link: PhoneRemoteLink.finding,
            transport: PhoneRemoteTransportKind.bluetooth,
          ),
        );
      }
    } finally {
      _bleConnecting = false;
    }
  }

  void _onBleMessage(Uint8List bytes) {
    try {
      final decoded = jsonDecode(utf8.decode(bytes));
      if (decoded is! Map<String, Object?>) return;
      final reply = _bleReply;
      if (reply != null && !reply.isCompleted) {
        _bleReply = null;
        reply.complete(decoded);
        return;
      }
      if (decoded['type'] == 'status' && _snapshot.isConnected) {
        _emit(
          PhoneRemoteSnapshot(
            link: PhoneRemoteLink.connected,
            transport: PhoneRemoteTransportKind.bluetooth,
            tvName: _snapshot.tvName,
            textEntry: PhoneRemoteStatus.textEntryFrom(decoded),
          ),
        );
      } else if (decoded['type'] == 'ack' &&
          decoded['command'] == 'disconnect') {
        _clearBleSession();
        _emit(const PhoneRemoteSnapshot());
      }
    } on Object {
      // Ignore a malformed notification; later frames remain usable.
    }
  }

  void _onBleState(BleRemoteChannelState state) {
    if (state == BleRemoteChannelState.disconnected &&
        _onBluetooth &&
        _snapshot.isConnected) {
      _clearBleSession();
      _emit(
        const PhoneRemoteSnapshot(problem: PhoneRemoteProblem.connectionLost),
      );
    }
  }

  Future<void> _stopBleScan() async {
    if (_ble.isScanning) await _ble.stopScanning();
  }

  void _clearBleSession() {
    _bleReply = null;
    _bleSessionId = null;
    _bleBootstrapToken = null;
    _bleSessionToken = null;
    _bleSequence = 0;
  }

  void _emit(PhoneRemoteSnapshot snapshot) {
    _snapshot = snapshot;
    if (!_snapshots.isClosed) _snapshots.add(snapshot);
  }

  static PhoneRemoteProblem _problemFor(
    PhoneRemoteClientFailure failure,
  ) => switch (failure) {
    PhoneRemoteClientFailure.invalidInvitation =>
      PhoneRemoteProblem.invalidInvitation,
    PhoneRemoteClientFailure.pairingRejected =>
      PhoneRemoteProblem.pairingRejected,
    PhoneRemoteClientFailure.disconnected => PhoneRemoteProblem.connectionLost,
    PhoneRemoteClientFailure.invalidResponse ||
    PhoneRemoteClientFailure.requestFailed => PhoneRemoteProblem.unreachable,
  };

  static PhoneRemoteProblem _problemForReadiness(
    BleRemoteReadiness readiness,
  ) => switch (readiness) {
    BleRemoteReadiness.permissionDenied =>
      PhoneRemoteProblem.bluetoothPermissionDenied,
    BleRemoteReadiness.bluetoothOff => PhoneRemoteProblem.bluetoothOff,
    BleRemoteReadiness.unsupported => PhoneRemoteProblem.bluetoothUnsupported,
    BleRemoteReadiness.unavailable ||
    BleRemoteReadiness.ready => PhoneRemoteProblem.bluetoothUnavailable,
  };
}
