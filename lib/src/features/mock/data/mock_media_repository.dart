import '../../../core/domain/repositories/search_repository.dart';
import '../../../core/domain/entities/album_summary.dart';
import '../../../core/domain/entities/asset_sort_order.dart';
import '../../../core/domain/entities/authenticated_session.dart';
import '../../../core/domain/entities/asset_summary.dart';
import '../../../core/domain/entities/day_range.dart';
import '../../../core/domain/entities/media_page.dart';
import '../../../core/domain/entities/memory_summary.dart';
import '../../../core/domain/entities/person_summary.dart';
import '../../../core/domain/entities/place_summary.dart';
import '../../../core/domain/repositories/home_feed_repository.dart';
import '../../../core/domain/repositories/media_repository.dart';

class MockMediaRepository
    implements MediaRepository, SearchRepository, HomeFeedRepository {
  MockMediaRepository({DateTime Function()? now})
    : _now = now ?? DateTime.now,
      _timeline = _buildTimeline(),
      _favorites = _buildFavorites(),
      _albums = _buildAlbums(),
      _people = _buildPeople(),
      _places = _buildPlaces();

  final List<AssetSummary> _timeline;
  final List<AssetSummary> _favorites;
  final List<AlbumSummary> _albums;
  final List<PersonSummary> _people;
  final DateTime Function() _now;
  final List<PlaceSummary> _places;

  static const _pageSizeDefault = 60;

  @override
  Future<List<AlbumSummary>> fetchAlbums(AuthenticatedSession session) async {
    await Future<void>.delayed(const Duration(milliseconds: 320));
    return _albums;
  }

  @override
  Future<List<PersonSummary>> fetchPeople(AuthenticatedSession session) async {
    await Future<void>.delayed(const Duration(milliseconds: 320));
    return _people;
  }

  @override
  Future<List<MemorySummary>> fetchMemories(
    AuthenticatedSession session,
  ) async {
    await Future<void>.delayed(const Duration(milliseconds: 280));
    return _buildMemories(_homeLibrary(_now()), dayOf(_now()));
  }

  @override
  Future<List<PlaceSummary>> fetchPlaces(AuthenticatedSession session) async {
    await Future<void>.delayed(const Duration(milliseconds: 280));
    return _places;
  }

  @override
  Future<MediaPage<AssetSummary>> fetchPlaceAssetsPage(
    AuthenticatedSession session, {
    required PlaceSummary place,
    AssetSortOrder sortOrder = AssetSortOrder.newestFirst,
    String? page,
    int pageSize = _pageSizeDefault,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 280));
    final assets = _placeAssets(place.city, place.country);
    return _pageAssets(
      _sortedAssets(assets, sortOrder),
      page: page,
      pageSize: pageSize,
    );
  }

  @override
  Future<MediaPage<AssetSummary>> fetchAlbumAssetsPage(
    AuthenticatedSession session, {
    required String albumId,
    AssetSortOrder sortOrder = AssetSortOrder.newestFirst,
    String? page,
    int pageSize = _pageSizeDefault,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 280));
    return _pageAssets(
      _sortedAssets(_buildAlbumAssets(albumId), sortOrder),
      page: page,
      pageSize: pageSize,
    );
  }

  @override
  Future<MediaPage<AssetSummary>> fetchFavoritesPage(
    AuthenticatedSession session, {
    AssetSortOrder sortOrder = AssetSortOrder.newestFirst,
    String? page,
    int pageSize = _pageSizeDefault,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 260));
    return _pageAssets(
      _sortedAssets(_favorites, sortOrder),
      page: page,
      pageSize: pageSize,
    );
  }

  @override
  Future<MediaPage<AssetSummary>> fetchPersonAssetsPage(
    AuthenticatedSession session, {
    required String personId,
    AssetSortOrder sortOrder = AssetSortOrder.newestFirst,
    String? page,
    int pageSize = _pageSizeDefault,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 280));
    return _pageAssets(
      _sortedAssets(_buildPersonAssets(personId), sortOrder),
      page: page,
      pageSize: pageSize,
    );
  }

  @override
  Future<List<MonthBucket>> fetchMonths(AuthenticatedSession session) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final counts = <(int, int), int>{};
    for (final asset in _homeLibrary(_now())) {
      final key = (asset.createdAt.year, asset.createdAt.month);
      counts[key] = (counts[key] ?? 0) + 1;
    }
    return [
      for (final entry in counts.entries)
        MonthBucket(
          year: entry.key.$1,
          month: entry.key.$2,
          count: entry.value,
        ),
    ];
  }

  @override
  Future<MediaPage<AssetSummary>> fetchPhotos(
    AuthenticatedSession session, {
    DayRange? days,
    PlaceSummary? place,
    bool favoritesOnly = false,
    AssetSortOrder sortOrder = AssetSortOrder.newestFirst,
    String? page,
    int pageSize = _pageSizeDefault,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final assets = _homeLibrary(_now())
        .where(
          (asset) =>
              (days == null || days.contains(asset.createdAt)) &&
              (place == null || asset.city == place.city) &&
              (!favoritesOnly || asset.isFavorite),
        )
        .toList(growable: false);
    return _pageAssets(
      _sortedAssets(assets, sortOrder),
      page: page,
      pageSize: pageSize,
    );
  }

  /// Demo search: matches place names, "video" and a few subjects, otherwise
  /// returns a stable sample, as smart search always ranks something.
  @override
  Future<MediaPage<AssetSummary>> searchAssets(
    AuthenticatedSession session, {
    required String query,
    AssetSearchMode mode = AssetSearchMode.smart,
    String? page,
    int pageSize = _pageSizeDefault,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final needle = query.trim().toLowerCase();
    if (needle.isEmpty) return const MediaPage(items: []);
    bool matches(AssetSummary asset) => [
      asset.city,
      asset.state,
      asset.country,
      asset.type,
    ].any((value) => value?.toLowerCase().contains(needle) ?? false);
    var results = _timeline.where(matches).toList(growable: false);
    final subject = _subjects.keys.where(needle.contains).firstOrNull;
    if (results.isEmpty && subject != null && mode == AssetSearchMode.smart) {
      results = _photoAssets('search-$subject', _subjects[subject]!);
    }
    if (results.isEmpty && mode == AssetSearchMode.smart) {
      final seed = needle.codeUnits.fold<int>(
        7,
        (a, b) => (a * 31 + b) & 0xffff,
      );
      results = [
        for (var i = 0; i < _timeline.length; i++)
          if ((i + seed) % 5 == 0) _timeline[i],
      ];
    }
    return _pageAssets(results, page: page, pageSize: pageSize);
  }

  @override
  Future<MediaPage<AssetSummary>> fetchTimelinePage(
    AuthenticatedSession session, {
    String? page,
    int pageSize = _pageSizeDefault,
    int? year,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 340));
    final filteredTimeline = year == null
        ? _timeline
        : _timeline
              .where((asset) => asset.createdAt.year == year)
              .toList(growable: false);
    return _pageAssets(filteredTimeline, page: page, pageSize: pageSize);
  }

  MediaPage<AssetSummary> _pageAssets(
    List<AssetSummary> items, {
    required String? page,
    required int pageSize,
  }) {
    final pageIndex = int.tryParse(page ?? '1') ?? 1;
    final start = (pageIndex - 1) * pageSize;
    if (start >= items.length) {
      return const MediaPage(items: []);
    }

    final end = (start + pageSize).clamp(0, items.length);
    final nextPage = end < items.length ? '${pageIndex + 1}' : null;

    return MediaPage(items: items.sublist(start, end), nextPage: nextPage);
  }
}

