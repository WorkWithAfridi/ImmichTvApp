import 'package:flutter/material.dart';

import '../../../../core/design_system/components/authenticated_asset_image.dart';
import '../../../../core/design_system/components/zora_focus_frame.dart';
import '../../../../core/design_system/foundations/zora_colors.dart';
import '../../../../core/design_system/foundations/zora_layout.dart';
import '../../../../core/design_system/foundations/zora_typography.dart';
import '../../../../core/domain/entities/asset_summary.dart';
import '../../../../core/domain/entities/authenticated_session.dart';
import '../../../../core/tv/tv_focusable.dart';
import '../../../../core/tv/tv_traversal_policy.dart';
import '../../../library/presentation/widgets/collection_card.dart';

enum HomeShelfKind {
  /// Square-ish photo tiles with no text.
  photo(width: 200, artworkHeight: 150, hasText: false),

  /// Album, memory and place cards: artwork with two lines below.
  collection(width: 232, artworkHeight: 174, hasText: true),

  /// Round faces with a name below.
  person(width: 136, artworkHeight: 136, hasText: true);

  const HomeShelfKind({
    required this.width,
    required this.artworkHeight,
    required this.hasText,
  });

  final double width;
  final double artworkHeight;
  final bool hasText;

  double get itemHeight =>
      artworkHeight + (hasText ? CollectionCard.textHeight : 0);
}

/// One titled, horizontally scrolling row in its own focus region. Left and
/// right move along it; up and down move to the shelf above or below.
class HomeShelfRow extends StatelessWidget {
  const HomeShelfRow({
    super.key,
    required this.id,
    required this.title,
    required this.kind,
    required this.first,
    required this.itemCount,
    required this.itemBuilder,
    this.onSeeAll,
  });

  final String id;
  final String title;
  final HomeShelfKind kind;
  final bool first;
  final int itemCount;
  final Widget Function(BuildContext context, int index, bool autofocus)
  itemBuilder;

  /// Opens the full section; without it the row just ends.
  final VoidCallback? onSeeAll;

  /// Room around each item for the focus ring and scale.
  ///
  /// The list clips to its own box, and a focused card grows by about 12 dp
  /// (its focus scale plus the ring and its offset), so this must stay
  /// larger than that on every side.
  static const inset = Space.s16;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: ValueKey('home-shelf-$id'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: inset),
          child: Text(title, style: ZoraType.h3),
        ),
        TvRegion(
          debugLabel: 'shelf-$id',
          primary: first,
          // The shelf runs past the content column to the screen's right
          // edge, so cards slide off-screen instead of stopping at a margin.
          child: SizedBox(
            height: kind.itemHeight + inset * 2,
            child: LayoutBuilder(
              builder: (context, constraints) => OverflowBox(
                alignment: Alignment.centerLeft,
                minWidth: constraints.maxWidth + _bleed,
                maxWidth: constraints.maxWidth + _bleed,
                child: _list(),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// How far the home content stops short of the screen's right edge.
  static const _bleed = TvMetrics.contentRight;

  Widget _list() => ListView.separated(
    key: PageStorageKey<String>('home-shelf-$id'),
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.fromLTRB(inset, inset, inset + _bleed, inset),
    itemCount: itemCount + (onSeeAll == null ? 0 : 1),
    separatorBuilder: (_, _) =>
        const SizedBox(width: TvMetrics.gridGap + Space.s4),
    itemBuilder: (context, index) => SizedBox(
      width: kind.width,
      child: index == itemCount
          ? _SeeAllCard(id: id, kind: kind, onPressed: onSeeAll!)
          : itemBuilder(context, index, first && index == 0),
    ),
  );
}

class _SeeAllCard extends StatelessWidget {
  const _SeeAllCard({
    required this.id,
    required this.kind,
    required this.onPressed,
  });

  final String id;
  final HomeShelfKind kind;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    if (!kind.hasText) return _photoTile();
    return CollectionCard(
      key: ValueKey('home-see-all-$id'),
      circular: kind == HomeShelfKind.person,
      artwork: const CollectionGlyph(icon: Icons.arrow_forward_rounded),
      title: 'See all',
      onPressed: onPressed,
    );
  }

  /// Photo shelves have no text row: a tile the photos' size, labelled
  /// inside.
  Widget _photoTile() {
    return TvFocusable(
      key: ValueKey('home-see-all-$id'),
      onPressed: onPressed,
      semanticLabel: 'See all',
      builder: (context, state) => ZoraFocusFrame(
        focused: state.isActive,
        radius: Radii.compact,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(Radii.compact),
          child: ColoredBox(
            color: ZoraColors.surfaceSubtle,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.arrow_forward_rounded,
                  size: 40,
                  color: ZoraColors.textSecondary,
                ),
                const SizedBox(height: Space.s8),
                Text('See all', style: ZoraType.title),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A thumbnail as card artwork.
class StoryArtwork extends StatelessWidget {
  const StoryArtwork({super.key, required this.session, required this.asset});

  final AuthenticatedSession session;
  final AssetSummary asset;

  @override
  Widget build(BuildContext context) {
    return AuthenticatedAssetImage(
      imageUrls: asset.thumbnailUrls,
      accessToken: session.accessToken,
      authMethod: session.authMethod,
      requiresAuth: asset.requiresAuth,
    );
  }
}
