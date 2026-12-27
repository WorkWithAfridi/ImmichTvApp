import 'package:flutter/material.dart';

import '../../tv/tv_traversal_policy.dart';
import '../foundations/zora_colors.dart';
import '../foundations/zora_layout.dart';
import '../foundations/zora_typography.dart';

/// Shows a ZORA TV dialog. The dialog route owns its own focus scope, so focus
/// cannot escape to the screen behind; Back (remote), Escape and B close it,
/// and focus returns to the control that opened it.
Future<T?> showZoraDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) {
  return showDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierColor: ZoraColors.scrim,
    useSafeArea: false,
    builder: builder,
  );
}

/// The ZORA TV dialog panel: a raised surface with a title, optional body
/// and a row of actions. Give one action `autofocus: true` so the dialog
/// opens with focus on its main action.
class ZoraDialog extends StatelessWidget {
  const ZoraDialog({
    super.key,
    required this.title,
    this.message,
    this.icon,
    this.content,
    this.actions = const [],
    this.width = 520,
  });

  final String title;
  final String? message;
  final IconData? icon;
  final Widget? content;
  final List<Widget> actions;
  final double width;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: TvMetrics.safe,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: width),
        child: Padding(
          padding: const EdgeInsets.all(Space.s32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 32, color: ZoraColors.text),
                const SizedBox(height: Space.s16),
              ],
              Text(title, style: ZoraType.h2),
              if (message != null) ...[
                const SizedBox(height: Space.s12),
                Text(
                  message!,
                  style: ZoraType.bodyLarge.copyWith(
                    color: ZoraColors.textSecondary,
                  ),
                ),
              ],
              if (content != null) ...[
                const SizedBox(height: Space.s24),
                Flexible(child: content!),
              ],
              if (actions.isNotEmpty) ...[
                const SizedBox(height: Space.s32),
                TvRegion(
                  debugLabel: 'dialog-actions',
                  child: Wrap(
                    spacing: Space.s12,
                    runSpacing: Space.s12,
                    children: actions,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