List<AssetSummary> _sortedAssets(
  List<AssetSummary> assets,
  AssetSortOrder sortOrder,
) {
  final sorted = assets.toList(growable: false);
  return sorted..sort((a, b) {
    final compare = a.createdAt.compareTo(b.createdAt);
    return sortOrder == AssetSortOrder.oldestFirst ? compare : -compare;
  });
}

List<AssetSummary> _buildTimeline() {
  final items = <AssetSummary>[];
  final start = DateTime(2025, 4, 28, 18);
  final videoUrls = [
    'https://samplelib.com/lib/preview/mp4/sample-5s.mp4',
    'https://samplelib.com/lib/preview/mp4/sample-10s.mp4',
    'https://samplelib.com/lib/preview/mp4/sample-15s.mp4',
  ];

  for (var index = 0; index < 180; index++) {
    final createdAt = start.subtract(Duration(hours: index * 7));
    final id = 'mock-asset-${index + 1}';
    final photo = _demoPhotos[index % _demoPhotos.length];
    final isVideo = index % 11 == 0;
    final thumbnailUrl = _photoUrl(photo, width: 800, height: 800);
    final displayUrl = isVideo
        ? videoUrls[index % videoUrls.length]
        : _photoUrl(photo, width: 1920, height: 1280);
    items.add(
      AssetSummary(
        id: id,
        thumbnailUrls: [thumbnailUrl],
        displayUrls: [displayUrl],
        type: isVideo ? 'VIDEO' : 'IMAGE',
        createdAt: createdAt,
        requiresAuth: false,
        aspectRatio: isVideo ? 1 : 1.5,
      ),
    );
  }

  return items;
}

