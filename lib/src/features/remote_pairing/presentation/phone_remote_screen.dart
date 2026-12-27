import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../core/design_system/foundations/app_colors.dart';
import '../../../core/design_system/foundations/app_spacing.dart';
import '../data/ble_remote_channel.dart';
import '../data/phone_remote_client.dart' hide PhoneRemoteInvitation;
import 'phone_remote_dashboard.dart';
import '../domain/phone_remote_invitation.dart';
import '../domain/remote_command.dart';

/// Phone-side remote landing screen. The QR selects the transport chosen on TV.
class PhoneRemoteScreen extends StatefulWidget {
  const PhoneRemoteScreen({super.key, this.bleChannel});

  final BleRemoteChannel? bleChannel;

  @override
  State<PhoneRemoteScreen> createState() => _PhoneRemoteScreenState();
}

class _PhoneRemoteScreenState extends State<PhoneRemoteScreen> {
  late final BleRemoteChannel _ble = widget.bleChannel ?? BleRemoteChannel();
  late final PhoneRemoteClient _wifiClient = PhoneRemoteClient();
  StreamSubscription<PhoneRemoteStatus>? _wifiStatusSubscription;
  StreamSubscription<BleRemoteCandidate>? _bleCandidateSubscription;
  StreamSubscription<Uint8List>? _bleMessageSubscription;
  StreamSubscription<BleRemoteChannelState>? _bleStateSubscription;
  final Set<String> _attemptedCandidates = <String>{};
  Completer<Map<String, Object?>>? _bleReply;
  String? _bleSessionId;
  String? _bleBootstrapToken;
  String? _bleSessionToken;
  String? _error;
  String _connectionLabel = 'Not connected';
  bool _connected = false;
  bool _textEntryActive = false;
  bool _isScanning = false;
  bool _isConnecting = false;
  int _bleSequence = 0;

  @override
  void initState() {
    super.initState();
    _wifiStatusSubscription = _wifiClient.statusUpdates.listen((status) {
      if (!mounted) return;
      setState(() {
        _connected = status.isConnected;
        _textEntryActive = status.isTextEntryActive;
        _connectionLabel = status.isConnected ? 'TV Server' : 'Disconnected';
        if (!status.isConnected) {
          _error = 'Connection lost. Scan the TV QR again.';
        }
      });
    });
    _bleCandidateSubscription = _ble.candidates.listen((candidate) {
      if (_isConnecting ||
          !_isScanning ||
          _attemptedCandidates.contains(candidate.address)) {
        return;
      }
      _attemptedCandidates.add(candidate.address);
      unawaited(_tryBleCandidate(candidate));
    });
    _bleMessageSubscription = _ble.messages.listen(_onBleMessage);
    _bleStateSubscription = _ble.states.listen((state) {
      if (!mounted) return;
      if (state == BleRemoteChannelState.disconnected && _connected) {
        setState(() {
          _connected = false;
          _textEntryActive = false;
          _connectionLabel = 'Disconnected';
          _error = 'Bluetooth connection lost. Scan the TV QR again.';
        });
      }
    });
  }

  @override
  void dispose() {
    _wifiStatusSubscription?.cancel();
    _bleCandidateSubscription?.cancel();
    _bleMessageSubscription?.cancel();
    _bleStateSubscription?.cancel();
    unawaited(_wifiClient.dispose());
    unawaited(_ble.dispose());
    super.dispose();
  }

  Future<void> _scanAndConnect() async {
    setState(() {
      _error = null;
      _isConnecting = true;
    });
    final qrValue = await Navigator.of(
      context,
    ).push<String>(MaterialPageRoute(builder: (_) => const _RemoteQrScanner()));
    if (!mounted) return;
    if (qrValue == null) {
      setState(() => _isConnecting = false);
      return;
    }
    await _connectFromQr(qrValue);
  }

