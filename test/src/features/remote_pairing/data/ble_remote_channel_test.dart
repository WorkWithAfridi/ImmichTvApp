import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_ble_central/flutter_ble_central.dart' as central;
import 'package:flutter_ble_peripheral/flutter_ble_peripheral.dart'
    as peripheral;
import 'package:immichtv/src/features/remote_pairing/data/ble_remote_channel.dart';

void main() {
  group('BleRemoteFrameCodec', () {
    test('round trips a payload across ATT-safe frames in order', () {
      final source = Uint8List.fromList(
        List<int>.generate(287, (i) => i & 0xff),
      );
      final frames = BleRemoteFrameCodec.encode(source, messageId: 42);
      final assembler = BleRemoteFrameAssembler();

      expect(frames.length, greaterThan(1));
      expect(frames.every((frame) => frame.length <= 20), isTrue);
      expect(frames.every((frame) => frame.length > 5), isTrue);
      expect(
        frames.map(assembler.addFrame).whereType<Uint8List>().single,
        orderedEquals(source),
      );
    });

    test('rejects oversized and empty messages before framing', () {
      expect(
        () => BleRemoteFrameCodec.encode(const [], messageId: 1),
        throwsA(
          isA<BleRemoteFrameException>().having(
            (error) => error.failure,
            'failure',
            BleRemoteFrameFailure.invalidMessage,
          ),
        ),
      );
      expect(
        () => BleRemoteFrameCodec.encode(
          List<int>.filled(BleRemoteFrameCodec.maxMessageBytes + 1, 0),
          messageId: 1,
        ),
        throwsA(isA<BleRemoteFrameException>()),
      );
    });

    test('rejects malformed frames and out-of-order fragments', () {
      final assembler = BleRemoteFrameAssembler();
      expect(
        () => assembler.addFrame([0, 0, 1, 0, 1, 42]),
        throwsA(isA<BleRemoteFrameException>()),
      );

      final frames = BleRemoteFrameCodec.encode(
        List<int>.filled(20, 7),
        messageId: 5,
      );
      expect(frames.length, 2);
      expect(
        () => assembler.addFrame(frames[1]),
        throwsA(isA<BleRemoteFrameException>()),
      );
      expect(assembler.addFrame(frames[0]), isNull);
      expect(assembler.addFrame(frames[1]), isNotNull);
    });

    test(
      'a new first fragment recovers from an incomplete previous message',
      () {
        final assembler = BleRemoteFrameAssembler();
        final first = BleRemoteFrameCodec.encode(
          List<int>.filled(30, 1),
          messageId: 1,
        );
        final second = BleRemoteFrameCodec.encode(
          List<int>.filled(10, 2),
          messageId: 2,
        );

        expect(assembler.addFrame(first.first), isNull);
        expect(
          assembler.addFrame(second.single),
          orderedEquals(List<int>.filled(10, 2)),
        );
      },
    );
  });

  group('BleRemoteChannel', () {
    late _FakePeripheral peripheralGateway;
    late _FakeCentral centralGateway;
    late BleRemoteChannel channel;

    setUp(() {
      peripheralGateway = _FakePeripheral();
      centralGateway = _FakeCentral();
      channel = BleRemoteChannel(
        peripheralGateway: peripheralGateway,
        centralGateway: centralGateway,
      );
    });

    tearDown(() async {
      await channel.dispose();
      await peripheralGateway.close();
      await centralGateway.close();
    });

    test('starts a GATT host with the expected UUID contract', () async {
      expect(await channel.startHosting(), BleRemoteReadiness.ready);
      expect(peripheralGateway.startedService, BleRemoteChannel.serviceUuid);
      expect(
        peripheralGateway.startedTx,
        BleRemoteChannel.txCharacteristicUuid,
      );
      expect(
        peripheralGateway.startedRx,
        BleRemoteChannel.rxCharacteristicUuid,
      );
      expect(channel.isAdvertising, isTrue);
    });

    test(
      'reports unsupported host hardware without requesting permission',
      () async {
        peripheralGateway.supported = false;

        expect(await channel.startHosting(), BleRemoteReadiness.unsupported);
        expect(peripheralGateway.permissionRequests, 0);
        expect(peripheralGateway.startedService, isNull);
      },
    );

    test(
      'reassembles a host-side write and frames its response notification',
      () async {
        final received = channel.messages.first;
        final message = Uint8List.fromList(List<int>.generate(44, (i) => i));
        for (final frame in BleRemoteFrameCodec.encode(message, messageId: 9)) {
          peripheralGateway.input.add(frame);
        }

        expect(await received, orderedEquals(message));

        await channel.notifyMessage(message);
        expect(peripheralGateway.notifications.length, greaterThan(1));
        expect(
          peripheralGateway.notifications.every((frame) => frame.length <= 20),
          isTrue,
        );
      },
    );

    test(
      'filters scan by the remote service and connects only to matching GATT',
      () async {
        expect(await channel.startScanning(), BleRemoteReadiness.ready);
        expect(centralGateway.scanServiceUuid, BleRemoteChannel.serviceUuid);

        await channel.connect(const BleRemoteCandidate(address: 'tv-address'));
        expect(channel.isConnected, isTrue);
        expect(centralGateway.connectedAddress, 'tv-address');
        expect(
          centralGateway.subscribedCharacteristic,
          BleRemoteChannel.txCharacteristicUuid,
        );

        await channel.writeMessage([1, 2, 3]);
        expect(
          centralGateway.writtenFrames.single.length,
          lessThanOrEqualTo(20),
        );
        await channel.disconnect();
        expect(channel.isConnected, isFalse);
      },
    );

    test(
      'disconnects and rejects a peripheral with a mismatched service',
      () async {
        centralGateway.services = [
          central.GattService(
            uuid: '0000180f-0000-1000-8000-00805f9b34fb',
            isPrimary: true,
          ),
        ];

        await expectLater(
          channel.connect(const BleRemoteCandidate(address: 'other-device')),
          throwsA(
            isA<BleRemoteChannelException>().having(
              (error) => error.failure,
              'failure',
              BleRemoteChannelFailure.serviceMissing,
            ),
          ),
        );
        expect(centralGateway.disconnectedAddress, 'other-device');
        expect(channel.isConnected, isFalse);
      },
    );
  });
}