String _photoUrl(int photo, {required int width, required int height}) =>
    'https://picsum.photos/id/$photo/$width/$height';

/// Lorem Picsum photo ids for the demo timeline: people, trips and everyday
/// moments, ordered so neighbours differ in subject and color.
const _demoPhotos = [
  501, 1011, 815, 655, 64, 1039, 696, 129, 791, 237, 867, 1080, //
  548, 643, 419, 777, 871, 195, 660, 1015, 645, 431, 65, 828, //
  374, 553, 469, 163, 447, 715, 1012, 639, 901, 646, 849, 797, //
  177, 392, 824, 883, 788, 164, 996,
];

/// The photos behind each story on the demo Home. The first leads its story.
const _today = [777, 237, 1012, 696, 1080, 646];
const _yesterday = [431, 163, 1068];
const _campfire = [548, 1036, 177, 434, 660, 1043, 666, 883, 901];
const _surf = [643, 845, 374, 645, 501, 788, 849, 640, 715, 846, 608, 871];
const _autumn = [553, 167, 776, 924, 569];
const _portugal = [
  419, 308, 874, 428, 369, 322, 440, 501, 417, 871, 211, 163, 320, 640, //
  398, 849, 308, 715, 427, 322, 78,
];
const _lake = [1011, 469, 447, 477, 128, 883, 434, 124, 1015, 916, 575];
const _golden = [65, 64, 646, 778, 399, 815, 777, 129];
const _roadTrip = [
  655, 667, 791, 392, 314, 503, 829, 551, 564, 1016, 549, 525, 645, 639, //
  900, 715, 688, 757, 519, 884,
];
const _pier = [867, 499, 521, 270, 788, 896, 950, 264, 641];
const _everyday = [
  815, 660, 195, 797, 696, 639, 1080, 824, 237, 828, 82, 857, 163, 103, //
  1069, 870, 655,
];
const _mountains = [
  177, 1039, 1015, 906, 901, 328, 678, 507, 1036, 509, 287, 980, 872, //
];

const _family = [129, 646, 237, 1012, 815, 820, 103, 643, 778, 696, 1080, 90];
const _kitchen = [1080, 431, 835, 292, 429, 102, 635, 755, 163, 365, 488, 889];
const _cityNights = [195, 857, 249, 797, 799, 579, 352, 391, 828, 223, 57];
const _portraits = [64, 777, 65, 996, 1027, 660, 399, 646, 1011, 836, 548];
const _kyoto = [82, 666, 844, 106, 797, 923, 518, 976, 1043];

/// What the demo's smart search recognizes.
const _subjects = {
  'beach': [643, 788, 374, 640, 501, 845, 645, 867, 849, 641, 702, 362, 610],
  'sunset': [788, 867, 715, 896, 900, 65, 845, 857, 499, 815, 392, 402, 695],
  'snow': [684, 908, 1036, 906, 327, 866, 872, 648, 676],
  'birthday': [660, 828, 1080, 696, 815, 639, 835, 429],
  'dog': [237, 1012],
  'mountain': [1015, 906, 177, 678, 901, 1039, 866, 684, 287, 872, 830, 519],
};

