import 'package:flutter/material.dart';

import '../../../../core/design_system/components/loading_skeleton.dart';
import '../../../../core/design_system/components/zora_status_view.dart';
import '../../../../core/design_system/foundations/zora_layout.dart';
import '../../../../core/design_system/foundations/zora_typography.dart';

/// Title row plus body for one library section. [actions] sit at the end of
/// the title row and should be one focus region (chips, a shelf).
class LibrarySection extends StatelessWidget {
  const LibrarySection({
    super.key,
    required this.title,
    required this.body,
    this.subtitle,
    this.actions,
    this.leading,
  });

  final String title;
  final String? subtitle;
  final Widget? actions;
  final Widget? leading;
  final Widget body;

  @override
  Widget build(BuildContext context) {
    final titleBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: ZoraType.h2,
        ),
        if (subtitle != null)
          Text(
            subtitle!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: ZoraType.secondary.copyWith(fontFeatures: ZoraType.figures),
          ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: TvMetrics.controlHeight + Space.s8,
          child: Row(
            children: [
              if (leading != null) ...[
                leading!,
                const SizedBox(width: Space.s16),
              ],
              if (actions == null)
                Expanded(child: titleBlock)
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 320),
                  child: titleBlock,
                ),
              if (actions != null) ...[
                const SizedBox(width: Space.s24),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: actions,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: Space.s16),
        Expanded(child: body),
      ],
    );
  }
}

/// Placeholder rows shown while a section loads, sized like the grid.
class GridSkeleton extends StatelessWidget {
  const GridSkeleton({super.key, this.columns = TvMetrics.gridColumns});

  final int columns;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading',
      child: LayoutBuilder(
        builder: (context, constraints) {
          final tile =
              (constraints.maxWidth -
                  Space.s32 -
                  TvMetrics.gridGap * (columns - 1)) /
              columns;
          if (tile <= 0) return const SizedBox.shrink();
          return ClipRect(
            child: Padding(
              padding: const EdgeInsets.all(Space.s16),
              child: Wrap(
                spacing: TvMetrics.gridGap,
                runSpacing: TvMetrics.gridGap,
                children: [
                  for (var i = 0; i < columns * 3; i++)
                    LoadingSkeleton(
                      width: tile,
                      height: tile,
                      borderRadius: Radii.compact,
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// The failure state for a section, with a retry the remote lands on.
class SectionError extends StatelessWidget {
  const SectionError({
    super.key,
    required this.message,
    required this.onRetry,
    this.title = 'This section could not load',
  });

  final String title;
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return ZoraStatusView(
      kind: ZoraStatusKind.error,
      title: title,
      message: message,
      actionLabel: 'Try again',
      onAction: onRetry,
      autofocusAction: true,
    );
  }
}

/// Picks loading, failure, empty or content for a library section.
Widget librarySectionBody({
  required bool loading,
  required bool failed,
  required bool isEmpty,
  required String? errorMessage,
  required VoidCallback onRetry,
  required Widget empty,
  required Widget Function() content,
  Widget skeleton = const GridSkeleton(),
}) {
  if (loading) return skeleton;
  if (failed && isEmpty) {
    return SectionError(
      message: errorMessage ?? 'Try again in a moment.',
      onRetry: onRetry,
    );
  }
  if (isEmpty) return empty;
  return content();
}
