import 'dart:async';

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/design_system/components/zora_buttons.dart';
import '../../../core/design_system/foundations/zora_typography.dart';
import '../../../core/tv/tv_traversal_policy.dart';
import '../domain/pairing_protocol.dart';
import '../domain/pairing_service.dart';
import '../../../core/design_system/foundations/zora_colors.dart';
import '../../../core/design_system/foundations/zora_layout.dart';

class PhonePairingDialog extends StatefulWidget {
  const PhonePairingDialog({
    super.key,
    required this.service,
    this.mode = PhonePairingMode.setup,
    this.onInputReceived,
  });

  final PhonePairingService service;
  final PhonePairingMode mode;

  /// Only used in setup mode. The TV remains the sign-in authority.
  final Future<void> Function(PhoneOnboardingInput input)? onInputReceived;

  @override
  State<PhonePairingDialog> createState() => _PhonePairingDialogState();
}

class _PhonePairingDialogState extends State<PhonePairingDialog> {
  StreamSubscription<PairingSnapshot?>? _subscription;
  StreamSubscription<PhoneOnboardingInput>? _inputSubscription;
  PairingConnection? _connection;
  PairingSnapshot? _snapshot;
  PairingServiceFailure? _serviceFailure;
  bool _isStarting = true;
  bool _remoteConnected = false;
  PhoneRemoteTransport _transport = PhoneRemoteTransport.wifiServer;

  @override
  void initState() {
    super.initState();
    _subscription = widget.service.updates.listen(_onSnapshot);
    _inputSubscription = widget.service.onboardingInputs.listen(_receiveInput);
    unawaited(_start());
  }

  void _onSnapshot(PairingSnapshot? snapshot) {
    if (!mounted) return;
    setState(() => _snapshot = snapshot);
    if (widget.mode == PhonePairingMode.remote &&
        snapshot?.phase == PairingPhase.active &&
        !_remoteConnected) {
      _remoteConnected = true;
      Navigator.of(context).pop(true);
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _inputSubscription?.cancel();
    super.dispose();
  }

  Future<void> _receiveInput(PhoneOnboardingInput input) async {
    final onInputReceived = widget.onInputReceived;
    if (onInputReceived == null) return;
    try {
      await onInputReceived(input);
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() => _serviceFailure = PairingServiceFailure.listenerFailed);
    }
  }

  Future<void> _start() async {
    if (!widget.service.isSupported) {
      setState(() {
        _serviceFailure = PairingServiceFailure.unsupportedPlatform;
        _isStarting = false;
      });
      return;
    }
    try {
      final connection = await widget.service.start(
        mode: widget.mode,
        transport: _transport,
      );
      if (!mounted) {
        await widget.service.stop();
        return;
      }
      setState(() {
        _connection = connection;
        _snapshot = widget.service.snapshot;
        _isStarting = false;
      });
    } on PairingServiceException catch (error) {
      if (!mounted) return;
      setState(() {
        _serviceFailure = error.failure;
        _isStarting = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _serviceFailure = PairingServiceFailure.listenerFailed;
        _isStarting = false;
      });
    }
  }