/// One photo a day, newest first.
List<AssetSummary> _photoAssets(
  String idPrefix,
  List<int> photos, {
  String? city,
  String? country,
}) => [
  for (final (index, photo) in photos.indexed)
    AssetSummary(
      id: '$idPrefix-${index + 1}',
      thumbnailUrls: [_photoUrl(photo, width: 800, height: 800)],
      displayUrls: [_photoUrl(photo, width: 1920, height: 1280)],
      type: 'IMAGE',
      createdAt: DateTime(2025, 4, 28, 18).subtract(Duration(days: index)),
      requiresAuth: false,
      city: city,
      country: country,
      aspectRatio: 1.5,
    ),
];

List<AssetSummary> _placeAssets(String city, String country) => _photoAssets(
  'place-${city.toLowerCase().replaceAll(' ', '-')}',
  switch (city) {
    'Lisbon' => _portugal,
    'Kyoto' => _kyoto,
    'Vancouver' => _lake,
    _ => _surf,
  },
  city: city,
  country: country,
);

/// The demo library behind Home, dated around [now] so it always has
/// memories for today, this month in earlier years, older months and a trip.
/// Newest first.
List<AssetSummary> _homeLibrary(DateTime now) {
  final today = dayOf(now);
  final items = <AssetSummary>[];
  void add(
    DateTime day,
    int count,
    List<int> photos, {
    int skip = 0,
    String city = 'Vancouver',
    String country = 'Canada',
  }) {
    for (var i = 0; i < count; i++) {
      final photo = photos[(skip + i) % photos.length];
      items.add(
        AssetSummary(
          id: 'demo-${items.length + 1}',
          thumbnailUrls: [_photoUrl(photo, width: 800, height: 800)],
          displayUrls: [_photoUrl(photo, width: 1920, height: 1280)],
          type: 'IMAGE',
          createdAt: day.add(Duration(hours: 9, minutes: i * 11)),
          requiresAuth: false,
          city: city,
          country: country,
          // The favorite is the picture Home shows for the day.
          isFavorite: i == 0,
          aspectRatio: 1.5,
        ),
      );
    }
  }

  for (final (ago, count, photos) in const [
    (0, 6, _today),
    (1, 3, _yesterday),
    (4, 9, _campfire),
    (8, 12, _surf),
    (13, 5, _autumn),
  ]) {
    add(today.subtract(Duration(days: ago)), count, photos);
  }
  for (var day = 0; day < 5; day++) {
    add(
      today.subtract(Duration(days: 40 + day)),
      7,
      _portugal,
      skip: day * 7,
      city: day < 3 ? 'Lisbon' : 'Porto',
      country: 'Portugal',
    );
  }
  for (final (ago, count, photos, rest) in const [
    (1, 11, _lake, _mountains),
    (3, 8, _golden, _surf),
    (6, 24, _roadTrip, _campfire),
    (10, 9, _pier, _everyday),
  ]) {
    add(DateTime.utc(today.year - ago, today.month, today.day), count, photos);
    // Mid-month, so this month has more than one day whatever today is.
    add(DateTime.utc(today.year - ago, today.month, 15), 14, rest);
  }
  for (final (monthsAgo, photos) in const [
    (17, _surf),
    (22, _everyday),
    (27, _autumn),
    (33, _mountains),
  ]) {
    add(DateTime.utc(today.year, today.month - monthsAgo, 12), 18, photos);
  }
  return _sortedAssets(items, AssetSortOrder.newestFirst);
}

List<MemorySummary> _buildMemories(List<AssetSummary> library, DateTime today) {
  final birthday = today.add(const Duration(days: 1));
  return List<MemorySummary>.unmodifiable([
    for (final ago in const [1, 3, 6, 10])
      MemorySummary(
        id: 'mock-memory-$ago',
        title: '${today.year - ago}',
        subtitle: ago == 1 ? 'One year ago' : '$ago years ago',
        memoryAt: DateTime.utc(today.year - ago, today.month, today.day),
        assets: [
          for (final asset in library)
            if (dayOf(asset.createdAt) ==
                DateTime.utc(today.year - ago, today.month, today.day))
              asset,
        ],
        type: 'on_this_day',
        showAt: today,
        hideAt: today,
        year: today.year - ago,
      ),
    MemorySummary(
      id: 'mock-memory-birthday',
      title: "Avery's birthday",
      subtitle: 'This year',
      memoryAt: birthday,
      assets: library.where((asset) => asset.isFavorite).take(8).toList(),
      type: 'birthday',
      showAt: today.subtract(const Duration(days: 2)),
      hideAt: birthday,
      personId: 'person-1',
      personName: 'Avery',
      year: today.year - 7,
    ),
  ]);
}