class _FakePeripheral implements BlePeripheralGateway {
  final StreamController<Uint8List> input =
      StreamController<Uint8List>.broadcast();
  final List<Uint8List> notifications = [];
  bool supported = true;
  int permissionRequests = 0;
  String? startedService;
  String? startedTx;
  String? startedRx;

  @override
  Future<bool> get isSupported async => supported;

  @override
  Future<peripheral.PeripheralBluetoothState> hasPermission() async =>
      peripheral.PeripheralBluetoothState.ready;

  @override
  Future<peripheral.PeripheralBluetoothState> requestPermission() async {
    permissionRequests++;
    return peripheral.PeripheralBluetoothState.ready;
  }

  @override
  Stream<Uint8List> get incomingFrames => input.stream;

  @override
  Future<peripheral.PeripheralBluetoothState> start({
    required String serviceUuid,
    required String txCharacteristicUuid,
    required String rxCharacteristicUuid,
  }) async {
    startedService = serviceUuid;
    startedTx = txCharacteristicUuid;
    startedRx = rxCharacteristicUuid;
    return peripheral.PeripheralBluetoothState.ready;
  }

  @override
  Future<peripheral.PeripheralBluetoothState> stop() async =>
      peripheral.PeripheralBluetoothState.ready;

  @override
  Future<void> notify(
    Uint8List value, {
    required String characteristicUuid,
  }) async {
    notifications.add(value);
  }

  Future<void> close() => input.close();
}

class _FakeCentral implements BleCentralGateway {
  final StreamController<BleRemoteCandidate> scanInput =
      StreamController<BleRemoteCandidate>.broadcast();
  final StreamController<Uint8List> notificationInput =
      StreamController<Uint8List>.broadcast();
  final StreamController<BleCentralConnectionState> connectionInput =
      StreamController<BleCentralConnectionState>.broadcast();
  bool supported = true;
  String? scanServiceUuid;
  String? connectedAddress;
  String? disconnectedAddress;
  String? subscribedCharacteristic;
  final List<Uint8List> writtenFrames = [];
  List<central.GattService> services = [
    central.GattService(
      uuid: BleRemoteChannel.serviceUuid,
      isPrimary: true,
      characteristics: [
        central.GattCharacteristic(
          uuid: BleRemoteChannel.txCharacteristicUuid,
          serviceUuid: BleRemoteChannel.serviceUuid,
          properties: central.GattCharacteristicProperties(notify: true),
        ),
        central.GattCharacteristic(
          uuid: BleRemoteChannel.rxCharacteristicUuid,
          serviceUuid: BleRemoteChannel.serviceUuid,
          properties: central.GattCharacteristicProperties(write: true),
        ),
      ],
    ),
  ];

  @override
  Future<bool> get isSupported async => supported;

  @override
  Future<central.CentralBluetoothState> hasPermission() async =>
      central.CentralBluetoothState.ready;

  @override
  Future<central.CentralBluetoothState> requestPermission() async =>
      central.CentralBluetoothState.ready;

  @override
  Stream<BleRemoteCandidate> get scanResults => scanInput.stream;

  @override
  Stream<Uint8List> get notifications => notificationInput.stream;

  @override
  Stream<BleCentralConnectionState> get connectionStates =>
      connectionInput.stream;

  @override
  Future<central.CentralBluetoothState> startScan(String serviceUuid) async {
    scanServiceUuid = serviceUuid;
    return central.CentralBluetoothState.ready;
  }

  @override
  Future<central.CentralBluetoothState> stopScan() async =>
      central.CentralBluetoothState.ready;

  @override
  Future<void> connect(String address) async {
    connectedAddress = address;
    connectionInput.add(
      BleCentralConnectionState(
        address: address,
        state: central.GattConnectionState.connected,
      ),
    );
  }

  @override
  Future<List<central.GattService>> discoverServices(String address) async =>
      services;

  @override
  Future<void> subscribe({
    required String address,
    required String serviceUuid,
    required String characteristicUuid,
  }) async => subscribedCharacteristic = characteristicUuid;

  @override
  Future<void> write({
    required String address,
    required String serviceUuid,
    required String characteristicUuid,
    required Uint8List value,
  }) async {
    writtenFrames.add(value);
  }

  @override
  Future<void> disconnect(String address) async =>
      disconnectedAddress = address;

  Future<void> close() async {
    await scanInput.close();
    await notificationInput.close();
    await connectionInput.close();
  }
}
