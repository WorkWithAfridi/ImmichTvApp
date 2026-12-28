import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/design_system/components/authenticated_asset_image.dart';
import '../../../../core/design_system/components/rebuild_tracker.dart';
import '../../../../core/design_system/components/zora_focus_frame.dart';
import '../../../../core/design_system/foundations/zora_colors.dart';
import '../../../../core/design_system/foundations/zora_layout.dart';
import '../../../../core/domain/entities/asset_summary.dart';
import '../../../../core/domain/entities/authenticated_session.dart';
import '../../../../core/domain/repositories/asset_image_repository.dart';
import '../../../../core/tv/tv_focusable.dart';

/// One photo or video in a grid. Focus scales it and draws the ZORA ring; the
/// thumbnail keeps its own colours inside its frame.
class AssetTile extends StatelessWidget {
  const AssetTile({
    super.key,
    required this.session,
    required this.asset,
    required this.onPressed,
    this.autofocus = false,
    this.focusNode,
    this.prefetchUrls,
    this.hero = true,
  });

  final AuthenticatedSession session;
  final AssetSummary asset;
  final VoidCallback onPressed;
  final bool autofocus;
  final FocusNode? focusNode;

  /// Whether the thumbnail flies into the viewer. Turn off where the same
  /// asset can appear twice on one screen, which would clash hero tags.
  final bool hero;

  /// Thumbnails near this tile, warmed when it takes focus. Computed lazily
  /// so building a row does not walk the asset list.
  final List<List<String>> Function()? prefetchUrls;

  void _prefetch(BuildContext context) {
    final urls = prefetchUrls?.call();
    if (urls == null || urls.isEmpty) return;
    context.read<AssetImageRepository>().prefetchImages(
      urls: urls,
      accessToken: session.accessToken,
      authMethod: session.authMethod,
    );
  }

  @override
  Widget build(BuildContext context) {
    return RebuildTracker(
      surface: 'library.assetTile',
      child: TvFocusable(
        autofocus: autofocus,
        focusNode: focusNode,
        onPressed: onPressed,
        semanticLabel: asset.isVideo ? 'Video' : 'Photo',
        onFocusChange: (focused) {
          if (focused) _prefetch(context);
        },
        builder: (context, state) => ZoraFocusFrame(
          focused: state.isActive,
          radius: Radii.compact,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(Radii.compact),
            child: RepaintBoundary(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const ColoredBox(color: ZoraColors.surfaceSubtle),
                  AuthenticatedAssetImage(
                    imageUrls: asset.thumbnailUrls,
                    accessToken: session.accessToken,
                    authMethod: session.authMethod,
                    requiresAuth: asset.requiresAuth,
                    heroTag: hero ? 'asset-${asset.id}' : null,
                    placeholderIcon: asset.isVideo
                        ? Icons.smart_display_outlined
                        : Icons.photo_outlined,
                  ),
                  if (asset.isVideo) const _VideoGlyph(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _VideoGlyph extends StatelessWidget {
  const _VideoGlyph();

  @override
  Widget build(BuildContext context) {
    return const Positioned(
      left: Space.s8,
      bottom: Space.s8,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: ZoraColors.mediaScrim,
          shape: BoxShape.circle,
        ),
        child: Padding(
          padding: EdgeInsets.all(Space.s4),
          child: Icon(
            Icons.play_arrow_rounded,
            size: TvMetrics.iconSizeSmall,
            color: ZoraColors.onMedia,
            semanticLabel: 'Video',
          ),
        ),
      ),
    );
  }
}
