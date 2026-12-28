import 'package:flutter/material.dart';

import '../../../../core/config/performance_config.dart';
import '../../../../core/design_system/foundations/zora_colors.dart';
import '../../../../core/design_system/foundations/zora_layout.dart';
import '../../../../core/design_system/foundations/zora_typography.dart';
import '../../../../core/domain/entities/asset_summary.dart';
import '../../../../core/domain/entities/authenticated_session.dart';
import '../../../../core/tv/tv_traversal_policy.dart';
import '../../../slideshow/domain/slideshow_page_loader.dart';
import '../../domain/asset_grouping.dart';
import 'asset_tile.dart';
import 'open_asset_viewer.dart';

/// A virtualised photo grid for TV: one lazily built list of day headings and
/// fixed-height rows of [TvMetrics.gridColumns] tiles. Only visible rows are
/// built, unlike a shrink-wrapped grid per day, so long timelines stay cheap
/// on low-end TVs. Asks for the next page as the end comes into view.
class AssetGrid extends StatefulWidget {
  const AssetGrid({
    super.key,
    required this.session,
    required this.assets,
    required this.storageKey,
    this.groupByDay = true,
    this.hasMore = false,
    this.isLoadingMore = false,
    this.onLoadMore,
    this.slideshowPageLoader,
    this.autofocusFirst = true,
    this.columns = TvMetrics.gridColumns,
  });

  final AuthenticatedSession session;
  final List<AssetSummary> assets;
  final String storageKey;
  final bool groupByDay;
  final bool hasMore;
  final bool isLoadingMore;
  final VoidCallback? onLoadMore;
  final SlideshowPageLoader? slideshowPageLoader;

  /// Focuses the first tile when nothing else on the page has focus.
  final bool autofocusFirst;
  final int columns;

  @override
  State<AssetGrid> createState() => _AssetGridState();
}

sealed class _Row {
  const _Row();
}

class _HeadingRow extends _Row {
  const _HeadingRow(this.label);
  final String label;
}

class _TilesRow extends _Row {
  const _TilesRow(this.start, this.count);
  final int start;
  final int count;
}

class _FooterRow extends _Row {
  const _FooterRow();
}

class _AssetGridState extends State<AssetGrid> {
  static const _headingHeight = 44.0;
  static const _loadAhead = 900.0;

  final _controller = ScrollController();
  late List<_Row> _rows;

  @override
  void initState() {
    super.initState();
    _rows = _buildRows();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// A short first page never scrolls, so no scroll notification would ask
  /// for the next one. Check after layout instead.
  void _checkFillsViewport() {
    if (!widget.hasMore || widget.isLoadingMore) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_controller.hasClients) return;
      final position = _controller.position;
      if (!position.hasContentDimensions) return;
      if (widget.hasMore &&
          !widget.isLoadingMore &&
          position.extentAfter < _loadAhead) {
        widget.onLoadMore?.call();
      }
    });
  }

  @override
  void didUpdateWidget(covariant AssetGrid oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.assets, widget.assets) ||
        oldWidget.groupByDay != widget.groupByDay ||
        oldWidget.columns != widget.columns ||
        oldWidget.hasMore != widget.hasMore ||
        oldWidget.isLoadingMore != widget.isLoadingMore) {
      _rows = _buildRows();
    }
  }

  List<_Row> _buildRows() {
    final columns = widget.columns;
    final rows = <_Row>[];
    void addTiles(int start, int count) {
      for (var offset = 0; offset < count; offset += columns) {
        final remaining = count - offset;
        rows.add(
          _TilesRow(start + offset, remaining < columns ? remaining : columns),
        );
      }
    }

    if (widget.groupByDay) {
      for (final group in groupAssetsByDay(widget.assets)) {
        rows.add(_HeadingRow(formatDayHeading(group.day)));
        addTiles(group.start, group.count);
      }
    } else {
      addTiles(0, widget.assets.length);
    }
    if (widget.hasMore || widget.isLoadingMore) rows.add(const _FooterRow());
    return rows;
  }

  bool _onScroll(ScrollNotification notification) {
    final metrics = notification.metrics;
    if (metrics.axis == Axis.vertical &&
        widget.hasMore &&
        !widget.isLoadingMore &&
        metrics.extentAfter < _loadAhead) {
      widget.onLoadMore?.call();
    }
    return false;
  }

  List<List<String>> _nearby(int index) {
    final reach =
        PerformanceConfig.prefetchWindowForCrossAxisCount(widget.columns) ~/ 2;
    final assets = widget.assets;
    return [
      for (var distance = 1; distance <= reach; distance++)
        for (final i in [index - distance, index + distance])
          if (i >= 0 && i < assets.length && assets[i].thumbnailUrls.isNotEmpty)
            assets[i].thumbnailUrls,
    ];
  }

  void _open(int index) {
    openAssetViewer(
      context,
      session: widget.session,
      assets: widget.assets,
      index: index,
      slideshowPageLoader: widget.slideshowPageLoader,
      hasMoreSlideshowPages: widget.hasMore,
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Room on every side for the focus ring and scale of edge tiles.
        const inset = Space.s16;
        final width = constraints.maxWidth - inset * 2;
        final columns = widget.columns;
        final tile = (width - TvMetrics.gridGap * (columns - 1)) / columns;
        // A layout pass before the shell has its final size can be tiny.
        if (tile <= 0) return const SizedBox.shrink();
        final rowHeight = tile + TvMetrics.gridGap;
        _checkFillsViewport();

        return TvRegion(
          debugLabel: 'asset-grid',
          primary: true,
          child: NotificationListener<ScrollNotification>(
            onNotification: _onScroll,
            child: ListView.builder(
              key: PageStorageKey<String>(widget.storageKey),
              controller: _controller,
              padding: const EdgeInsets.fromLTRB(
                inset,
                inset,
                inset,
                TvMetrics.scrollEnd,
              ),
              cacheExtent: rowHeight * 2,
              itemCount: _rows.length,
              itemBuilder: (context, index) => switch (_rows[index]) {
                _HeadingRow(:final label) => SizedBox(
                  height: _headingHeight,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(label, style: ZoraType.title),
                  ),
                ),
                _TilesRow(:final start, :final count) => SizedBox(
                  height: rowHeight,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var i = 0; i < count; i++) ...[
                        if (i > 0) const SizedBox(width: TvMetrics.gridGap),
                        SizedBox.square(
                          dimension: tile,
                          child: AssetTile(
                            key: ValueKey(widget.assets[start + i].id),
                            session: widget.session,
                            asset: widget.assets[start + i],
                            autofocus: widget.autofocusFirst && start + i == 0,
                            prefetchUrls: () => _nearby(start + i),
                            onPressed: () => _open(start + i),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                _FooterRow() => SizedBox(
                  height: TvMetrics.rowHeight,
                  child: Center(
                    child: widget.isLoadingMore
                        ? const SizedBox.square(
                            dimension: TvMetrics.iconSize,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(
                            'More photos load as you scroll',
                            style: ZoraType.secondary.copyWith(
                              color: ZoraColors.textMuted,
                            ),
                          ),
                  ),
                ),
              },
            ),
          ),
        );
      },
    );
  }
}
