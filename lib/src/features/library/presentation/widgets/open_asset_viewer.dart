import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/domain/entities/asset_summary.dart';
import '../../../../core/domain/entities/authenticated_session.dart';
import '../../../../core/domain/repositories/asset_detail_repository.dart';
import '../../../../core/domain/repositories/hls_session_repository.dart';
import '../../../slideshow/domain/slideshow_page_loader.dart';
import '../../../viewer/domain/hdr_playback_preference.dart';
import '../../../viewer/presentation/asset_viewer_screen.dart';

/// Opens the full-screen viewer on [assets] at [index], with the repositories
/// the library screens provide.
Future<void> openAssetViewer(
  BuildContext context, {
  required AuthenticatedSession session,
  required List<AssetSummary> assets,
  required int index,
  SlideshowPageLoader? slideshowPageLoader,
  bool hasMoreSlideshowPages = false,
}) {
  return AssetViewerScreen.show(
    context,
    assets: assets,
    initialIndex: index,
    accessToken: session.accessToken,
    authMethod: session.authMethod,
    hdrPlaybackPreference: context.read<HdrPlaybackPreference>(),
    hlsSessionRepository: context.read<HlsSessionRepository>(),
    assetDetailRepository: context.read<AssetDetailRepository>(),
    slideshowPageLoader: slideshowPageLoader,
    hasMoreSlideshowPages: hasMoreSlideshowPages,
    session: session,
  );
}
