import 'package:flutter/material.dart';

import '../foundations/zora_colors.dart';
import '../foundations/zora_layout.dart';
import '../foundations/zora_typography.dart';
import 'zora_buttons.dart';

enum ZoraStatusKind { loading, empty, error, offline, info }

/// A full-region system state: loading, empty, error, offline or info.
/// Each names the condition with a glyph and words (never tone alone) and,
/// where something can be done, offers the next action as a focusable button.
class ZoraStatusView extends StatelessWidget {
  const ZoraStatusView({
    super.key,
    required this.kind,
    required this.title,
    this.message,
    this.actionLabel,
    this.onAction,
    this.secondaryActionLabel,
    this.onSecondaryAction,
    this.autofocusAction = false,
    this.icon,
  });

  final ZoraStatusKind kind;
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String? secondaryActionLabel;
  final VoidCallback? onSecondaryAction;
  final bool autofocusAction;
  final IconData? icon;

  IconData get _glyph =>
      icon ??
      switch (kind) {
        ZoraStatusKind.loading => Icons.hourglass_empty_rounded,
        ZoraStatusKind.empty => Icons.photo_library_outlined,
        ZoraStatusKind.error => Icons.error_outline_rounded,
        ZoraStatusKind.offline => Icons.cloud_off_rounded,
        ZoraStatusKind.info => Icons.info_outline_rounded,
      };

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Semantics(
          liveRegion: kind != ZoraStatusKind.empty,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (kind == ZoraStatusKind.loading)
                const SizedBox.square(
                  dimension: 36,
                  child: CircularProgressIndicator(strokeWidth: 3),
                )
              else
                Icon(_glyph, size: 36, color: ZoraColors.textSecondary),
              const SizedBox(height: Space.s16),
              Text(title, textAlign: TextAlign.center, style: ZoraType.h3),
              if (message != null) ...[
                const SizedBox(height: Space.s8),
                Text(
                  message!,
                  textAlign: TextAlign.center,
                  style: ZoraType.secondary,
                ),
              ],
              if (onAction != null || onSecondaryAction != null) ...[
                const SizedBox(height: Space.s24),
                Wrap(
                  spacing: Space.s12,
                  runSpacing: Space.s12,
                  alignment: WrapAlignment.center,
                  children: [
                    if (onAction != null)
                      ZoraButton(
                        label: actionLabel ?? 'Try again',
                        icon: kind == ZoraStatusKind.error ||
                                kind == ZoraStatusKind.offline
                            ? Icons.refresh_rounded
                            : null,
                        variant: ZoraButtonVariant.primary,
                        autofocus: autofocusAction,
                        onPressed: onAction,
                      ),
                    if (onSecondaryAction != null)
                      ZoraButton(
                        label: secondaryActionLabel ?? 'Back',
                        onPressed: onSecondaryAction,
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A screen or section title with optional supporting text and trailing
/// controls, aligned to the TV safe area by its parent.
class ZoraSectionHeader extends StatelessWidget {
  const ZoraSectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.large = true,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final bool large;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: large ? ZoraType.h1 : ZoraType.h3,
              ),
              if (subtitle != null) ...[
                const SizedBox(height: Space.s4),
                Text(
                  subtitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ZoraType.secondary.copyWith(
                    fontFeatures: ZoraType.figures,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: Space.s16),
          trailing!,
        ],
      ],
    );
  }
}
