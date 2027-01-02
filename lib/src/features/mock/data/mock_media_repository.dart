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
    final assets = _timeline
        .where(
          (asset) => asset.city == place.city && asset.country == place.country,
        )
        .toList(growable: false);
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

  /// Demo search: matches place names and "video", otherwise returns a
  /// stable sample for the query, as smart search always ranks something.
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
  final imageSeeds = [
    'immichtv-city-1',
    'immichtv-portrait-2',
    'immichtv-road-3',
    'immichtv-coast-4',
    'immichtv-mountain-5',
    'immichtv-river-6',
    'immichtv-studio-7',
    'immichtv-forest-8',
    'immichtv-night-9',
    'immichtv-interior-10',
    'immichtv-sunrise-11',
    'immichtv-travel-12',
  ];
  final videoUrls = [
    'https://samplelib.com/lib/preview/mp4/sample-5s.mp4',
    'https://samplelib.com/lib/preview/mp4/sample-10s.mp4',
    'https://samplelib.com/lib/preview/mp4/sample-15s.mp4',
  ];

  for (var index = 0; index < 180; index++) {
    final createdAt = start.subtract(Duration(hours: index * 7));
    final id = 'mock-asset-${index + 1}';
    final imageSeed = imageSeeds[index % imageSeeds.length];
    final isVideo = index % 11 == 0;
    final thumbnailUrl = _picsumSquareUrl(
      seed: isVideo ? 'video-thumb-$imageSeed' : imageSeed,
      size: 800,
    );
    final displayUrl = isVideo
        ? videoUrls[index % videoUrls.length]
        : _picsumUrl(seed: imageSeed, width: 1600, height: 1067);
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

String _picsumSquareUrl({required String seed, required int size}) =>
    _picsumUrl(seed: seed, width: size, height: size);

String _picsumUrl({
  required String seed,
  required int width,
  required int height,
}) => 'https://picsum.photos/seed/$seed/$width/$height';

/// The demo library behind Home, dated around [now] so it always has
/// memories for today, this month in earlier years, older months and a trip.
/// Newest first.
List<AssetSummary> _homeLibrary(DateTime now) {
  final today = dayOf(now);
  final templates = _buildTimeline();
  final items = <AssetSummary>[];
  void add(DateTime day, int count, {String? city, String? country}) {
    for (var i = 0; i < count; i++) {
      final index = items.length;
      final template = templates[index % templates.length];
      items.add(
        AssetSummary(
          id: 'demo-${index + 1}',
          thumbnailUrls: template.thumbnailUrls,
          displayUrls: template.displayUrls,
          type: template.type,
          createdAt: day.add(Duration(hours: 9, minutes: i * 11)),
          requiresAuth: false,
          city: city,
          country: country,
          isFavorite: index % 5 == 2,
          aspectRatio: template.aspectRatio,
        ),
      );
    }
  }

  void home(DateTime day, int count) =>
      add(day, count, city: 'Vancouver', country: 'Canada');

  for (final (ago, count) in const [(0, 6), (1, 3), (4, 9), (8, 12), (13, 5)]) {
    home(today.subtract(Duration(days: ago)), count);
  }
  for (var day = 0; day < 5; day++) {
    add(
      today.subtract(Duration(days: 40 + day)),
      7,
      city: day < 3 ? 'Lisbon' : 'Porto',
      country: 'Portugal',
    );
  }
  for (final (ago, count) in const [(1, 11), (3, 8), (6, 24), (10, 9)]) {
    home(DateTime.utc(today.year - ago, today.month, today.day), count);
    // Mid-month, so this month has more than one day whatever today is.
    home(DateTime.utc(today.year - ago, today.month, 15), 14);
  }
  for (final monthsAgo in const [17, 22, 27, 33]) {
    home(DateTime.utc(today.year, today.month - monthsAgo, 12), 18);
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
    final matching = _buildTimeline()
        .where((asset) => int.parse(asset.id.split('-').last) % 4 == index)
        .map(
          (asset) => AssetSummary(
            id: asset.id,
            thumbnailUrls: asset.thumbnailUrls,
            displayUrls: asset.displayUrls,
            type: asset.type,
            createdAt: asset.createdAt,
            requiresAuth: false,
            city: location['city'],
            country: location['country'],
          ),
        )
        .toList(growable: false);
    if (matching.isEmpty) {
      continue;
    }
    places.add(
      PlaceSummary(
        id: '${location['city']}|${location['country']}',
        city: location['city']!,
        state: '',
        country: location['country']!,
        preview: matching.first,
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
      thumbnailUrls: const [
        'mock://person-avery?palette=dusk&variant=thumbnail',
      ],
    ),
    PersonSummary(
      id: 'person-2',
      name: 'Jordan',
      assetCount: 48,
      thumbnailUrls: const [
        'mock://person-jordan?palette=forest&variant=thumbnail',
      ],
    ),
    PersonSummary(
      id: 'person-3',
      name: 'Mila',
      assetCount: 31,
      thumbnailUrls: const [
        'mock://person-mila?palette=ember&variant=thumbnail',
      ],
    ),
    PersonSummary(
      id: 'person-4',
      name: 'Noah',
      assetCount: 27,
      thumbnailUrls: const [
        'mock://person-noah?palette=sunrise&variant=thumbnail',
      ],
    ),
    PersonSummary(
      id: 'person-5',
      name: 'Sofia',
      assetCount: 19,
      thumbnailUrls: const [
        'mock://person-sofia?palette=sea-glass&variant=thumbnail',
      ],
    ),
  ];
}

List<AssetSummary> _buildAlbumAssets(String albumId) {
  final timeline = _buildTimeline();

  final albumOffsets = <String, int>{
    'album-1': 0,
    'album-2': 8,
    'album-3': 16,
    'album-4': 24,
    'album-5': 32,
    'album-6': 40,
  };

  final start = albumOffsets[albumId] ?? 0;
  final end = (start + 18).clamp(0, timeline.length);
  if (start >= end) {
    return const [];
  }

  return timeline.sublist(start, end);
}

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
