import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/design_system/components/authenticated_asset_image.dart';
import '../../../../core/design_system/components/zora_status_view.dart';
import '../../../../core/domain/entities/authenticated_session.dart';
import '../../../../core/domain/entities/album_summary.dart';
import '../../../../core/domain/entities/person_summary.dart';
import '../../domain/asset_collection_source.dart';
import '../../domain/asset_grouping.dart';
import '../collection/asset_collection_screen.dart';
import '../view_models/library_state.dart';
import '../view_models/library_view_model.dart';
import '../widgets/collection_card.dart';
import '../widgets/library_section.dart';

/// Shared frame for the card-grid sections: albums, people, places and
/// memories. Each card opens an [AssetCollectionScreen].
class _CardSection<T> extends StatelessWidget {
  const _CardSection({
    required this.title,
    required this.items,
    required this.select,
    required this.empty,
    required this.card,
    required this.storageKey,
    required this.noun,
    this.columns = 4,
    this.artworkAspectRatio = 4 / 3,
  });

  final String title;
  final List<T> Function(LibraryState state) select;
  final List<T> Function(List<T> raw)? items;
  final Widget empty;
  final Widget Function(BuildContext context, T item, int index) card;
  final String storageKey;

  /// Singular and plural for the count under the title.
  final (String, String) noun;
  final int columns;
  final double artworkAspectRatio;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LibraryViewModel, LibraryState>(
      buildWhen: (a, b) =>
          a.status != b.status ||
          select(a) != select(b) ||
          a.errorMessage != b.errorMessage,
      builder: (context, state) {
        final raw = select(state);
        final list = items == null ? raw : items!(raw);
        return LibrarySection(
          title: title,
          subtitle: list.isEmpty
              ? null
              : '${list.length} ${list.length == 1 ? noun.$1 : noun.$2}',
          body: librarySectionBody(
            loading: state.status == LibraryLoadStatus.loading,
            failed: state.status == LibraryLoadStatus.failure,
            isEmpty: list.isEmpty,
            errorMessage: state.errorMessage,
            onRetry: context.read<LibraryViewModel>().retry,
            empty: empty,
            content: () => CollectionGrid(
              storageKey: storageKey,
              columns: columns,
              artworkAspectRatio: artworkAspectRatio,
              itemCount: list.length,
              itemBuilder: (context, index) =>
                  card(context, list[index], index),
            ),
          ),
        );
      },
    );
  }
}

class AlbumsSection extends StatelessWidget {
  const AlbumsSection({super.key, required this.session});

  final AuthenticatedSession session;

  @override
  Widget build(BuildContext context) {
    return _CardSection(
      title: 'Albums',
      storageKey: 'albums',
      noun: ('album', 'albums'),
      select: (state) => state.albums,
      items: null,
      empty: const ZoraStatusView(
        kind: ZoraStatusKind.empty,
        title: 'No albums yet',
        message: 'Album collections will appear here.',
      ),
      card: (context, album, index) => CollectionCard(
        autofocus: index == 0,
        artwork: AlbumArtwork(session: session, album: album),
        title: album.name,
        subtitle: photoCount(album.assetCount),
        onPressed: () => AssetCollectionScreen.open(
          context,
          session: session,
          source: AlbumCollection(album),
        ),
      ),
    );
  }
}

class PeopleSection extends StatelessWidget {
  const PeopleSection({super.key, required this.session});

  final AuthenticatedSession session;

  @override
  Widget build(BuildContext context) {
    return _CardSection(
      title: 'People',
      storageKey: 'people',
      noun: ('person', 'people'),
      columns: 6,
      artworkAspectRatio: 1,
      select: (state) => state.people,
      items: null,
      empty: const ZoraStatusView(
        kind: ZoraStatusKind.empty,
        title: 'No people yet',
        message: 'Recognized faces will appear here.',
      ),
      card: (context, person, index) {
        final source = PersonCollection(person);
        return CollectionCard(
          autofocus: index == 0,
          circular: true,
          artwork: PersonArtwork(session: session, person: person),
          title: source.title,
          subtitle: source.subtitle,
          onPressed: () => AssetCollectionScreen.open(
            context,
            session: session,
            source: source,
          ),
        );
      },
    );
  }
}

/// The album's cover photo, or an album glyph when it has none.
class AlbumArtwork extends StatelessWidget {
  const AlbumArtwork({super.key, required this.session, required this.album});

