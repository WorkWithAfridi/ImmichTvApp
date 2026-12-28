import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_ble_central/flutter_ble_central.dart' as central;
import 'package:flutter_ble_peripheral/flutter_ble_peripheral.dart'
    as peripheral;

import '../domain/phone_remote_invitation.dart';

/// Small transport surface used by the remote pairing feature. The channel is
/// deliberately independent of pairing/session policy: it only moves bounded
/// messages over GATT, while the caller authenticates each message.
class BleRemoteChannel {
  BleRemoteChannel({
    BlePeripheralGateway? peripheralGateway,
    BleCentralGateway? centralGateway,
    BleRemoteFrameAssembler? peripheralAssembler,
    BleRemoteFrameAssembler? centralAssembler,
  }) : _peripheral = peripheralGateway ?? PluginBlePeripheralGateway(),
       _central = centralGateway ?? PluginBleCentralGateway(),
       _peripheralAssembler = peripheralAssembler ?? BleRemoteFrameAssembler(),
       _centralAssembler = centralAssembler ?? BleRemoteFrameAssembler() {
    _peripheralSubscription = _peripheral.incomingFrames.listen(
      _onPeripheralFrame,
      onError: _messages.addError,
    );
    _centralSubscription = _central.notifications.listen(
      _onCentralFrame,
      onError: _messages.addError,
    );
    _scanSubscription = _central.scanResults.listen(_onScanResult);
    _connectionSubscription = _central.connectionStates.listen(
      _onConnectionState,
    );
  }

  static const String serviceUuid = PhoneRemoteInvitation.bleServiceUuid;
  static const String txCharacteristicUuid =
      '4cb8e75d-1441-4d8f-8b0a-01a330e5b2c2';
  static const String rxCharacteristicUuid =
      '4cb8e75d-1441-4d8f-8b0a-01a330e5b2c3';

  final BlePeripheralGateway _peripheral;
  final BleCentralGateway _central;
  final BleRemoteFrameAssembler _peripheralAssembler;
  final BleRemoteFrameAssembler _centralAssembler;
  final StreamController<Uint8List> _messages =
      StreamController<Uint8List>.broadcast();
  final StreamController<BleRemoteCandidate> _candidates =
      StreamController<BleRemoteCandidate>.broadcast();
  final StreamController<BleRemoteChannelState> _states =
      StreamController<BleRemoteChannelState>.broadcast();
  StreamSubscription<Uint8List>? _peripheralSubscription;
  StreamSubscription<Uint8List>? _centralSubscription;
  StreamSubscription<BleRemoteCandidate>? _scanSubscription;
  StreamSubscription<BleCentralConnectionState>? _connectionSubscription;
  Future<void> _writeQueue = Future<void>.value();
  String? _connectedAddress;
  bool _isScanning = false;
  bool _isAdvertising = false;
  bool _isDisposed = false;
  int _nextMessageId = 0;

  Stream<Uint8List> get messages => _messages.stream;
  Stream<BleRemoteCandidate> get candidates => _candidates.stream;
  Stream<BleRemoteChannelState> get states => _states.stream;
  bool get isConnected => _connectedAddress != null;
  bool get isScanning => _isScanning;
  bool get isAdvertising => _isAdvertising;

  Future<bool> get canHost => _peripheral.isSupported;
  Future<bool> get canConnect => _central.isSupported;

  Future<BleRemoteReadiness> checkHostPermission({bool request = false}) async {
    final supported = await _peripheral.isSupported;
    if (!supported) return BleRemoteReadiness.unsupported;
    final state = request
        ? await _peripheral.requestPermission()
        : await _peripheral.hasPermission();
    return _mapPeripheralReadiness(state);
  }

  Future<BleRemoteReadiness> checkClientPermission({
    bool request = false,
  }) async {
    final supported = await _central.isSupported;
    if (!supported) return BleRemoteReadiness.unsupported;
    final state = request
        ? await _central.requestPermission()
        : await _central.hasPermission();
    return _mapCentralReadiness(state);
  }

