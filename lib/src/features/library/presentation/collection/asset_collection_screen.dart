import '../../../slideshow/presentation/start_slideshow.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/design_system/components/zora_buttons.dart';
import '../../../../core/design_system/components/zora_status_view.dart';
import '../../../../core/design_system/foundations/zora_colors.dart';
import '../../../../core/design_system/foundations/zora_layout.dart';
import '../../../../core/domain/entities/asset_sort_order.dart';
import '../../../../core/domain/entities/authenticated_session.dart';
import '../../../../core/domain/repositories/media_repository.dart';
import '../../../../core/tv/tv_traversal_policy.dart';
import '../../domain/asset_collection_source.dart';
import '../../domain/asset_grouping.dart';
import '../widgets/asset_grid.dart';
import '../widgets/library_section.dart';
import '../view_models/asset_collection_state.dart';
import '../view_models/asset_collection_view_model.dart';

/// The photos of one album, person, place or memory year, as a pushed route.
/// Back returns to the card that opened it.
class AssetCollectionScreen extends StatelessWidget {
  const AssetCollectionScreen({
    super.key,
    required this.session,
    required this.source,
  });

  final AuthenticatedSession session;
  final AssetCollectionSource source;

  static Future<void> open(
    BuildContext context, {
    required AuthenticatedSession session,
    required AssetCollectionSource source,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AssetCollectionScreen(session: session, source: source),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => AssetCollectionViewModel(
        repository: context.read<MediaRepository>(),
        session: session,
        source: source,
      )..load(),
      child: Scaffold(
        backgroundColor: ZoraColors.canvas,
        body: Padding(
          // The grid scrolls to the bottom edge and pads its own end.
          padding: TvMetrics.safe.copyWith(
            right: TvMetrics.contentRight,
            bottom: 0,
          ),
          child: BlocBuilder<AssetCollectionViewModel, AssetCollectionState>(
            builder: (context, state) {
              final viewModel = context.read<AssetCollectionViewModel>();
              return LibrarySection(
                leading: ZoraIconButton(
                  icon: Icons.arrow_back_rounded,
                  label: 'Back',
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
                title: source.title,
                subtitle: switch (state.status) {
                  AssetCollectionStatus.success when state.hasMore =>
                    source.subtitle,
                  AssetCollectionStatus.success => photoCount(
                    state.assets.length,
                  ),
                  _ => source.subtitle,
                },
                actions: SectionActions(
                  sort: source.supportsSort
                      ? SortChips(
                          value: state.sortOrder,
                          onChanged: viewModel.setSortOrder,
                        )
                      : null,
                  onSlideshow:
                      state.status == AssetCollectionStatus.success &&
                          state.assets.any((a) => !a.isVideo)
                      ? () => startSlideshow(
                          context,
                          assets: state.assets,
                          session: session,
                          pageLoader: viewModel.fetchMoreForSlideshow,
                          hasMore: state.hasMore,
                        )
                      : null,
                ),
                body: switch (state.status) {
                  AssetCollectionStatus.loading => const GridSkeleton(),
                  AssetCollectionStatus.failure => SectionError(
                    message: state.errorMessage ?? 'Try again in a moment.',
                    onRetry: viewModel.load,
                  ),
                  AssetCollectionStatus.success when state.assets.isEmpty =>
                    const ZoraStatusView(
                      kind: ZoraStatusKind.empty,
                      title: 'No photos here yet',
                      message:
                          'Photos that can be shown on this TV will appear here.',
                    ),
                  AssetCollectionStatus.success => AssetGrid(
                    session: session,
                    assets: state.assets,
                    storageKey: '${source.key}-${state.sortOrder.name}',
                    hasMore: state.hasMore,
                    isLoadingMore: state.isLoadingMore,
                    onLoadMore: viewModel.loadMore,
                    slideshowPageLoader: viewModel.fetchMoreForSlideshow,
                  ),
                },
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Header actions for a photo section: optional sort chips, then a
/// Slideshow button once there are photos to show.
class SectionActions extends StatelessWidget {
  const SectionActions({super.key, this.sort, this.onSlideshow});

  final Widget? sort;
  final VoidCallback? onSlideshow;

  @override
  Widget build(BuildContext context) {
    final sort = this.sort;
    return TvRegion(
      debugLabel: 'section-actions',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ?sort,
          if (sort != null && onSlideshow != null)
            const SizedBox(width: Space.s16),
          if (onSlideshow != null)
            ZoraButton(
              label: 'Slideshow',
              icon: Icons.slideshow_rounded,
              onPressed: onSlideshow,
            ),
        ],
      ),
    );
  }
}

/// Newest-first / oldest-first chips shared by Favorites and collections.
class SortChips extends StatelessWidget {
  const SortChips({super.key, required this.value, required this.onChanged});

  final AssetSortOrder value;
  final ValueChanged<AssetSortOrder> onChanged;

  @override
  Widget build(BuildContext context) {
    return TvRegion(
      debugLabel: 'sort',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ZoraChip(
            label: 'Newest',
            selected: value == AssetSortOrder.newestFirst,
            onPressed: () => onChanged(AssetSortOrder.newestFirst),
          ),
          const SizedBox(width: Space.s8),
          ZoraChip(
            label: 'Oldest',
            selected: value == AssetSortOrder.oldestFirst,
            onPressed: () => onChanged(AssetSortOrder.oldestFirst),
          ),
        ],
      ),
    );
  }
}
