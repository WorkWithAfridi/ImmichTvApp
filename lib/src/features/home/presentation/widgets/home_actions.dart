import 'package:flutter/material.dart';

import '../../../../core/domain/entities/asset_summary.dart';
import '../../../../core/domain/entities/authenticated_session.dart';
import '../../../library/domain/asset_collection_source.dart';
import '../../../library/presentation/collection/asset_collection_screen.dart';
import '../../../library/presentation/widgets/open_asset_viewer.dart';
import '../../../slideshow/presentation/start_slideshow.dart';
import '../../domain/home_feed.dart';
import '../view_models/for_you_view_model.dart';

/// Opens the photos of [story] as a collection.
Future<void> openStory(
  BuildContext context, {
  required AuthenticatedSession session,
  required ForYouViewModel viewModel,
  required HomeStory story,
}) {
  final days = story.days;
  final title = story.overline.isEmpty ? story.title : _collectionTitle(story);
  return AssetCollectionScreen.open(
    context,
    session: session,
    source: story.pagesDays && days != null
        ? PagedCollection(
            id: story.id,
            title: title,
            subtitle: story.subtitle,
            load: (page, sortOrder) =>
                viewModel.loadDays(days, page, sortOrder),
          )
        : FixedCollection(
            id: story.id,
            title: title,
            subtitle: story.subtitle,
            assets: story.assets,
          ),
  );
}

String _collectionTitle(HomeStory story) => switch (story.kind) {
  HomeStoryKind.onThisDay => 'On this day, ${story.title}',
  _ => story.title,
};

/// Plays [assets] as a slideshow; a set of only videos opens in the viewer.
Future<void> playAssets(
  BuildContext context, {
  required AuthenticatedSession session,
  required List<AssetSummary> assets,
}) async {
  if (assets.every((asset) => asset.isVideo)) {
    await openAssetViewer(context, session: session, assets: assets, index: 0);
    return;
  }
  await playSlideshowNow(
    context,
    assets: assets,
    session: session,
    inOrder: true,
  );
}
