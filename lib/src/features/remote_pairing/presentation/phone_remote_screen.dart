import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../core/design_system/components/zora_buttons.dart';
import '../../../core/design_system/foundations/zora_colors.dart';
import '../../../core/design_system/foundations/zora_layout.dart';
import '../../../core/design_system/foundations/zora_typography.dart';
import '../domain/phone_remote.dart';
import 'phone_remote_dashboard.dart';
import 'view_models/phone_remote_view_model.dart';

/// Phone-side remote: scan the TV's pairing QR, then use the dashboard. The
/// QR decides whether the phone uses TV Server Wi-Fi or Bluetooth.
class PhoneRemoteScreen extends StatelessWidget {
  const PhoneRemoteScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) =>
          PhoneRemoteViewModel(context.read<PhoneRemoteFactory>()()),
      child: const _PhoneRemoteView(),
    );
  }
}

class _PhoneRemoteView extends StatelessWidget {
  const _PhoneRemoteView();

  @override
  Widget build(BuildContext context) {
    final viewModel = context.read<PhoneRemoteViewModel>();
    return BlocBuilder<PhoneRemoteViewModel, PhoneRemoteViewState>(
      builder: (context, state) {
        if (state.isConnected) {
          return PhoneRemoteDashboard(
            connectionLabel: state.connectionLabel,
            textEntry: state.textEntry,
            message: state.message,
            onNavigate: viewModel.navigate,
            onSelect: () => viewModel.command(const PhoneCommand.select()),
            onBack: () => viewModel.command(const PhoneCommand.back()),
            onTextChanged: viewModel.typed,
            onClearText: viewModel.clearTyping,
            onSubmitText: viewModel.submitTyping,
            onDisconnect: viewModel.disconnect,
            onTogglePlayback: () =>
                viewModel.command(const PhoneCommand.togglePlayback()),
            onSeekBackward: () =>
                viewModel.command(const PhoneCommand.seekBy(-10)),
            onSeekForward: () =>
                viewModel.command(const PhoneCommand.seekBy(10)),
          );
        }
        return _ConnectView(state: state);
      },
    );
  }
}

class _ConnectView extends StatelessWidget {
  const _ConnectView({required this.state});

  final PhoneRemoteViewState state;

  Future<void> _scan(BuildContext context) async {
    final viewModel = context.read<PhoneRemoteViewModel>();
    final value = await Navigator.of(
      context,
    ).push<String>(MaterialPageRoute(builder: (_) => const _RemoteQrScanner()));
    if (value != null) await viewModel.connectFromQr(value);
  }

  Future<void> _paste(BuildContext context) async {
    final viewModel = context.read<PhoneRemoteViewModel>();
    final value = await showDialog<String>(
      context: context,
      builder: (context) => const _PasteLinkDialog(),
    );
    if (value != null && value.isNotEmpty) {
      await viewModel.connectFromQr(value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final finding = state.link == PhoneRemoteLink.finding;
    final busy = state.isBusy;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(Space.s24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Icon(
                busy
                    ? Icons.wifi_tethering_rounded
                    : Icons.qr_code_scanner_rounded,
                size: 64,
                color: ZoraColors.text,
              ),
              const SizedBox(height: Space.s24),
              Text(
                finding
                    ? 'Finding your TV'
                    : busy
                    ? 'Connecting to your TV'
                    : 'Connect to your TV',
                textAlign: TextAlign.center,
                style: ZoraType.h2,
              ),
              const SizedBox(height: Space.s12),
              Text(
                finding
                    ? 'Keep the pairing screen open on the TV.'
                    : 'On the TV, open Settings, then Phone remote, and scan '
                          'the QR code it shows. The code picks Wi-Fi or '
                          'Bluetooth for you.',
                textAlign: TextAlign.center,
                style: ZoraType.bodyLarge.copyWith(
                  color: ZoraColors.textSecondary,
                ),
              ),
              if (busy) ...[
                const SizedBox(height: Space.s24),
                const Center(
                  child: SizedBox.square(
                    dimension: 28,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              ],
              if (state.message case final message?) ...[
                const SizedBox(height: Space.s24),
                Container(
                  padding: const EdgeInsets.all(Space.s12),
                  decoration: BoxDecoration(
                    color: ZoraColors.surfaceSubtle,
                    borderRadius: BorderRadius.circular(Radii.control),
                    border: Border.all(color: ZoraColors.borderStrong),
                  ),
                  child: Text(
                    '! $message',
                    textAlign: TextAlign.center,
                    style: ZoraType.secondary.copyWith(color: ZoraColors.text),
                  ),
                ),
              ],
              const SizedBox(height: Space.s32),
              ZoraButton(
                label: finding ? 'Scan QR again' : 'Scan TV QR code',
                icon: Icons.qr_code_scanner_rounded,
                variant: ZoraButtonVariant.primary,
                expand: true,
                onPressed: busy && !finding ? null : () => _scan(context),
              ),
              const SizedBox(height: Space.s8),
              ZoraButton(
                label: finding ? 'Cancel' : 'Paste pairing link',
                variant: ZoraButtonVariant.quiet,
                expand: true,
                onPressed: finding
                    ? context.read<PhoneRemoteViewModel>().cancel
                    : busy
                    ? null
                    : () => _paste(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PasteLinkDialog extends StatefulWidget {
  const _PasteLinkDialog();

  @override
  State<_PasteLinkDialog> createState() => _PasteLinkDialogState();
}

class _PasteLinkDialogState extends State<_PasteLinkDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: ZoraColors.surface,
      title: const Text('Paste the pairing link', style: ZoraType.h3),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: TextInputType.url,
        decoration: const InputDecoration(
          hintText: 'The link in the TV QR code',
        ),
        onSubmitted: (value) => Navigator.of(context).pop(value.trim()),
      ),
      actions: [
        ZoraButton(
          label: 'Cancel',
          variant: ZoraButtonVariant.quiet,
          onPressed: () => Navigator.of(context).pop(),
        ),
        ZoraButton(
          label: 'Connect',
          variant: ZoraButtonVariant.primary,
          onPressed: () => Navigator.of(context).pop(_controller.text.trim()),
        ),
      ],
    );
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
      backgroundColor: ZoraColors.media,
      appBar: AppBar(
        title: const Text('Scan TV QR code'),
        backgroundColor: ZoraColors.canvas,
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
                padding: const EdgeInsets.all(Space.s24),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: ZoraColors.mediaScrim,
                    borderRadius: BorderRadius.circular(Radii.card),
                  ),
                  child: const Padding(
                    padding: EdgeInsets.all(Space.s16),
                    child: Text(
                      'Point the camera at the QR code on the TV.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: ZoraColors.onMedia),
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
