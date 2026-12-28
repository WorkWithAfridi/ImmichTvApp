import 'package:flutter/material.dart';

import '../../../../core/design_system/components/zora_focus_frame.dart';
import '../../../../core/design_system/foundations/zora_colors.dart';
import '../../../../core/design_system/foundations/zora_layout.dart';
import '../../../../core/design_system/foundations/zora_typography.dart';
import '../../../../core/tv/tv_focusable.dart';

/// Non-modal, focusable status shown when a refresh fails. It sits over the
/// content instead of replacing it, so loaded photos stay browsable offline.
class ConnectivityBanner extends StatelessWidget {
  const ConnectivityBanner({
    super.key,
    required this.lastUpdatedAt,
    required this.onRetry,
  });

  final DateTime? lastUpdatedAt;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final updated = lastUpdatedAt == null
        ? null
        : MaterialLocalizations.of(
            context,
          ).formatTimeOfDay(TimeOfDay.fromDateTime(lastUpdatedAt!));
    return TvFocusable(
      onPressed: onRetry,
      semanticLabel: updated == null
          ? 'Offline. Showing cached library. Activate to retry.'
          : 'Offline. Showing library from $updated. Activate to retry.',
      builder: (context, state) {
        final colors = ZoraControlColors.resolve(focused: state.isActive);
        final secondary = state.isActive
            ? ZoraColors.onPrimary.withValues(alpha: 0.72)
            : ZoraColors.textSecondary;
        return ZoraControlSurface(
          colors: colors,
          focused: state.isActive,
          padding: const EdgeInsets.symmetric(
            horizontal: Space.s16,
            vertical: Space.s8,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.cloud_off_outlined,
                size: TvMetrics.iconSizeSmall,
                color: colors.ink,
              ),
              const SizedBox(width: Space.s12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Offline — showing cached photos',
                    style: ZoraType.control.copyWith(color: colors.ink),
                  ),
                  if (updated != null)
                    Text(
                      'Last updated $updated',
                      style: ZoraType.label.copyWith(color: secondary),
                    ),
                ],
              ),
              const SizedBox(width: Space.s12),
              Icon(
                Icons.refresh_rounded,
                size: TvMetrics.iconSizeSmall,
                color: colors.ink,
              ),
            ],
          ),
        );
      },
    );
  }
}
