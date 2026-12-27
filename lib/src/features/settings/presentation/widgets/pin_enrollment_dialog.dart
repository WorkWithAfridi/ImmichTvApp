import 'package:flutter/material.dart';

import '../../../../core/design_system/components/on_screen_keyboard/on_screen_keyboard.dart';
import '../../../../core/design_system/components/zora_buttons.dart';
import '../../../../core/design_system/components/zora_dialog.dart';
import '../../../../core/design_system/foundations/zora_colors.dart';
import '../../../../core/design_system/foundations/zora_layout.dart';
import '../../../../core/design_system/foundations/zora_typography.dart';

/// Asks for a new 4-digit profile PIN on the TV number pad. [onSave] returns
/// whether the PIN was stored; the dialog closes with `true` once it was.
class PinEnrollmentDialog extends StatefulWidget {
  const PinEnrollmentDialog({super.key, required this.onSave});

  final Future<bool> Function(String pin) onSave;

  static const length = 4;

  static Future<bool?> show(
    BuildContext context, {
    required Future<bool> Function(String pin) onSave,
  }) {
    return showZoraDialog<bool>(
      context: context,
      builder: (_) => PinEnrollmentDialog(onSave: onSave),
    );
  }

  @override
  State<PinEnrollmentDialog> createState() => _PinEnrollmentDialogState();
}

class _PinEnrollmentDialogState extends State<PinEnrollmentDialog> {
  final _controller = TextEditingController();
  final _firstKey = FocusNode(debugLabel: 'pin.keypad');
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _firstKey.requestFocus();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _firstKey.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final pin = _controller.text;
    if (pin.length != PinEnrollmentDialog.length) {
      setState(() => _error = 'Enter a 4-digit PIN.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final saved = await widget.onSave(pin);
    if (!mounted) return;
    if (saved) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _saving = false;
        _error = 'That PIN could not be saved.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return ZoraDialog(
      title: 'Create a 4-digit PIN',
      message: 'You will need it whenever you switch back to this profile.',
      width: 640,
      content: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _controller,
                  builder: (context, value, _) =>
                      _PinSlots(filled: value.text.length),
                ),
                if (_error != null) ...[
                  const SizedBox(height: Space.s12),
                  Row(
                    children: [
                      const Icon(
                        Icons.error_outline_rounded,
                        size: TvMetrics.iconSizeSmall,
                        color: ZoraColors.negativeText,
                      ),
                      const SizedBox(width: Space.s8),
                      Flexible(
                        child: Text(
                          _error!,
                          style: ZoraType.secondary.copyWith(
                            color: ZoraColors.negativeText,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: Space.s24),
          SizedBox(
            width: 280,
            child: OnScreenKeyboard(
              controller: _controller,
              firstKeyFocusNode: _firstKey,
              type: OnScreenKeyboardType.numeric,
              enabled: !_saving,
              allowDecimal: false,
              showDecimalButton: false,
              showDoneButton: false,
              includeSafeAreaBottomPadding: false,
              maxLength: PinEnrollmentDialog.length,
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
            ),
          ),
        ],
      ),
      actions: [
        ZoraButton(
          label: 'Cancel',
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
        ),
        ZoraButton(
          label: 'Save PIN',
          variant: ZoraButtonVariant.primary,
          busy: _saving,
          onPressed: _saving ? null : _save,
        ),
      ],
    );
  }
}

class _PinSlots extends StatelessWidget {
  const _PinSlots({required this.filled});

  final int filled;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$filled of ${PinEnrollmentDialog.length} digits entered',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < PinEnrollmentDialog.length; i++)
            Container(
              width: 44,
              height: 52,
              margin: const EdgeInsets.symmetric(horizontal: Space.s4),
              decoration: BoxDecoration(
                color: ZoraColors.surfaceSubtle,
                borderRadius: BorderRadius.circular(Radii.compact),
                border: Border.all(
                  color: i == filled
                      ? ZoraColors.borderStrong
                      : ZoraColors.borderSubtle,
                ),
              ),
              alignment: Alignment.center,
              child: i < filled
                  ? const Icon(Icons.circle, size: 12, color: ZoraColors.text)
                  : null,
            ),
        ],
      ),
    );
  }
}
