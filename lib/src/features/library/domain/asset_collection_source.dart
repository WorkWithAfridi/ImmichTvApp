import '../../../core/domain/entities/album_summary.dart';
import '../../../core/domain/entities/asset_sort_order.dart';
import '../../../core/domain/entities/asset_summary.dart';
import '../../../core/domain/entities/authenticated_session.dart';
import '../../../core/domain/entities/media_page.dart';
import '../../../core/domain/entities/person_summary.dart';
import '../../../core/domain/entities/place_summary.dart';
import '../../../core/domain/repositories/media_repository.dart';
import 'asset_grouping.dart';

/// Where an asset collection screen gets its photos from: an album, a person,
/// a place, or a fixed list such as one year of memories.
sealed class AssetCollectionSource {
  const AssetCollectionSource();

  /// Stable id used for scroll storage and equality.
  String get key;
  String get title;
  String? get subtitle;

  /// Whether the server can return this collection newest or oldest first.
  bool get supportsSort => true;

  /// Whether the collection can change on the server and is worth polling.
  bool get refreshes => true;

  Future<MediaPage<AssetSummary>> fetch(
    MediaRepository repository,
    AuthenticatedSession session, {
    String? page,
    required AssetSortOrder sortOrder,
  });
}

class AlbumCollection extends AssetCollectionSource {
  const AlbumCollection(this.album);

  final AlbumSummary album;

  @override
  String get key => 'album-${album.id}';
  @override
  String get title => album.name;
  @override
  String? get subtitle => photoCount(album.assetCount);

  @override
  Future<MediaPage<AssetSummary>> fetch(
    MediaRepository repository,
    AuthenticatedSession session, {
    String? page,
    required AssetSortOrder sortOrder,
  }) => repository.fetchAlbumAssetsPage(
    session,
    albumId: album.id,
    sortOrder: sortOrder,
    page: page,
  );
}

class PersonCollection extends AssetCollectionSource {
  const PersonCollection(this.person);

  final PersonSummary person;

  @override
  String get key => 'person-${person.id}';
  @override
  String get title =>
      person.name.trim().isEmpty ? 'Unnamed person' : person.name;
  @override
  String? get subtitle => switch (person.assetCount) {
    final count? => photoCount(count),
    null => null,
  };

  @override
  Future<MediaPage<AssetSummary>> fetch(
    MediaRepository repository,
    AuthenticatedSession session, {
    String? page,
    required AssetSortOrder sortOrder,
  }) => repository.fetchPersonAssetsPage(
    session,
    personId: person.id,
    sortOrder: sortOrder,
    page: page,
  );
}

class PlaceCollection extends AssetCollectionSource {
  const PlaceCollection(this.place);

  final PlaceSummary place;

  @override
  String get key => 'place-${place.id}';
  @override
  String get title => place.city;
  @override
  String? get subtitle => place.subtitle.isEmpty ? null : place.subtitle;

  @override
  Future<MediaPage<AssetSummary>> fetch(
    MediaRepository repository,
    AuthenticatedSession session, {
    String? page,
    required AssetSortOrder sortOrder,
  }) => repository.fetchPlaceAssetsPage(
    session,
    place: place,
    sortOrder: sortOrder,
    page: page,
  );
}

/// A collection whose owner pages it, such as a month or a trip on Home.
class PagedCollection extends AssetCollectionSource {
  const PagedCollection({
    required this.id,
    required this.title,
    required this.load,
    this.subtitle,
  });

  final String id;
  @override
  final String title;
  @override
  final String? subtitle;
  final Future<MediaPage<AssetSummary>> Function(
    String? page,
    AssetSortOrder sortOrder,
  )
  load;

  @override
  String get key => 'paged-$id';
  @override
  bool get refreshes => false;

  @override
  Future<MediaPage<AssetSummary>> fetch(
    MediaRepository repository,
    AuthenticatedSession session, {
    String? page,
    required AssetSortOrder sortOrder,
  }) => load(page, sortOrder);
}

/// A collection that is already in memory, such as a year of memories.
class FixedCollection extends AssetCollectionSource {
  const FixedCollection({
    required this.id,
    required this.title,
    required this.assets,
    this.subtitle,
  });

  final String id;
  @override
  final String title;
  @override
  final String? subtitle;
  final List<AssetSummary> assets;

  @override
  String get key => 'fixed-$id';
  @override
  bool get supportsSort => false;
  @override
  bool get refreshes => false;

  @override
  Future<MediaPage<AssetSummary>> fetch(
    MediaRepository repository,
    AuthenticatedSession session, {
    String? page,
    required AssetSortOrder sortOrder,
  }) async => MediaPage(items: assets);
}
