import 'package:flutter/widgets.dart';

import '../../../core/domain/entities/asset_summary.dart';
import '../../../core/domain/entities/authenticated_session.dart';
import '../domain/slideshow_page_loader.dart';
import 'slideshow_player_screen.dart';
import 'slideshow_setup_dialog.dart';

/// Asks how to play, then runs a slideshow of the photos in [assets].
///
/// Used by the viewer and by every collection (albums, people, places,
/// memories, favorites, search). Videos are skipped. [startAt] picks the first
/// photo; with [pageLoader] more photos load as the slideshow plays.
Future<void> startSlideshow(
  BuildContext context, {
  required List<AssetSummary> assets,
  required AuthenticatedSession session,
  String? startAt,
  SlideshowPageLoader? pageLoader,
  bool hasMore = false,
}) async {
  final photos = assets.where((a) => !a.isVideo).toList(growable: false);
  if (photos.isEmpty && !hasMore) return;
  final options = await SlideshowSetupDialog.show(
    context,
    photoCount: photos.length,
    totalAssetCount: assets.length,
    skipsVideos: photos.length != assets.length,
    hasMore: hasMore,
  );
  if (options == null || !context.mounted || photos.isEmpty) return;
  final start = startAt == null
      ? 0
      : photos.indexWhere((asset) => asset.id == startAt);
  await SlideshowPlayerScreen.show(
    context,
    assets: photos,
    accessToken: session.accessToken,
    authMethod: session.authMethod,
    initialDurationSeconds: options.durationSeconds,
    initialIndex: start < 0 ? 0 : start,
    shuffle: options.shuffle,
    kenBurns: options.kenBurns,
    pageLoader: pageLoader == null
        ? null
        : () async {
            final page = await pageLoader();
            return SlideshowPage(
              items: page.items.where((a) => !a.isVideo).toList(),
              hasMore: page.hasMore,
            );
          },
    hasMorePages: hasMore,
  );
}

/// Runs a slideshow of the photos in [assets] at once, with the options used
/// last. [inOrder] ignores a remembered shuffle, for photos that tell a story.
/// Returns false when there is no photo to show.
Future<bool> playSlideshowNow(
  BuildContext context, {
  required List<AssetSummary> assets,
  required AuthenticatedSession session,
  bool inOrder = false,
}) async {
  final photos = assets.where((a) => !a.isVideo).toList(growable: false);
  if (photos.isEmpty) return false;
  final options = SlideshowOptions.last;
  await SlideshowPlayerScreen.show(
    context,
    assets: photos,
    accessToken: session.accessToken,
    authMethod: session.authMethod,
    initialDurationSeconds: options.durationSeconds,
    shuffle: options.shuffle && !inOrder,
    kenBurns: options.kenBurns,
  );
  return true;
}
