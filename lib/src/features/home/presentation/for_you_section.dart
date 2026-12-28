import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/design_system/components/authenticated_asset_image.dart';
import '../../../core/design_system/components/loading_skeleton.dart';
import '../../../core/design_system/components/zora_focus_frame.dart';
import '../../../core/design_system/components/zora_status_view.dart';
import '../../../core/design_system/foundations/zora_colors.dart';
import '../../../core/design_system/foundations/zora_layout.dart';
import '../../../core/design_system/foundations/zora_typography.dart';
import '../../../core/domain/entities/asset_summary.dart';
import '../../../core/domain/entities/authenticated_session.dart';
import '../../../core/tv/tv_focusable.dart';
import '../../../core/tv/tv_traversal_policy.dart';
import '../../library/domain/asset_collection_source.dart';
import '../../library/domain/asset_grouping.dart';
import '../../library/presentation/collection/asset_collection_screen.dart';
import '../../library/presentation/sections/collections_sections.dart';
import '../../library/presentation/view_models/library_state.dart';
import '../../library/presentation/view_models/library_view_model.dart';
import '../../library/presentation/widgets/asset_tile.dart';
import '../../library/presentation/widgets/collection_card.dart';
import '../../library/presentation/widgets/library_section.dart';
import '../../library/presentation/widgets/open_asset_viewer.dart';

/// The start screen: short shelves of what is worth looking at now, each
/// ending in a card that opens the full section.
///
/// Built from the library data Home already preloads, so it makes no
/// requests of its own. A shelf with nothing in it is left out.
class ForYouSection extends StatelessWidget {
  const ForYouSection({
    super.key,
    required this.session,
    required this.onSeeAll,
    this.now,
  });

  final AuthenticatedSession session;

  /// Opens the full section behind a shelf.
  final ValueChanged<LibraryTab> onSeeAll;

  /// The current time, for the greeting and "years ago". Tests pin it.
  final DateTime Function()? now;

  /// How many items a shelf shows before its "See all" card.
  static const shelfLimit = 20;

