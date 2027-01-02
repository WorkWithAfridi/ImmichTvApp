import 'package:flutter/material.dart';

import '../../../../core/design_system/components/zora_focus_frame.dart';
import '../../../../core/design_system/foundations/zora_colors.dart';
import '../../../../core/design_system/foundations/zora_layout.dart';
import '../../../../core/design_system/foundations/zora_typography.dart';
import '../../../../core/tv/tv_focusable.dart';
import '../../../../core/tv/tv_traversal_policy.dart';

/// Artwork with a title and supporting line below: an album, person, place
/// or memory year. Only the artwork carries the focus ring and scale.
class CollectionCard extends StatelessWidget {
  const CollectionCard({
    super.key,
    required this.artwork,
    required this.title,
    required this.onPressed,
    this.subtitle,
    this.circular = false,
    this.autofocus = false,
    this.onLongPress,
  });

  final Widget artwork;
  final String title;
  final String? subtitle;
  final VoidCallback onPressed;

  /// Secondary actions: long select or Menu.
  final VoidCallback? onLongPress;
  final bool circular;
  final bool autofocus;

  /// Height of the two text lines under the artwork.
  static const textHeight = Space.s8 + 22 + Space.s4 + 20;

  @override
  Widget build(BuildContext context) {
    return TvFocusable(
      autofocus: autofocus,
      onPressed: onPressed,
      onLongPress: onLongPress,
      semanticLabel: subtitle == null ? title : '$title, $subtitle',
      builder: (context, state) {
        final radius = circular ? Radii.pill : Radii.compact;
        return Column(
          crossAxisAlignment: circular
              ? CrossAxisAlignment.center
              : CrossAxisAlignment.start,
          children: [
            Expanded(
              child: ZoraFocusFrame(
                focused: state.isActive,
                radius: radius,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(radius),
                  child: ColoredBox(
                    color: ZoraColors.surfaceSubtle,
                    child: artwork,
                  ),
                ),
              ),
            ),
            const SizedBox(height: Space.s8),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: circular ? TextAlign.center : TextAlign.start,
              style: ZoraType.title.copyWith(
                color: state.isActive ? ZoraColors.text : ZoraColors.text,
              ),
            ),
            const SizedBox(height: Space.s4),
            SizedBox(
              height: 20,
              child: subtitle == null
                  ? null
                  : Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: circular ? TextAlign.center : TextAlign.start,
                      style: ZoraType.secondary.copyWith(
                        fontFeatures: ZoraType.figures,
                      ),
                    ),
            ),
          ],
        );
      },
    );
  }
}

/// A lazily built grid of [CollectionCard]s in one focus region.
class CollectionGrid extends StatelessWidget {
  const CollectionGrid({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    required this.storageKey,
    this.columns = 4,
    this.artworkAspectRatio = 4 / 3,
  });

  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final String storageKey;
  final int columns;

  /// Width over height of the artwork.
  final double artworkAspectRatio;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const inset = Space.s16;
        const gap = Space.s24;
        final width = constraints.maxWidth - inset * 2;
        final tile = (width - gap * (columns - 1)) / columns;
        if (tile <= 0) return const SizedBox.shrink();
        return TvRegion(
          debugLabel: 'collection-grid',
          primary: true,
          child: GridView.builder(
            key: PageStorageKey<String>(storageKey),
            padding: const EdgeInsets.fromLTRB(
              inset,
              inset,
              inset,
              TvMetrics.scrollEnd,
            ),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              crossAxisSpacing: gap,
              mainAxisSpacing: Space.s16,
              mainAxisExtent:
                  tile / artworkAspectRatio + CollectionCard.textHeight,
            ),
            itemCount: itemCount,
            itemBuilder: itemBuilder,
          ),
        );
      },
    );
  }
}

/// Artwork for a collection without a picture: a centred glyph.
class CollectionGlyph extends StatelessWidget {
  const CollectionGlyph({super.key, required this.icon, this.label});

  final IconData icon;
  final String? label;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: label == null
          ? Icon(icon, size: 40, color: ZoraColors.textSecondary)
          : Text(label!, style: ZoraType.h1),
    );
  }
}