  /// Starts a single advertised service with a write-only command characteristic
  /// and a notify-only response/status characteristic.
  Future<BleRemoteReadiness> startHosting() async {
    final readiness = await checkHostPermission(request: true);
    if (readiness != BleRemoteReadiness.ready) return readiness;
    final result = await _peripheral.start(
      serviceUuid: serviceUuid,
      txCharacteristicUuid: txCharacteristicUuid,
      rxCharacteristicUuid: rxCharacteristicUuid,
    );
    final mapped = _mapPeripheralReadiness(result);
    _isAdvertising = mapped == BleRemoteReadiness.ready;
    _emitState(
      _isAdvertising
          ? BleRemoteChannelState.advertising
          : BleRemoteChannelState.unavailable,
    );
    return mapped;
  }

  Future<void> stopHosting() async {
    await _peripheral.stop();
    _isAdvertising = false;
    _peripheralAssembler.reset();
    _emitState(BleRemoteChannelState.idle);
  }

  /// Starts a filtered scan. The QR identifies the session; candidates are
  /// subsequently authenticated by the pairing handshake after connection.
  Future<BleRemoteReadiness> startScanning() async {
    final readiness = await checkClientPermission(request: true);
    if (readiness != BleRemoteReadiness.ready) return readiness;
    final result = await _central.startScan(serviceUuid);
    final mapped = _mapCentralReadiness(result);
    _isScanning = mapped == BleRemoteReadiness.ready;
    _emitState(
      _isScanning
          ? BleRemoteChannelState.scanning
          : BleRemoteChannelState.unavailable,
    );
    return mapped;
  }

  Future<void> stopScanning() async {
    await _central.stopScan();
    _isScanning = false;
    if (_connectedAddress == null) _emitState(BleRemoteChannelState.idle);
  }

  Future<void> connect(BleRemoteCandidate candidate) async {
    await stopScanning();
    _emitState(BleRemoteChannelState.connecting);
    final connected = _central.connectionStates
        .firstWhere(
          (state) =>
              state.address == candidate.address &&
              state.state == central.GattConnectionState.connected,
        )
        .timeout(const Duration(seconds: 12));
    await _central.connect(candidate.address);
    await connected;
    final services = await _central.discoverServices(candidate.address);
    final service = services.where((item) => _sameUuid(item.uuid, serviceUuid));
    if (service.isEmpty) {
      await _central.disconnect(candidate.address);
      _emitState(BleRemoteChannelState.error);
      throw const BleRemoteChannelException(
        BleRemoteChannelFailure.serviceMissing,
      );
    }
    final characteristics = service.first.characteristics ?? const [];
    final hasTx = characteristics.any(
      (item) =>
          _sameUuid(item.uuid, txCharacteristicUuid) && item.properties.notify,
    );
    final hasRx = characteristics.any(
      (item) =>
          _sameUuid(item.uuid, rxCharacteristicUuid) &&
          (item.properties.write || item.properties.writeWithoutResponse),
    );
    if (!hasTx || !hasRx) {
      await _central.disconnect(candidate.address);
      _emitState(BleRemoteChannelState.error);
      throw const BleRemoteChannelException(
        BleRemoteChannelFailure.characteristicMissing,
      );
    }
    await _central.subscribe(
      address: candidate.address,
      serviceUuid: serviceUuid,
      characteristicUuid: txCharacteristicUuid,
    );
    _centralAssembler.reset();
    _connectedAddress = candidate.address;
    _emitState(BleRemoteChannelState.connected);
  }

  Future<void> disconnect() async {
    final address = _connectedAddress;
    _connectedAddress = null;
    _centralAssembler.reset();
    if (address != null) await _central.disconnect(address);
    _emitState(BleRemoteChannelState.disconnected);
  }