  final AuthenticatedSession session;
  final AlbumSummary album;

  @override
  Widget build(BuildContext context) {
    if (album.coverUrls.isEmpty) {
      return const CollectionGlyph(icon: Icons.photo_album_outlined);
    }
    return AuthenticatedAssetImage(
      imageUrls: album.coverUrls,
      accessToken: session.accessToken,
      authMethod: session.authMethod,
      requiresAuth: album.coverRequiresAuth,
      placeholderIcon: Icons.photo_album_outlined,
    );
  }
}

/// A person's face, or their initial when the server has no thumbnail.
class PersonArtwork extends StatelessWidget {
  const PersonArtwork({super.key, required this.session, required this.person});

  final AuthenticatedSession session;
  final PersonSummary person;

  @override
  Widget build(BuildContext context) {
    final url = person.thumbnailUrls.firstOrNull;
    if (url == null || url.startsWith('mock://')) {
      final name = person.name.trim();
      return CollectionGlyph(
        icon: Icons.person_outline_rounded,
        label: name.isEmpty ? null : name.characters.first.toUpperCase(),
      );
    }
    return AuthenticatedAssetImage(
      imageUrls: person.thumbnailUrls,
      accessToken: session.accessToken,
      authMethod: session.authMethod,
      placeholderIcon: Icons.person_outline_rounded,
    );
  }
}

class PlacesSection extends StatelessWidget {
  const PlacesSection({super.key, required this.session});

  final AuthenticatedSession session;

  @override
  Widget build(BuildContext context) {
    return _CardSection(
      title: 'Places',
      storageKey: 'places',
      noun: ('place', 'places'),
      select: (state) => state.places,
      items: null,
      empty: const ZoraStatusView(
        kind: ZoraStatusKind.empty,
        title: 'No places yet',
        message:
            'Photos with location data will appear here. The Places feature '
            'must also be enabled on your Immich server.',
      ),
      card: (context, place, index) => CollectionCard(
        autofocus: index == 0,
        artwork: AuthenticatedAssetImage(
          imageUrls: place.preview.thumbnailUrls,
          accessToken: session.accessToken,
          authMethod: session.authMethod,
          requiresAuth: place.preview.requiresAuth,
          placeholderIcon: Icons.place_outlined,
        ),
        title: place.city,
        subtitle: place.subtitle.isEmpty ? null : place.subtitle,
        onPressed: () => AssetCollectionScreen.open(
          context,
          session: session,
          source: PlaceCollection(place),
        ),
      ),
    );
  }
}

class MemoriesSection extends StatelessWidget {
  const MemoriesSection({super.key, required this.session});

  final AuthenticatedSession session;

  @override
  Widget build(BuildContext context) {
    return _CardSection<Object>(
      title: 'Memories',
      storageKey: 'memories',
      noun: ('memory', 'memories'),
      select: (state) => state.memories,
      items: (raw) => groupMemoriesByYear(raw.cast()),
      empty: const ZoraStatusView(
        kind: ZoraStatusKind.empty,
        title: 'No memories yet',
        message:
            'Memories appear here as you collect photos on this day in past '
            'years. They also require the Memories feature to be enabled on '
            'your Immich server.',
      ),
      card: (context, item, index) {
        final year = item as MemoryYear;
        final cover = year.assets.firstOrNull;
        final subtitle =
            '${year.hasBirthday && year.title == '${year.year}' ? 'Birthday · ' : ''}'
            '${year.dateLabel} · ${photoCount(year.assets.length)}';
        return CollectionCard(
          autofocus: index == 0,
          artwork: cover == null
              ? const CollectionGlyph(icon: Icons.auto_awesome_outlined)
              : AuthenticatedAssetImage(
                  imageUrls: cover.thumbnailUrls,
                  accessToken: session.accessToken,
                  authMethod: session.authMethod,
                  requiresAuth: cover.requiresAuth,
                ),
          title: year.title,
          subtitle: subtitle,
          onPressed: () => AssetCollectionScreen.open(
            context,
            session: session,
            source: FixedCollection(
              id: 'memories-${year.title}',
              title: year.title == '${year.year}'
                  ? 'Memories from ${year.year}'
                  : year.title,
              subtitle: year.dateLabel,
              assets: year.assets,
            ),
          ),
        );
      },
    );
  }
}
