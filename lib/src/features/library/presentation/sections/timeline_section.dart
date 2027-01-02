import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/design_system/components/zora_buttons.dart';
import '../../../../core/design_system/components/zora_status_view.dart';
import '../../../../core/design_system/foundations/zora_layout.dart';
import '../../../../core/domain/entities/authenticated_session.dart';
import '../../../../core/tv/tv_shelf.dart';
import '../view_models/library_state.dart';
import '../view_models/library_view_model.dart';
import '../widgets/asset_grid.dart';
import '../widgets/library_section.dart';

/// Every photo by day, filtered to one year or all of them.
class TimelineSection extends StatelessWidget {
  const TimelineSection({super.key, required this.session});

  final AuthenticatedSession session;

  /// How many years back the year shelf reaches.
  static const yearsBack = 50;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LibraryViewModel, LibraryState>(
      buildWhen: (a, b) =>
          a.status != b.status ||
          a.timeline != b.timeline ||
          a.timelineNextPage != b.timelineNextPage ||
          a.isLoadingMore != b.isLoadingMore ||
          a.selectedTimelineYear != b.selectedTimelineYear ||
          a.errorMessage != b.errorMessage,
      builder: (context, state) {
        final viewModel = context.read<LibraryViewModel>();
        final year = state.timelineYearFilter;
        return LibrarySection(
          title: 'Timeline',
          subtitle: year == null ? 'All years' : '$year',
          actions: _YearShelf(
            selected: state.selectedTimelineYear,
            onSelected: viewModel.selectTimelineYear,
          ),
          body: librarySectionBody(
            loading: state.status == LibraryLoadStatus.loading,
            failed: state.status == LibraryLoadStatus.failure,
            isEmpty: state.timeline.isEmpty,
            errorMessage: state.errorMessage,
            onRetry: viewModel.retry,
            empty: ZoraStatusView(
              kind: ZoraStatusKind.empty,
              title: year == null ? 'No photos yet' : 'No photos in $year',
              message: year == null
                  ? 'Photos uploaded to Immich will appear here.'
                  : 'Pick another year above, or All years.',
            ),
            content: () => AssetGrid(
              session: session,
              assets: state.timeline,
              storageKey: 'timeline-${state.selectedTimelineYear}',
              hasMore: state.hasMoreTimeline,
              isLoadingMore: state.isLoadingMore,
              onLoadMore: viewModel.loadMore,
              slideshowPageLoader: viewModel.fetchMoreForSlideshow,
            ),
          ),
        );
      },
    );
  }
}

class _YearShelf extends StatelessWidget {
  const _YearShelf({required this.selected, required this.onSelected});

  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final current = DateTime.now().year;
    int yearAt(int index) =>
        index == 0 ? LibraryState.allTimelineYears : current - index + 1;
    return TvShelf(
      debugLabel: 'years',
      itemCount: TimelineSection.yearsBack + 2,
      itemExtent: 112,
      height: TvMetrics.controlHeight + Space.s8,
      gap: 8,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      bleedRight: TvMetrics.contentRight,
      itemBuilder: (context, index, focusNode) {
        final year = yearAt(index);
        return ZoraChip(
          focusNode: focusNode,
          label: year == LibraryState.allTimelineYears ? 'All' : '$year',
          selected: year == selected,
          onPressed: () => onSelected(year),
        );
      },
    );
  }
}