  /// Sends a framed message from the central to the TV's RX characteristic.
  Future<void> writeMessage(List<int> message) {
    final address = _connectedAddress;
    if (address == null) {
      throw const BleRemoteChannelException(
        BleRemoteChannelFailure.notConnected,
      );
    }
    final frames = BleRemoteFrameCodec.encode(
      message,
      messageId: _takeMessageId(),
    );
    return _enqueueWrite(() async {
      for (final frame in frames) {
        await _central.write(
          address: address,
          serviceUuid: serviceUuid,
          characteristicUuid: rxCharacteristicUuid,
          value: frame,
        );
      }
    });
  }

  /// Sends a framed message from the TV to the subscribed central.
  Future<void> notifyMessage(List<int> message) async {
    final frames = BleRemoteFrameCodec.encode(
      message,
      messageId: _takeMessageId(),
    );
    for (final frame in frames) {
      await _peripheral.notify(frame, characteristicUuid: txCharacteristicUuid);
    }
  }

  Future<void> dispose() async {
    if (_isDisposed) return;
    _isDisposed = true;
    await stopScanning();
    await disconnect();
    await stopHosting();
    await _peripheralSubscription?.cancel();
    await _centralSubscription?.cancel();
    await _scanSubscription?.cancel();
    await _connectionSubscription?.cancel();
    await _messages.close();
    await _candidates.close();
    await _states.close();
  }

  Future<void> _enqueueWrite(Future<void> Function() action) {
    final next = _writeQueue.then((_) => action());
    _writeQueue = next.catchError((Object _) {});
    return next;
  }

  int _takeMessageId() {
    final current = _nextMessageId;
    _nextMessageId = (_nextMessageId + 1) & 0xff;
    return current;
  }

  void _onPeripheralFrame(Uint8List frame) {
    try {
      final complete = _peripheralAssembler.addFrame(frame);
      if (complete != null && !_messages.isClosed) _messages.add(complete);
    } on BleRemoteFrameException catch (error, stackTrace) {
      if (!_messages.isClosed) _messages.addError(error, stackTrace);
    }
  }

  void _onCentralFrame(Uint8List frame) {
    try {
      final complete = _centralAssembler.addFrame(frame);
      if (complete != null && !_messages.isClosed) _messages.add(complete);
    } on BleRemoteFrameException catch (error, stackTrace) {
      if (!_messages.isClosed) _messages.addError(error, stackTrace);
    }
  }

  void _onScanResult(BleRemoteCandidate candidate) {
    if (!_candidates.isClosed) _candidates.add(candidate);
  }

  void _onConnectionState(BleCentralConnectionState state) {
    if (state.state == central.GattConnectionState.disconnected &&
        state.address == _connectedAddress) {
      _connectedAddress = null;
      _centralAssembler.reset();
      _emitState(BleRemoteChannelState.disconnected);
    }
  }

  void _emitState(BleRemoteChannelState state) {
    if (!_states.isClosed) _states.add(state);
  }

  static bool _sameUuid(String first, String second) =>
      first.toLowerCase() == second.toLowerCase();

  static BleRemoteReadiness _mapCentralReadiness(
    central.CentralBluetoothState state,
  ) => switch (state) {
    central.CentralBluetoothState.ready ||
    central.CentralBluetoothState.granted => BleRemoteReadiness.ready,
    central.CentralBluetoothState.denied ||
    central.CentralBluetoothState.permanentlyDenied ||
    central.CentralBluetoothState.restricted =>
      BleRemoteReadiness.permissionDenied,
    central.CentralBluetoothState.turnedOff => BleRemoteReadiness.bluetoothOff,
    central.CentralBluetoothState.unsupported => BleRemoteReadiness.unsupported,
    central.CentralBluetoothState.limited ||
    central.CentralBluetoothState.unknown => BleRemoteReadiness.unavailable,
  };