  Future<void> _connectFromQr(String qrValue) async {
    if (!mounted) return;
    setState(() {
      _error = null;
      _isConnecting = true;
    });
    try {
      final invitation = PhoneRemoteInvitation.parse(qrValue);
      if (invitation.transport == PhoneRemoteTransportKind.wifiServer) {
        await _stopBleScan();
        await _wifiClient.connect(invitation.qrValue!);
        if (!mounted) return;
        setState(() {
          _connected = true;
          _connectionLabel = 'TV Server';
          _textEntryActive = _wifiClient.status.isTextEntryActive;
          _isConnecting = false;
        });
      } else {
        await _wifiClient.disconnect();
        _bleSessionId = invitation.sessionId;
        _bleBootstrapToken = invitation.bootstrapToken;
        _bleSessionToken = null;
        _bleSequence = 0;
        _attemptedCandidates.clear();
        final readiness = await _ble.startScanning();
        if (readiness != BleRemoteReadiness.ready) {
          throw StateError(_bleReadinessMessage(readiness));
        }
        if (!mounted) return;
        setState(() {
          _isScanning = true;
          _connectionLabel = 'Finding TV…';
          _isConnecting = false;
        });
      }
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _isConnecting = false;
        _isScanning = false;
        _error = _friendlyError(error);
      });
      await _stopBleScan();
    }
  }

  Future<void> _enterQrManually() async {
    final controller = TextEditingController();
    final value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Paste TV pairing link'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.url,
          decoration: const InputDecoration(
            hintText: 'Paste the link encoded by the TV QR',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
            child: const Text('Connect'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (value != null && value.isNotEmpty) await _connectFromQr(value);
  }

  Future<void> _tryBleCandidate(BleRemoteCandidate candidate) async {
    if (_bleSessionId == null || _bleBootstrapToken == null) return;
    setState(() {
      _isConnecting = true;
      _connectionLabel = 'Connecting to TV…';
    });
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
      final response = await reply.future.timeout(const Duration(seconds: 4));
      if (response['type'] != 'paired' || response['sessionToken'] is! String) {
        throw StateError('The TV did not accept this pairing code.');
      }
      if (!mounted) return;
      setState(() {
        _bleSessionToken = response['sessionToken']! as String;
        _connected = true;
        _isScanning = false;
        _isConnecting = false;
        _textEntryActive = response['textEntryActive'] == true;
        _connectionLabel = candidate.name?.isNotEmpty == true
            ? candidate.name!
            : 'Bluetooth TV';
        _error = null;
      });
      await _ble.stopScanning();
    } on Object {
      _bleReply = null;
      await _ble.disconnect();
      if (!mounted || _bleSessionToken != null) return;
      setState(() {
        _isConnecting = false;
        _isScanning = true;
        _connectionLabel = 'Finding TV…';
      });
    }
  }

  void _onBleMessage(Uint8List bytes) {
    try {
      final decoded = jsonDecode(utf8.decode(bytes));
      if (decoded is! Map<String, Object?>) return;
      final reply = _bleReply;
      if (reply != null && !reply.isCompleted) {
        reply.complete(decoded);
        _bleReply = null;
        return;
      }
      if (decoded['type'] == 'status' && mounted) {
        setState(() => _textEntryActive = decoded['textEntryActive'] == true);
      } else if (decoded['type'] == 'ack' &&
          decoded['command'] == 'disconnect' &&
          mounted) {
        setState(() {
          _connected = false;
          _textEntryActive = false;
          _connectionLabel = 'Disconnected';
        });
      }
    } on Object {
      // Ignore malformed notifications; subsequent frames remain usable.
    }
  }

  Future<void> _send(
    String command, {
    String? direction,
    String? text,
    int? seconds,
  }) async {
    try {
      HapticFeedback.selectionClick();
      if (_bleSessionToken == null) {
        await _wifiClient.sendCommand(
          command: command,
          direction: direction,
          text: text,
          seconds: seconds,
        );
        return;
      }
      final seq = ++_bleSequence;
      final payload = <String, Object?>{
        'v': RemoteCommand.protocolVersion,
        'type': 'remoteCommand',
        'seq': seq,
        'command': command,
        'sessionId': _bleSessionId,
        'sessionToken': _bleSessionToken,
      };
      if (direction != null) payload['direction'] = direction;
      if (text != null) payload['text'] = text;
      if (seconds != null) payload['seconds'] = seconds;
      await _ble.writeMessage(utf8.encode(jsonEncode(payload)));
      if (command == 'disconnect') await _disconnect();
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _error = _friendlyError(error));
    }
  }

  Future<void> _disconnect() async {
    if (_bleSessionToken != null) {
      await _ble.disconnect();
      _bleSessionToken = null;
      _bleSessionId = null;
      _bleBootstrapToken = null;
    } else {
      await _wifiClient.disconnect();
    }
    if (!mounted) return;
    setState(() {
      _connected = false;
      _isScanning = false;
      _isConnecting = false;
      _textEntryActive = false;
      _connectionLabel = 'Not connected';
    });
  }

  Future<void> _stopBleScan() async {
    if (_ble.isScanning) await _ble.stopScanning();
    _isScanning = false;
  }

  @override
  Widget build(BuildContext context) {
    if (_connected) {
      return PhoneRemoteDashboard(
        connectionLabel: _connectionLabel,
        isConnected: true,
        isTextEntryActive: _textEntryActive,
        onNavigate: (direction) => _send('navigate', direction: direction.name),
        onSelect: () => _send('select'),
        onBack: () => _send('back'),
        onSendText: (text) => _send('textInput', text: text),
        onBackspace: () => _send('backspace'),
        onClearText: () => _send('clearText'),
        onSubmitText: () => _send('submitText'),
        onDisconnect: _disconnect,
        onTogglePlayback: () => _send('togglePlayback'),
        onSeekBackward: () => _send('seekBy', seconds: -10),
        onSeekForward: () => _send('seekBy', seconds: 10),
      );
    }

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                _isScanning || _isConnecting
                    ? Icons.bluetooth_searching_rounded
                    : Icons.qr_code_scanner_rounded,
                size: 72,
                color: AppColors.primary,
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                _isScanning
                    ? 'Finding your TV'
                    : _isConnecting
                    ? 'Connecting to your TV'
                    : 'Connect to your TV',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                _isScanning
                    ? 'Keep the TV pairing screen open. The QR selects Wi‑Fi or Bluetooth.'
                    : 'Open Settings on the TV, choose TV Server or Bluetooth, then scan its QR code here.',
                textAlign: TextAlign.center,
                style: Theme.of(
                  context,
                ).textTheme.bodyLarge?.copyWith(color: AppColors.textSecondary),
              ),
              if (_isScanning || _isConnecting) ...[
                const SizedBox(height: AppSpacing.lg),
                const CircularProgressIndicator(),
              ],
              if (_error case final error?) ...[
                const SizedBox(height: AppSpacing.lg),
                Text(
                  error,
                  textAlign: TextAlign.center,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(color: AppColors.error),
                ),
              ],
              const SizedBox(height: AppSpacing.xl),
              FilledButton.icon(
                onPressed: _isConnecting ? null : _scanAndConnect,
                icon: const Icon(Icons.qr_code_scanner_rounded),
                label: Text(_isScanning ? 'Scan QR again' : 'Scan TV QR code'),
              ),
              TextButton(
                onPressed: _isConnecting ? null : _enterQrManually,
                child: const Text('Paste pairing link instead'),
              ),
              if (_isScanning) ...[
                const SizedBox(height: AppSpacing.sm),
                TextButton(
                  onPressed: () async {
                    await _stopBleScan();
                    if (mounted) setState(() => _error = null);
                  },
                  child: const Text('Cancel'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _bleReadinessMessage(
    BleRemoteReadiness readiness,
  ) => switch (readiness) {
    BleRemoteReadiness.permissionDenied =>
      'Allow Bluetooth access to connect to your TV.',
    BleRemoteReadiness.bluetoothOff => 'Turn on Bluetooth, then scan again.',
    BleRemoteReadiness.unsupported =>
      'Bluetooth is not available on this phone.',
    BleRemoteReadiness.unavailable => 'Bluetooth could not start. Try again.',
    BleRemoteReadiness.ready => 'Ready',
  };

  String _friendlyError(Object error) {
    if (error is PhoneRemoteClientException) {
      return switch (error.failure) {
        PhoneRemoteClientFailure.invalidInvitation =>
          'That QR code is not a valid Immich TV remote invitation.',
        PhoneRemoteClientFailure.pairingRejected =>
          'The TV rejected this pairing. Start a new pairing QR on the TV.',
        PhoneRemoteClientFailure.disconnected =>
          'The connection has ended. Scan the TV QR again.',
        PhoneRemoteClientFailure.invalidResponse ||
        PhoneRemoteClientFailure.requestFailed =>
          'Could not reach the TV. Check the connection and try again.',
      };
    }
    if (error is BleRemoteChannelException || error is TimeoutException) {
      return 'Could not connect over Bluetooth. Keep the TV pairing screen open and try again.';
    }
    if (error is StateError) return error.message;
    return 'Could not connect. Check that the TV pairing screen is open and try again.';
  }
}

class _RemoteQrScanner extends StatefulWidget {
  const _RemoteQrScanner();

  @override
  State<_RemoteQrScanner> createState() => _RemoteQrScannerState();
}

class _RemoteQrScannerState extends State<_RemoteQrScanner> {
  final MobileScannerController _controller = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
  );
  bool _delivered = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('Scan TV QR code'),
        backgroundColor: AppColors.background,
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: (capture) {
              if (_delivered) return;
              for (final barcode in capture.barcodes) {
                final value = barcode.rawValue;
                if (value == null || value.isEmpty) continue;
                _delivered = true;
                Navigator.of(context).pop(value);
                break;
              }
            },
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.background.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Padding(
                    padding: EdgeInsets.all(AppSpacing.md),
                    child: Text(
                      'Point your camera at the QR code shown on the TV.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.textPrimary),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