  static String greeting(DateTime time) {
    final hour = time.hour;
    if (hour >= 5 && hour < 12) return 'Good morning';
    if (hour >= 12 && hour < 18) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    final time = (now ?? DateTime.now)();
    return BlocBuilder<LibraryViewModel, LibraryState>(
      buildWhen: (a, b) =>
          a.status != b.status ||
          a.hasPreloadedSections != b.hasPreloadedSections ||
          a.timeline != b.timeline ||
          a.favorites != b.favorites ||
          a.albums != b.albums ||
          a.people != b.people ||
          a.memories != b.memories ||
          a.places != b.places ||
          a.errorMessage != b.errorMessage,
      builder: (context, state) {
        final shelves = _shelves(context, state, time);
        return LibrarySection(
          title: 'For you',
          subtitle: greeting(time),
          body: librarySectionBody(
            loading:
                state.status == LibraryLoadStatus.loading ||
                (state.status == LibraryLoadStatus.success &&
                    !state.hasPreloadedSections),
            failed: state.status == LibraryLoadStatus.failure,
            isEmpty: shelves.isEmpty,
            errorMessage: state.errorMessage,
            onRetry: context.read<LibraryViewModel>().retry,
            skeleton: const _ShelvesSkeleton(),
            empty: const ZoraStatusView(
              kind: ZoraStatusKind.empty,
              title: 'Nothing here yet',
              message:
                  'Photos you add to Immich, and the albums, people and '
                  'places they belong to, will appear here.',
            ),
            content: () => SingleChildScrollView(
              key: const PageStorageKey<String>('for-you'),
              // Shelves bleed past the column to the screen edge.
              clipBehavior: Clip.none,
              padding: const EdgeInsets.only(bottom: TvMetrics.scrollEnd),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < shelves.length; i++) ...[
                    shelves[i](i == 0),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// Each entry builds one shelf; the argument says whether it comes first
  /// (and so takes focus on the way in).
  List<Widget Function(bool first)> _shelves(
    BuildContext context,
    LibraryState state,
    DateTime time,
  ) {
    final years = groupMemoriesByYear(state.memories);
    final latest = state.timeline.take(shelfLimit).toList(growable: false);
    final favorites = state.favorites.take(shelfLimit).toList(growable: false);
    final albums = state.albums.take(shelfLimit).toList(growable: false);
    final people = state.people
        .where((person) => person.name.trim().isNotEmpty)
        .take(shelfLimit)
        .toList(growable: false);
    final places = state.places.take(shelfLimit).toList(growable: false);
    final yearFilter = state.timelineYearFilter;

    return [
      if (years.isNotEmpty)
        (first) => _Shelf(
          id: 'memories',
          title: 'On this day',
          kind: _ShelfKind.collection,
          first: first,
          itemCount: years.length,
          onSeeAll: () => onSeeAll(LibraryTab.memories),
          itemBuilder: (context, index, autofocus) {
            final year = years[index];
            final cover = year.assets.firstOrNull;
            final ago = time.year - year.year;
            return CollectionCard(
              key: ValueKey('home-memory-${year.year}'),
              autofocus: autofocus,
              artwork: cover == null
                  ? const CollectionGlyph(icon: Icons.auto_awesome_outlined)
                  : _AssetArtwork(session: session, asset: cover),
              title: ago <= 0
                  ? '${year.year}'
                  : '$ago ${ago == 1 ? 'year' : 'years'} ago',
              subtitle:
                  '${year.hasBirthday ? 'Birthday · ' : ''}'
                  '${year.year} · ${photoCount(year.assets.length)}',
              onPressed: () => AssetCollectionScreen.open(
                context,
                session: session,
                source: FixedCollection(
                  id: 'memories-${year.year}',
                  title: 'Memories from ${year.year}',
                  subtitle: year.dateLabel,
                  assets: year.assets,
                ),
              ),
            );
          },
        ),
      if (latest.isNotEmpty)
        (first) => _Shelf(
          id: 'latest',
          title: yearFilter == null ? 'Latest' : 'From $yearFilter',
          kind: _ShelfKind.photo,
          first: first,
          itemCount: latest.length,
          onSeeAll: () => onSeeAll(LibraryTab.timeline),
          itemBuilder: (context, index, autofocus) => AssetTile(
            key: ValueKey('home-latest-${latest[index].id}'),
            session: session,
            asset: latest[index],
            autofocus: autofocus,
            onPressed: () => openAssetViewer(
              context,
              session: session,
              assets: latest,
              index: index,
            ),
          ),
        ),
      if (favorites.isNotEmpty)
        (first) => _Shelf(
          id: 'favorites',
          title: 'Favorites',
          kind: _ShelfKind.photo,
          first: first,
          itemCount: favorites.length,
          onSeeAll: () => onSeeAll(LibraryTab.favorites),
          itemBuilder: (context, index, autofocus) => AssetTile(
            key: ValueKey('home-favorite-${favorites[index].id}'),
            session: session,
            asset: favorites[index],
            autofocus: autofocus,
            // The same photo can sit on the Latest shelf too.
            hero: false,
            onPressed: () => openAssetViewer(
              context,
              session: session,
              assets: favorites,
              index: index,
            ),
          ),
        ),
      if (albums.isNotEmpty)
        (first) => _Shelf(
          id: 'albums',
          title: 'Albums',
          kind: _ShelfKind.collection,
          first: first,
          itemCount: albums.length,
          onSeeAll: () => onSeeAll(LibraryTab.albums),
          itemBuilder: (context, index, autofocus) {
            final album = albums[index];
            return CollectionCard(
              key: ValueKey('home-album-${album.id}'),
              autofocus: autofocus,
              artwork: AlbumArtwork(session: session, album: album),
              title: album.name,
              subtitle: photoCount(album.assetCount),
              onPressed: () => AssetCollectionScreen.open(
                context,
                session: session,
                source: AlbumCollection(album),
              ),
            );
          },
        ),
      if (people.isNotEmpty)
        (first) => _Shelf(
          id: 'people',
          title: 'People',
          kind: _ShelfKind.person,
          first: first,
          itemCount: people.length,
          onSeeAll: () => onSeeAll(LibraryTab.people),
          itemBuilder: (context, index, autofocus) {
            final source = PersonCollection(people[index]);
            return CollectionCard(
              key: ValueKey('home-person-${people[index].id}'),
              autofocus: autofocus,
              circular: true,
              artwork: PersonArtwork(session: session, person: people[index]),
              title: source.title,
              onPressed: () => AssetCollectionScreen.open(
                context,
                session: session,
                source: source,
              ),
            );
          },
        ),
      if (places.isNotEmpty)
        (first) => _Shelf(
          id: 'places',
          title: 'Places',
          kind: _ShelfKind.collection,
          first: first,
          itemCount: places.length,
          onSeeAll: () => onSeeAll(LibraryTab.places),
          itemBuilder: (context, index, autofocus) {
            final place = places[index];
            return CollectionCard(
              key: ValueKey('home-place-${place.city}-$index'),
              autofocus: autofocus,
              artwork: _AssetArtwork(session: session, asset: place.preview),
              title: place.city,
              subtitle: place.subtitle.isEmpty ? null : place.subtitle,
              onPressed: () => AssetCollectionScreen.open(
                context,
                session: session,
                source: PlaceCollection(place),
              ),
            );
          },
        ),
    ];
  }
}

enum _ShelfKind {
  /// Square-ish photo tiles with no text.
  photo(width: 200, artworkHeight: 150, hasText: false),

  /// Album, memory and place cards: artwork with two lines below.
  collection(width: 232, artworkHeight: 174, hasText: true),

  /// Round faces with a name below.
  person(width: 136, artworkHeight: 136, hasText: true);

  const _ShelfKind({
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
class _Shelf extends StatelessWidget {
  const _Shelf({
    required this.id,
    required this.title,
    required this.kind,
    required this.first,
    required this.itemCount,
    required this.itemBuilder,
    required this.onSeeAll,
  });

  final String id;
  final String title;
  final _ShelfKind kind;
  final bool first;
  final int itemCount;
  final Widget Function(BuildContext context, int index, bool autofocus)
  itemBuilder;
  final VoidCallback onSeeAll;

  /// Room around each item for the focus ring and scale.
  ///
  /// The list clips to its own box, and a focused card grows by about 12 dp
  /// (its focus scale plus the ring and its offset), so this must stay
  /// larger than that on every side.
  static const _inset = Space.s16;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: ValueKey('home-shelf-$id'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: _inset),
          child: Text(title, style: ZoraType.h3),
        ),
        TvRegion(
          debugLabel: 'shelf-$id',
          primary: first,
          // The shelf runs past the content column to the screen's right
          // edge, so cards slide off-screen instead of stopping at a margin.
          child: SizedBox(
            height: kind.itemHeight + _inset * 2,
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
  static const _bleed = TvMetrics.safeHorizontal - Space.s8;

  Widget _list() => ListView.separated(
    key: PageStorageKey<String>('home-shelf-$id'),
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.fromLTRB(_inset, _inset, _inset + _bleed, _inset),
    itemCount: itemCount + 1,
    separatorBuilder: (_, _) =>
        const SizedBox(width: TvMetrics.gridGap + Space.s4),
    itemBuilder: (context, index) => SizedBox(
      width: kind.width,
      child: index == itemCount
          ? _SeeAllCard(id: id, kind: kind, onPressed: onSeeAll)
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
  final _ShelfKind kind;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    if (!kind.hasText) return _photoTile();
    return CollectionCard(
      key: ValueKey('home-see-all-$id'),
      circular: kind == _ShelfKind.person,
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
class _AssetArtwork extends StatelessWidget {
  const _AssetArtwork({required this.session, required this.asset});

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

/// Placeholder shelves while Home's data arrives.
class _ShelvesSkeleton extends StatelessWidget {
  const _ShelvesSkeleton();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading',
      child: ClipRect(
        child: OverflowBox(
          alignment: Alignment.topLeft,
          maxWidth: double.infinity,
          maxHeight: double.infinity,
          child: Padding(
            padding: const EdgeInsets.all(Space.s8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var row = 0; row < 3; row++) ...[
                  const LoadingSkeleton(width: 160, height: 24),
                  const SizedBox(height: Space.s16),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < 6; i++) ...[
                        const LoadingSkeleton(
                          width: 200,
                          height: 150,
                          borderRadius: Radii.compact,
                        ),
                        const SizedBox(width: TvMetrics.gridGap + Space.s4),
                      ],
                    ],
                  ),
                  const SizedBox(height: Space.s24),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