  static BleRemoteReadiness _mapPeripheralReadiness(
    peripheral.PeripheralBluetoothState state,
  ) => switch (state) {
    peripheral.PeripheralBluetoothState.ready ||
    peripheral.PeripheralBluetoothState.granted => BleRemoteReadiness.ready,
    peripheral.PeripheralBluetoothState.denied ||
    peripheral.PeripheralBluetoothState.permanentlyDenied ||
    peripheral.PeripheralBluetoothState.restricted =>
      BleRemoteReadiness.permissionDenied,
    peripheral.PeripheralBluetoothState.turnedOff =>
      BleRemoteReadiness.bluetoothOff,
    peripheral.PeripheralBluetoothState.unsupported =>
      BleRemoteReadiness.unsupported,
    peripheral.PeripheralBluetoothState.limited ||
    peripheral.PeripheralBluetoothState.unknown =>
      BleRemoteReadiness.unavailable,
  };
}

enum BleRemoteReadiness {
  ready,
  permissionDenied,
  bluetoothOff,
  unsupported,
  unavailable,
}

enum BleRemoteChannelState {
  idle,
  scanning,
  connecting,
  connected,
  disconnected,
  advertising,
  unavailable,
  error,
}

class BleRemoteCandidate {
  const BleRemoteCandidate({required this.address, this.name, this.rssi});

  final String address;
  final String? name;
  final int? rssi;
}

class BleCentralConnectionState {
  const BleCentralConnectionState({required this.address, required this.state});

  final String address;
  final central.GattConnectionState state;
}

enum BleRemoteChannelFailure {
  notConnected,
  serviceMissing,
  characteristicMissing,
}

class BleRemoteChannelException implements Exception {
  const BleRemoteChannelException(this.failure);

  final BleRemoteChannelFailure failure;

  @override
  String toString() => 'BleRemoteChannelException($failure)';
}

/// BLE platform seams. They make framing and channel behavior testable without
/// a radio or MethodChannel implementation.
abstract interface class BlePeripheralGateway {
  Future<bool> get isSupported;
  Future<peripheral.PeripheralBluetoothState> hasPermission();
  Future<peripheral.PeripheralBluetoothState> requestPermission();
  Stream<Uint8List> get incomingFrames;
  Future<peripheral.PeripheralBluetoothState> start({
    required String serviceUuid,
    required String txCharacteristicUuid,
    required String rxCharacteristicUuid,
  });
  Future<peripheral.PeripheralBluetoothState> stop();
  Future<void> notify(Uint8List value, {required String characteristicUuid});
}

abstract interface class BleCentralGateway {
  Future<bool> get isSupported;
  Future<central.CentralBluetoothState> hasPermission();
  Future<central.CentralBluetoothState> requestPermission();
  Stream<BleRemoteCandidate> get scanResults;
  Stream<Uint8List> get notifications;
  Stream<BleCentralConnectionState> get connectionStates;
  Future<central.CentralBluetoothState> startScan(String serviceUuid);
  Future<central.CentralBluetoothState> stopScan();
  Future<void> connect(String address);
  Future<List<central.GattService>> discoverServices(String address);
  Future<void> subscribe({
    required String address,
    required String serviceUuid,
    required String characteristicUuid,
  });
  Future<void> write({
    required String address,
    required String serviceUuid,
    required String characteristicUuid,
    required Uint8List value,
  });
  Future<void> disconnect(String address);
}

class PluginBlePeripheralGateway implements BlePeripheralGateway {
  PluginBlePeripheralGateway({peripheral.FlutterBlePeripheral? plugin})
    : _plugin = plugin ?? peripheral.FlutterBlePeripheral();

  final peripheral.FlutterBlePeripheral _plugin;

  @override
  Future<bool> get isSupported => _plugin.isSupported;

  @override
  Future<peripheral.PeripheralBluetoothState> hasPermission() =>
      _plugin.hasPermission();