List<PlaceSummary> _buildPlaces() {
  const locations = <Map<String, String>>[
    {'city': 'Lisbon', 'country': 'Portugal'},
    {'city': 'Kyoto', 'country': 'Japan'},
    {'city': 'Vancouver', 'country': 'Canada'},
    {'city': 'Cape Town', 'country': 'South Africa'},
  ];

  final places = <PlaceSummary>[];
  for (var index = 0; index < locations.length; index++) {
    final location = locations[index];
    places.add(
      PlaceSummary(
        id: '${location['city']}|${location['country']}',
        city: location['city']!,
        state: '',
        country: location['country']!,
        preview: _placeAssets(location['city']!, location['country']!).first,
      ),
    );
  }
  return List<PlaceSummary>.unmodifiable(places);
}

List<AssetSummary> _buildFavorites() {
  final timeline = _buildTimeline();
  return timeline
      .where((asset) => int.parse(asset.id.split('-').last) % 7 == 0)
      .take(24)
      .toList(growable: false);
}

List<AlbumSummary> _buildAlbums() {
  const albums = [
    ('album-1', 'Summer by the Coast', 184),
    ('album-2', 'Family Weekend', 96),
    ('album-3', 'Kitchen Experiments', 58),
    ('album-4', 'City Walks at Night', 132),
    ('album-5', 'Mountains and Cabins', 73),
    ('album-6', 'Portrait Favorites', 41),
  ];
  return [
    for (final (id, name, count) in albums)
      AlbumSummary(
        id: id,
        name: name,
        assetCount: count,
        coverUrls: _buildAlbumAssets(
          id,
        ).firstWhere((asset) => !asset.isVideo).thumbnailUrls,
        coverRequiresAuth: false,
      ),
  ];
}

List<PersonSummary> _buildPeople() {
  return [
    PersonSummary(
      id: 'person-1',
      name: 'Avery',
      assetCount: 64,
      thumbnailUrls: [_photoUrl(64, width: 400, height: 400)],
    ),
    PersonSummary(
      id: 'person-2',
      name: 'Jordan',
      assetCount: 48,
      thumbnailUrls: [_photoUrl(1012, width: 400, height: 400)],
    ),
    PersonSummary(
      id: 'person-3',
      name: 'Mila',
      assetCount: 31,
      thumbnailUrls: [_photoUrl(1027, width: 400, height: 400)],
    ),
    PersonSummary(
      id: 'person-4',
      name: 'Noah',
      assetCount: 27,
      thumbnailUrls: [_photoUrl(883, width: 400, height: 400)],
    ),
    PersonSummary(
      id: 'person-5',
      name: 'Sofia',
      assetCount: 19,
      thumbnailUrls: [_photoUrl(996, width: 400, height: 400)],
    ),
  ];
}

List<AssetSummary> _buildAlbumAssets(String albumId) =>
    _photoAssets(albumId, switch (albumId) {
      'album-1' => _surf,
      'album-2' => _family,
      'album-3' => _kitchen,
      'album-4' => _cityNights,
      'album-5' => _mountains,
      'album-6' => _portraits,
      _ => const [],
    });

List<AssetSummary> _buildPersonAssets(String personId) {
  final timeline = _buildTimeline();

  final personOffsets = <String, int>{
    'person-1': 4,
    'person-2': 22,
    'person-3': 40,
    'person-4': 58,
    'person-5': 76,
  };

  final start = personOffsets[personId] ?? 0;
  final end = (start + 16).clamp(0, timeline.length);
  if (start >= end) {
    return const [];
  }

  return timeline.sublist(start, end);
}
