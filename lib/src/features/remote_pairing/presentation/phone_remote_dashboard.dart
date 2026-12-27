import 'package:flutter/material.dart';

import '../../../core/design_system/foundations/app_colors.dart';
import '../../../core/design_system/foundations/app_radii.dart';
import '../../../core/design_system/foundations/app_spacing.dart';
import '../domain/remote_command.dart';

/// Touch-first controls for a phone paired with an Immich TV.
///
/// The dashboard is deliberately transport-neutral. The caller owns pairing,
/// connection state, and translating these callbacks to a Wi-Fi or BLE
/// transport. Text controls are only mounted while a TV text field is focused.
class PhoneRemoteDashboard extends StatefulWidget {
  const PhoneRemoteDashboard({
    super.key,
    required this.connectionLabel,
    required this.isConnected,
    required this.isTextEntryActive,
    required this.onNavigate,
    required this.onSelect,
    required this.onBack,
    required this.onSendText,
    required this.onBackspace,
    required this.onClearText,
    required this.onSubmitText,
    this.onDisconnect,
    this.onTogglePlayback,
    this.onSeekBackward,
    this.onSeekForward,
  });

  final String connectionLabel;
  final bool isConnected;
  final bool isTextEntryActive;
  final ValueChanged<RemoteDirection> onNavigate;
  final VoidCallback onSelect;
  final VoidCallback onBack;
  final ValueChanged<String> onSendText;
  final VoidCallback onBackspace;
  final VoidCallback onClearText;
  final VoidCallback onSubmitText;
  final VoidCallback? onDisconnect;
  final VoidCallback? onTogglePlayback;
  final VoidCallback? onSeekBackward;
  final VoidCallback? onSeekForward;

  @override
  State<PhoneRemoteDashboard> createState() => _PhoneRemoteDashboardState();
}

class _PhoneRemoteDashboardState extends State<PhoneRemoteDashboard> {
  final TextEditingController _textController = TextEditingController();
  final FocusNode _textFocusNode = FocusNode(debugLabel: 'phone-remote-text');
  bool _wasTextEntryActive = false;

  @override
  void didUpdateWidget(covariant PhoneRemoteDashboard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isTextEntryActive && !_wasTextEntryActive) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !widget.isTextEntryActive) return;
        _textFocusNode.requestFocus();
      });
    }
    if (!widget.isTextEntryActive && _wasTextEntryActive) {
      _textController.clear();
      _textFocusNode.unfocus();
    }
    _wasTextEntryActive = widget.isTextEntryActive;
  }

  @override
  void dispose() {
    _textController.dispose();
    _textFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final dpadSize = (size.width * 0.22).clamp(68.0, 88.0).toDouble();

    return ColoredBox(
      color: AppColors.background,
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.lg,
                AppSpacing.lg,
              ),
              children: [
                _ConnectionHeader(
                  label: widget.connectionLabel,
                  isConnected: widget.isConnected,
                  onDisconnect: widget.onDisconnect,
                ),
                const SizedBox(height: AppSpacing.md),
                _ControlButton(
                  label: 'Back',
                  icon: Icons.arrow_back_rounded,
                  onPressed: widget.onBack,
                  expand: true,
                ),
                const SizedBox(height: AppSpacing.lg),
                Center(
                  child: _DirectionPad(
                    buttonSize: dpadSize,
                    onNavigate: widget.onNavigate,
                    onSelect: widget.onSelect,
                  ),
                ),
                if (widget.isTextEntryActive) ...[
                  const SizedBox(height: AppSpacing.lg),
                  _TextEntryPanel(
                    controller: _textController,
                    focusNode: _textFocusNode,
                    onSend: () {
                      final text = _textController.text;
                      if (text.isEmpty) return;
                      widget.onSendText(text);
                      _textController.clear();
                    },
                    onBackspace: widget.onBackspace,
                    onClear: () {
                      _textController.clear();
                      widget.onClearText();
                    },
                    onSubmit: widget.onSubmitText,
                  ),
                ],
                if (widget.onTogglePlayback != null ||
                    widget.onSeekBackward != null ||
                    widget.onSeekForward != null) ...[
                  const SizedBox(height: AppSpacing.lg),
                  _PlaybackControls(
                    onSeekBackward: widget.onSeekBackward,
                    onTogglePlayback: widget.onTogglePlayback,
                    onSeekForward: widget.onSeekForward,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ConnectionHeader extends StatelessWidget {
  const _ConnectionHeader({
    required this.label,
    required this.isConnected,
    this.onDisconnect,
  });

  final String label;
  final bool isConnected;
  final VoidCallback? onDisconnect;

  @override
  Widget build(BuildContext context) {
    final color = isConnected ? AppColors.success : AppColors.warning;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Semantics(
            label: isConnected ? 'Connected' : 'Disconnected',
            child: Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (onDisconnect != null)
            TextButton.icon(
              onPressed: onDisconnect,
              icon: const Icon(Icons.link_off_rounded, size: 18),
              label: const Text('Disconnect'),
            ),
        ],
      ),
    );
  }
}

class _DirectionPad extends StatelessWidget {
  const _DirectionPad({
    required this.buttonSize,
    required this.onNavigate,
    required this.onSelect,
  });

  final double buttonSize;
  final ValueChanged<RemoteDirection> onNavigate;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    Widget key({
      required String label,
      required IconData icon,
      required VoidCallback onPressed,
      bool primary = false,
    }) {
      return SizedBox(
        width: buttonSize,
        height: buttonSize,
        child: Semantics(
          button: true,
          label: label,
          child: Material(
            color: primary ? AppColors.primary : AppColors.surface,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onPressed,
              child: Icon(
                icon,
                size: primary ? 30 : 34,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ),
      );
    }

    final gap = buttonSize * .12;
    return Semantics(
      container: true,
      label: 'TV navigation pad',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          key(
            label: 'Up',
            icon: Icons.keyboard_arrow_up_rounded,
            onPressed: () => onNavigate(RemoteDirection.up),
          ),
          SizedBox(height: gap),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              key(
                label: 'Left',
                icon: Icons.keyboard_arrow_left_rounded,
                onPressed: () => onNavigate(RemoteDirection.left),
              ),
              SizedBox(width: gap),
              key(
                label: 'OK',
                icon: Icons.circle,
                onPressed: onSelect,
                primary: true,
              ),
              SizedBox(width: gap),
              key(
                label: 'Right',
                icon: Icons.keyboard_arrow_right_rounded,
                onPressed: () => onNavigate(RemoteDirection.right),
              ),
            ],
          ),
          SizedBox(height: gap),
          key(
            label: 'Down',
            icon: Icons.keyboard_arrow_down_rounded,
            onPressed: () => onNavigate(RemoteDirection.down),
          ),
        ],
      ),
    );
  }
}