  @override
  Future<peripheral.PeripheralBluetoothState> requestPermission() =>
      _plugin.requestPermission();

  @override
  Stream<Uint8List> get incomingFrames => _plugin.onDataReceived;

  @override
  Future<peripheral.PeripheralBluetoothState> start({
    required String serviceUuid,
    required String txCharacteristicUuid,
    required String rxCharacteristicUuid,
  }) => _plugin.start(
    advertiseData: peripheral.AdvertiseDataCore(serviceUuid: serviceUuid),
    gattServer: peripheral.GattServerSettings(
      serviceUuid: serviceUuid,
      txCharacteristicUuid: txCharacteristicUuid,
      rxCharacteristicUuid: rxCharacteristicUuid,
    ),
  );

  @override
  Future<peripheral.PeripheralBluetoothState> stop() => _plugin.stop();

  @override
  Future<void> notify(Uint8List value, {required String characteristicUuid}) =>
      _plugin.sendData(value, characteristicUuid: characteristicUuid);
}

class PluginBleCentralGateway implements BleCentralGateway {
  PluginBleCentralGateway({central.FlutterBleCentral? plugin})
    : _plugin = plugin ?? central.FlutterBleCentral();

  final central.FlutterBleCentral _plugin;

  @override
  Future<bool> get isSupported => _plugin.isSupported;

  @override
  Future<central.CentralBluetoothState> hasPermission() =>
      _plugin.hasPermission();

  @override
  Future<central.CentralBluetoothState> requestPermission() =>
      _plugin.requestPermission();

  @override
  Stream<BleRemoteCandidate> get scanResults => _plugin.onScanResult
      .map((result) {
        final device = result.device;
        if (device == null) return null;
        return BleRemoteCandidate(
          address: device.address,
          name: result.scanRecord?.deviceName ?? device.name,
          rssi: result.rssi,
        );
      })
      .where((candidate) => candidate != null)
      .cast<BleRemoteCandidate>();

  @override
  Stream<Uint8List> get notifications =>
      _plugin.onCharacteristicValueChanged.map((event) => event.value);

  @override
  Stream<BleCentralConnectionState> get connectionStates =>
      _plugin.onConnectionStateChanged.map(
        (event) => BleCentralConnectionState(
          address: event.address,
          state: event.state,
        ),
      );

  @override
  Future<central.CentralBluetoothState> startScan(String serviceUuid) =>
      _plugin.start(serviceUuids: [serviceUuid]);

  @override
  Future<central.CentralBluetoothState> stopScan() => _plugin.stop();

  @override
  Future<void> connect(String address) => _plugin.connect(address: address);

  @override
  Future<List<central.GattService>> discoverServices(String address) =>
      _plugin.discoverServices(address);

  @override
  Future<void> subscribe({
    required String address,
    required String serviceUuid,
    required String characteristicUuid,
  }) => _plugin.setCharacteristicNotification(
    address: address,
    serviceUuid: serviceUuid,
    characteristicUuid: characteristicUuid,
    enable: true,
  );

  @override
  Future<void> write({
    required String address,
    required String serviceUuid,
    required String characteristicUuid,
    required Uint8List value,
  }) => _plugin.writeCharacteristic(
    address: address,
    serviceUuid: serviceUuid,
    characteristicUuid: characteristicUuid,
    value: value,
  );

  @override
  Future<void> disconnect(String address) => _plugin.disconnect(address);
}

/// Splits payloads into 20-byte ATT-safe writes. A 5-byte header leaves 15
/// bytes of payload per frame: magic, message id, index and frame count.
class BleRemoteFrameCodec {
  BleRemoteFrameCodec._();

  static const int maxAttPayloadBytes = 20;
  static const int headerBytes = 5;
  static const int frameDataBytes = maxAttPayloadBytes - headerBytes;
  static const int maxFrames = 255;
  static const int maxMessageBytes = frameDataBytes * maxFrames;
  static const int _magicA = 0x49;
  static const int _magicB = 0x54;