  Future<void> _selectTransport(PhoneRemoteTransport transport) async {
    if (transport == _transport || widget.mode != PhonePairingMode.remote) {
      return;
    }
    setState(() {
      _transport = transport;
      _isStarting = true;
      _connection = null;
      _snapshot = null;
      _serviceFailure = null;
      _remoteConnected = false;
    });
    await widget.service.stop();
    if (mounted) await _start();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final viewport = MediaQuery.sizeOf(context);
    final qrSize = (viewport.height * 0.42).clamp(200.0, 320.0).toDouble();

    return Dialog(
      backgroundColor: ZoraColors.surfaceRaised,
      insetPadding: TvMetrics.safe,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.card),
        side: const BorderSide(color: ZoraColors.borderSubtle),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 820),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(Space.s32),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: _buildQrPanel(theme, qrSize)),
              const SizedBox(width: Space.s32),
              Expanded(child: _buildDetails(theme)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildQrPanel(ThemeData theme, double qrSize) {
    if (_isStarting) {
      return Padding(
        padding: const EdgeInsets.all(Space.s32),
        child: Center(
          child: CircularProgressIndicator(
            valueColor: const AlwaysStoppedAnimation<Color>(ZoraColors.text),
          ),
        ),
      );
    }
    if (_serviceFailure case final failure?) {
      return _PairingFailureMessage(failure: failure);
    }
    final connection = _connection;
    if (connection == null) return const SizedBox.shrink();

    return Center(
      child: Container(
        padding: EdgeInsets.all(qrSize >= 320 ? Space.s24 : Space.s16),
        decoration: BoxDecoration(
          color: ZoraColors.text,
          borderRadius: BorderRadius.circular(Radii.control),
        ),
        child: QrImageView(
          data: connection.qrUri.toString(),
          size: qrSize,
          backgroundColor: ZoraColors.text,
          semanticsLabel: 'QR code to connect a phone to Immich TV',
        ),
      ),
    );
  }

  Widget _buildDetails(ThemeData theme) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (widget.mode == PhonePairingMode.remote) ...[
          TvRegion(
            debugLabel: 'pairing-transport',
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: Space.s12,
              runSpacing: Space.s8,
              children: [
                ZoraChip(
                  label: 'TV Server',
                  icon: Icons.wifi_rounded,
                  selected: _transport == PhoneRemoteTransport.wifiServer,
                  autofocus: _transport == PhoneRemoteTransport.wifiServer,
                  onPressed: () => unawaited(
                    _selectTransport(PhoneRemoteTransport.wifiServer),
                  ),
                ),
                ZoraChip(
                  label: 'Bluetooth',
                  icon: Icons.bluetooth_rounded,
                  selected: _transport == PhoneRemoteTransport.bluetooth,
                  autofocus: _transport == PhoneRemoteTransport.bluetooth,
                  onPressed: () => unawaited(
                    _selectTransport(PhoneRemoteTransport.bluetooth),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: Space.s24),
        ],
        Text(
          widget.mode == PhonePairingMode.remote
              ? 'Phone remote'
              : 'Set up with your phone',
          style: ZoraType.h2,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: Space.s12),
        Text(
          widget.mode == PhonePairingMode.remote
              ? _transport == PhoneRemoteTransport.bluetooth
                    ? 'Scan this code from Remote mode in the Immich TV app. Bluetooth connects directly.'
                    : 'Scan the QR to control this TV. Keep both devices on the same Wi‑Fi.'
              : 'Scan the QR with your phone. Keep both devices on the same Wi‑Fi.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: ZoraColors.textSecondary,
          ),
        ),
        const SizedBox(height: Space.s24),
        if (!_isStarting && _serviceFailure == null)
          _PairingStatus(snapshot: _snapshot),
        const SizedBox(height: Space.s24),
        Text(
          widget.mode == PhonePairingMode.remote
              ? _transport == PhoneRemoteTransport.bluetooth
                    ? 'Bluetooth needs a BLE-capable TV. The phone app is required for this connection.'
                    : 'Remote works while this app is open. Disconnect anytime in Settings.'
              : 'Details go straight to this TV. Sign-in stays on the TV.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            color: ZoraColors.textMuted,
          ),
        ),
        const SizedBox(height: Space.s24),
        ZoraButton(
          label: 'Close',
          icon: Icons.close_rounded,
          autofocus: widget.mode != PhonePairingMode.remote,
          onPressed: () => Navigator.of(context).pop(false),
        ),
      ],
    );
  }
}

class _PairingStatus extends StatelessWidget {
  const _PairingStatus({required this.snapshot});

  final PairingSnapshot? snapshot;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final phase = snapshot?.phase;
    // Status reads from a glyph and words, never colour alone.
    final (message, icon) = switch (phase) {
      PairingPhase.waitingForPhone || PairingPhase.approvalPending => (
        'Waiting for your phone…',
        Icons.hourglass_empty_rounded,
      ),
      PairingPhase.active => (
        'Connected. Continue on the TV.',
        Icons.check_circle_outline_rounded,
      ),
      PairingPhase.expired => (
        'Session expired. Scan a new QR code.',
        Icons.schedule_rounded,
      ),
      PairingPhase.revoked => ('Session closed.', Icons.link_off_rounded),
      PairingPhase.stopped ||
      null => ('Session stopped.', Icons.stop_circle_outlined),
    };

    return Column(
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: TvMetrics.iconSizeSmall, color: ZoraColors.text),
            const SizedBox(width: Space.s8),
            Flexible(
              child: Text(
                message,
                textAlign: TextAlign.center,
                style: ZoraType.title,
              ),
            ),
          ],
        ),
        if (snapshot?.verificationCode case final code?) ...[
          const SizedBox(height: Space.s8),
          Text(
            code,
            semanticsLabel: 'Pairing code $code',
            style: theme.textTheme.headlineMedium?.copyWith(
              color: ZoraColors.text,
              letterSpacing: 7,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ],
    );
  }
}

class _PairingFailureMessage extends StatelessWidget {
  const _PairingFailureMessage({required this.failure});

  final PairingServiceFailure failure;

  @override
  Widget build(BuildContext context) {
    final message = switch (failure) {
      PairingServiceFailure.unsupportedPlatform =>
        'Phone setup isn’t available here. Use the TV keyboard instead.',
      PairingServiceFailure.noLocalNetwork =>
        'Connect the TV and your phone to the same network, then try again.',
      PairingServiceFailure.bluetoothUnsupported =>
        'Bluetooth remote is not supported by this TV. Choose TV Server instead.',
      PairingServiceFailure.bluetoothPermissionDenied =>
        'Allow nearby-device access for Immich TV, then choose Bluetooth again.',
      PairingServiceFailure.bluetoothOff =>
        'Turn on Bluetooth on the TV, then choose Bluetooth again.',
      PairingServiceFailure.companionUnavailable =>
        'Phone setup isn’t available. Use the TV keyboard instead.',
      PairingServiceFailure.listenerFailed =>
        'Couldn’t start the local server. Check network permission and try again.',
    };
    return Padding(
      padding: const EdgeInsets.all(Space.s16),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: Theme.of(
          context,
        ).textTheme.bodyLarge?.copyWith(color: ZoraColors.textSecondary),
      ),
    );
  }
}