class _TextEntryPanel extends StatelessWidget {
  const _TextEntryPanel({
    required this.controller,
    required this.focusNode,
    required this.onSend,
    required this.onBackspace,
    required this.onClear,
    required this.onSubmit,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onSend;
  final VoidCallback onBackspace;
  final VoidCallback onClear;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Type on TV',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  focusNode: focusNode,
                  autofocus: true,
                  maxLength: 256,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => onSend(),
                  decoration: const InputDecoration(
                    hintText: 'Type here…',
                    counterText: '',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              IconButton.filled(
                tooltip: 'Send text to TV',
                onPressed: onSend,
                icon: const Icon(Icons.send_rounded),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              OutlinedButton.icon(
                onPressed: onBackspace,
                icon: const Icon(Icons.backspace_outlined),
                label: const Text('Backspace'),
              ),
              OutlinedButton.icon(
                onPressed: onClear,
                icon: const Icon(Icons.clear_rounded),
                label: const Text('Clear TV field'),
              ),
              OutlinedButton.icon(
                onPressed: onSubmit,
                icon: const Icon(Icons.keyboard_return_rounded),
                label: const Text('Done'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PlaybackControls extends StatelessWidget {
  const _PlaybackControls({
    this.onSeekBackward,
    this.onTogglePlayback,
    this.onSeekForward,
  });

  final VoidCallback? onSeekBackward;
  final VoidCallback? onTogglePlayback;
  final VoidCallback? onSeekForward;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (onSeekBackward != null)
          Expanded(
            child: _ControlButton(
              label: 'Back 10 seconds',
              icon: Icons.replay_10_rounded,
              onPressed: onSeekBackward!,
            ),
          ),
        if (onTogglePlayback != null) ...[
          if (onSeekBackward != null) const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: _ControlButton(
              label: 'Play or pause',
              icon: Icons.play_arrow_rounded,
              onPressed: onTogglePlayback!,
            ),
          ),
        ],
        if (onSeekForward != null) ...[
          if (onSeekBackward != null || onTogglePlayback != null)
            const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: _ControlButton(
              label: 'Forward 10 seconds',
              icon: Icons.forward_10_rounded,
              onPressed: onSeekForward!,
            ),
          ),
        ],
      ],
    );
  }
}

class _ControlButton extends StatelessWidget {
  const _ControlButton({
    required this.label,
    required this.icon,
    required this.onPressed,
    this.expand = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: expand ? double.infinity : null,
      height: 54,
      child: OutlinedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon),
        label: Text(label),
      ),
    );
  }
}