  static List<Uint8List> encode(List<int> message, {required int messageId}) {
    if (messageId < 0 ||
        messageId > 255 ||
        message.isEmpty ||
        message.length > maxMessageBytes) {
      throw const BleRemoteFrameException(BleRemoteFrameFailure.invalidMessage);
    }
    final count = (message.length + frameDataBytes - 1) ~/ frameDataBytes;
    return List<Uint8List>.generate(count, (index) {
      final start = index * frameDataBytes;
      final end = (start + frameDataBytes).clamp(0, message.length);
      final frame = Uint8List(headerBytes + end - start);
      frame[0] = _magicA;
      frame[1] = _magicB;
      frame[2] = messageId;
      frame[3] = index;
      frame[4] = count;
      frame.setRange(headerBytes, frame.length, message, start);
      return frame;
    }, growable: false);
  }

  static BleRemoteFrameHeader decodeHeader(List<int> frame) {
    if (frame.length <= headerBytes ||
        frame.length > maxAttPayloadBytes ||
        frame[0] != _magicA ||
        frame[1] != _magicB) {
      throw const BleRemoteFrameException(BleRemoteFrameFailure.malformedFrame);
    }
    final id = frame[2];
    final index = frame[3];
    final count = frame[4];
    if (count == 0 || index >= count) {
      throw const BleRemoteFrameException(BleRemoteFrameFailure.malformedFrame);
    }
    return BleRemoteFrameHeader(messageId: id, index: index, count: count);
  }
}

class BleRemoteFrameHeader {
  const BleRemoteFrameHeader({
    required this.messageId,
    required this.index,
    required this.count,
  });

  final int messageId;
  final int index;
  final int count;
}

class BleRemoteFrameAssembler {
  int? _messageId;
  int? _frameCount;
  int _nextIndex = 0;
  final BytesBuilder _payload = BytesBuilder(copy: false);

  Uint8List? addFrame(List<int> frame) {
    final header = BleRemoteFrameCodec.decodeHeader(frame);
    if (_messageId == null) {
      if (header.index != 0) {
        throw const BleRemoteFrameException(BleRemoteFrameFailure.outOfOrder);
      }
      _messageId = header.messageId;
      _frameCount = header.count;
    } else if (_messageId != header.messageId) {
      if (header.index != 0) {
        throw const BleRemoteFrameException(BleRemoteFrameFailure.outOfOrder);
      }
      // A new first frame starts a new transfer. This lets a dropped transfer
      // recover when the sender begins its next ordered message.
      reset();
      _messageId = header.messageId;
      _frameCount = header.count;
    }
    if (header.count != _frameCount || header.index != _nextIndex) {
      reset();
      throw const BleRemoteFrameException(BleRemoteFrameFailure.outOfOrder);
    }

    _payload.add(frame.sublist(BleRemoteFrameCodec.headerBytes));
    _nextIndex++;
    if (_payload.length > BleRemoteFrameCodec.maxMessageBytes) {
      reset();
      throw const BleRemoteFrameException(
        BleRemoteFrameFailure.oversizeMessage,
      );
    }
    if (_nextIndex < header.count) return null;
    final result = _payload.takeBytes();
    reset();
    if (result.isEmpty) {
      throw const BleRemoteFrameException(BleRemoteFrameFailure.invalidMessage);
    }
    return result;
  }

  void reset() {
    _messageId = null;
    _frameCount = null;
    _nextIndex = 0;
    _payload.clear();
  }
}

enum BleRemoteFrameFailure {
  invalidMessage,
  malformedFrame,
  outOfOrder,
  oversizeMessage,
}

class BleRemoteFrameException implements Exception {
  const BleRemoteFrameException(this.failure);

  final BleRemoteFrameFailure failure;

  @override
  String toString() => 'BleRemoteFrameException($failure)';
}
