import 'dart:convert';

import 'package:dio/dio.dart';

import '../../../core/config/demo_mode.dart';
import '../../../core/logging/app_logger.dart';
import '../../../core/domain/entities/album_summary.dart';
import '../../../core/domain/entities/asset_sort_order.dart';
import '../../../core/domain/entities/authenticated_session.dart';
import '../../../core/domain/entities/asset_summary.dart';
import '../../../core/domain/entities/day_range.dart';
import '../../../core/domain/entities/media_page.dart';
import '../../../core/domain/entities/memory_summary.dart';
import '../../../core/domain/entities/person_summary.dart';
import '../../../core/domain/entities/place_summary.dart';
import '../../../core/domain/entities/server_capabilities.dart';
import '../../../core/network/immich_headers.dart';
import '../../../core/domain/repositories/home_feed_repository.dart';
import '../../../core/domain/repositories/media_repository.dart';
import '../../../core/domain/repositories/search_repository.dart';
import '../../../core/domain/repositories/playback_preferences.dart';
import '../../../platform/storage/platform_playback_preferences.dart';
import '../../mock/data/mock_media_repository.dart';

class ImmichMediaRepository
    implements MediaRepository, SearchRepository, HomeFeedRepository {
  ImmichMediaRepository({
    required Dio dio,
    PlaybackPreferences? playbackPreferences,
  }) : _dio = dio,
       _playbackPreferences =
           playbackPreferences ?? PlatformPlaybackPreferences.shared,
       _mockMediaRepository = MockMediaRepository();

  final Dio _dio;
  final PlaybackPreferences _playbackPreferences;
  final MockMediaRepository _mockMediaRepository;

  @override
  Future<List<AlbumSummary>> fetchAlbums(AuthenticatedSession session) async {
    if (DemoMode.matchesServerUrl(session.serverConfig.serverUrl)) {
      return _mockMediaRepository.fetchAlbums(session);
    }

    final response = await _dio.get<List<dynamic>>(
      session.serverConfig.apiEndpoint('albums').toString(),
      options: Options(headers: ImmichHeaders.sessionHeaders(session)),
    );

    final items = response.data ?? const [];
    final albums = items
        .whereType<Map<String, dynamic>>()
        .map((item) => _mapAlbum(item, session))
        .whereType<AlbumSummary>()
        .toList(growable: false);
    final sortedAlbums = albums.toList(growable: false)
      ..sort((a, b) {
        final assetCountCompare = b.assetCount.compareTo(a.assetCount);
        if (assetCountCompare != 0) {
          return assetCountCompare;
        }

        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
    return sortedAlbums;
  }

  @override
  Future<List<PersonSummary>> fetchPeople(AuthenticatedSession session) async {
    if (DemoMode.matchesServerUrl(session.serverConfig.serverUrl)) {
      return _mockMediaRepository.fetchPeople(session);
    }

    const pageSize = 100;
    final items = <Map<String, dynamic>>[];
    var page = 1;
    while (true) {
      final response = await _dio.get<dynamic>(
        session.serverConfig.apiEndpoint('people').toString(),
        queryParameters: {'page': page, 'size': pageSize},
        options: Options(headers: ImmichHeaders.sessionHeaders(session)),
      );
      final pageItems = _extractPeopleMaps(response.data);
      items.addAll(pageItems);

      final hasNextPage = response.data is Map<String, dynamic>
          ? response.data['hasNextPage'] == true
          : false;
      if (!hasNextPage || pageItems.isEmpty) {
        break;
      }
      page += 1;
    }
    // Immich already orders people: favorites, then named, then the most
    // photographed.
    return items
        .map((item) => _mapPerson(item, session))
        .whereType<PersonSummary>()
        .toList(growable: false);
  }

  @override
  Future<List<MemorySummary>> fetchMemories(
    AuthenticatedSession session,
  ) async {
    if (DemoMode.matchesServerUrl(session.serverConfig.serverUrl)) {
      return _mockMediaRepository.fetchMemories(session);
    }
    if (!session.capabilities.supports(ServerFeature.memories)) {
      return const <MemorySummary>[];
    }

    final response = await _dio.get<dynamic>(
      session.serverConfig.apiEndpoint('memories').toString(),
      queryParameters: const {'size': 50},
      options: Options(headers: ImmichHeaders.sessionHeaders(session)),
    );

    final items = _extractMemoryMaps(response.data);
    return items
        .map(
          (item) => MemorySummary.fromJson(
            item,
            assets: _memoryAssets(item, session),
          ),
        )
        .where((memory) => memory.assets.isNotEmpty)
        .toList(growable: false);
  }

  @override
  Future<List<PlaceSummary>> fetchPlaces(AuthenticatedSession session) async {
    if (DemoMode.matchesServerUrl(session.serverConfig.serverUrl)) {
      return _mockMediaRepository.fetchPlaces(session);
    }
    if (!session.capabilities.supports(ServerFeature.map)) {
      return const <PlaceSummary>[];
    }

    final response = await _dio.get<dynamic>(
      session.serverConfig.apiEndpoint('search/cities').toString(),
      options: Options(headers: ImmichHeaders.sessionHeaders(session)),
    );

    final assets = _extractAssetMaps(response.data)
        .map((item) => _mapAsset(item, session))
        .whereType<AssetSummary>()
        .toList(growable: false);

    final places = <String, PlaceSummary>{};
    for (final asset in assets) {
      final place = PlaceSummary.fromAsset(asset);
      if (place.city.isEmpty || places.containsKey(place.id)) {
        continue;
      }
      places[place.id] = place;
    }

    final sorted = places.values.toList()
      ..sort((a, b) => a.city.toLowerCase().compareTo(b.city.toLowerCase()));
    return List<PlaceSummary>.unmodifiable(sorted);
  }

  @override
  Future<MediaPage<AssetSummary>> fetchPlaceAssetsPage(
    AuthenticatedSession session, {
    required PlaceSummary place,
    AssetSortOrder sortOrder = AssetSortOrder.newestFirst,
    String? page,
    int pageSize = 120,
  }) async {
    if (DemoMode.matchesServerUrl(session.serverConfig.serverUrl)) {
      return _mockMediaRepository.fetchPlaceAssetsPage(
        session,
        place: place,
        sortOrder: sortOrder,
        page: page,
        pageSize: pageSize,
      );
    }

    final pageNumber = int.tryParse(page ?? '1') ?? 1;
    final data = <String, dynamic>{
      'city': place.city,
      'page': pageNumber,
      'size': pageSize,
      'order': sortOrder.apiValue,
      'visibility': 'timeline',
    };
    if (place.state.isNotEmpty) {
      data['state'] = place.state;
    }
    if (place.country.isNotEmpty) {
      data['country'] = place.country;
    }

    final response = await _dio.post<dynamic>(
      session.serverConfig.apiEndpoint('search/metadata').toString(),
      data: data,
      options: Options(
        headers: {
          ...ImmichHeaders.sessionHeaders(session),
          'Content-Type': 'application/json',
        },
      ),
    );

    final items = _extractAssetMaps(response.data);
    return MediaPage(
      items: items
          .map((item) => _mapAsset(item, session))
          .whereType<AssetSummary>()
          .toList(growable: false),
      nextPage:
          _extractNextPage(response.data) ??
          _extractCountBasedNextPage(
            response.data,
            currentPage: pageNumber,
            pageSize: pageSize,
            currentItemCount: items.length,
          ),
    );
  }

  @override
  Future<MediaPage<AssetSummary>> fetchAlbumAssetsPage(
    AuthenticatedSession session, {
    required String albumId,
    AssetSortOrder sortOrder = AssetSortOrder.newestFirst,
    String? page,
    int pageSize = 120,
  }) async {
    if (DemoMode.matchesServerUrl(session.serverConfig.serverUrl)) {
      return _mockMediaRepository.fetchAlbumAssetsPage(
        session,
        albumId: albumId,
        sortOrder: sortOrder,
        page: page,
        pageSize: pageSize,
      );
    }

    final pageNumber = int.tryParse(page ?? '1') ?? 1;
    final response = await _dio.post<dynamic>(
      session.serverConfig.apiEndpoint('search/metadata').toString(),
      data: {
        'albumIds': [albumId],
        'page': pageNumber,
        'size': pageSize,
        'order': sortOrder.apiValue,
        'visibility': 'timeline',
      },
      options: Options(
        headers: {
          ...ImmichHeaders.sessionHeaders(session),
          'Content-Type': 'application/json',
        },
      ),
    );

    final items = _extractAssetMaps(response.data);
    return MediaPage(
      items: items
          .map((item) => _mapAsset(item, session))
          .whereType<AssetSummary>()
          .toList(growable: false),
      nextPage:
          _extractNextPage(response.data) ??
          _extractCountBasedNextPage(
            response.data,
            currentPage: pageNumber,
            pageSize: pageSize,
            currentItemCount: items.length,
          ),
    );
  }

  @override
  Future<MediaPage<AssetSummary>> fetchPersonAssetsPage(
    AuthenticatedSession session, {
    required String personId,
    AssetSortOrder sortOrder = AssetSortOrder.newestFirst,
    String? page,
    int pageSize = 120,
  }) async {
    if (DemoMode.matchesServerUrl(session.serverConfig.serverUrl)) {
      return _mockMediaRepository.fetchPersonAssetsPage(
        session,
        personId: personId,
        sortOrder: sortOrder,
        page: page,
        pageSize: pageSize,
      );
    }

    final pageNumber = int.tryParse(page ?? '1') ?? 1;
    final response = await _dio.post<dynamic>(
      session.serverConfig.apiEndpoint('search/metadata').toString(),
      data: {
        'personIds': [personId],
        'page': pageNumber,
        'size': pageSize,
        'order': sortOrder.apiValue,
        'visibility': 'timeline',
      },
      options: Options(
        headers: {
          ...ImmichHeaders.sessionHeaders(session),
          'Content-Type': 'application/json',
        },
      ),
    );

    final items = _extractAssetMaps(response.data);
    return MediaPage(
      items: items
          .map((item) => _mapAsset(item, session))
          .whereType<AssetSummary>()
          .toList(growable: false),
      nextPage:
          _extractNextPage(response.data) ??
          _extractCountBasedNextPage(
            response.data,
            currentPage: pageNumber,
            pageSize: pageSize,
            currentItemCount: items.length,
          ),
    );
  }

  @override
  Future<MediaPage<AssetSummary>> searchAssets(
    AuthenticatedSession session, {
    required String query,
    AssetSearchMode mode = AssetSearchMode.smart,
    String? page,
    int pageSize = 60,
  }) async {
    if (DemoMode.matchesServerUrl(session.serverConfig.serverUrl)) {
      return _mockMediaRepository.searchAssets(
        session,
        query: query,
        mode: mode,
        page: page,
        pageSize: pageSize,
      );
    }
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const MediaPage(items: []);

    final pageNumber = int.tryParse(page ?? '1') ?? 1;
    final response = await _dio.post<dynamic>(
      session.serverConfig
          .apiEndpoint(
            mode == AssetSearchMode.smart ? 'search/smart' : 'search/metadata',
          )
          .toString(),
      data: {
        if (mode == AssetSearchMode.smart)
          'query': trimmed
        else
          'originalFileName': trimmed,
        'page': pageNumber,
        'size': pageSize,
        'visibility': 'timeline',
      },
      options: Options(
        headers: {
          ...ImmichHeaders.sessionHeaders(session),
          'Content-Type': 'application/json',
        },
      ),
    );

    final items = _extractAssetMaps(response.data);
    return MediaPage(
      items: items
          .map((item) => _mapAsset(item, session))
          .whereType<AssetSummary>()
          .toList(growable: false),
      nextPage:
          _extractNextPage(response.data) ??
          _extractCountBasedNextPage(
            response.data,
            currentPage: pageNumber,
            pageSize: pageSize,
            currentItemCount: items.length,
          ),
    );
  }

  @override
  Future<MediaPage<AssetSummary>> fetchFavoritesPage(
    AuthenticatedSession session, {
    AssetSortOrder sortOrder = AssetSortOrder.newestFirst,
    String? page,
    int pageSize = 30,
  }) async {
    if (DemoMode.matchesServerUrl(session.serverConfig.serverUrl)) {
      return _mockMediaRepository.fetchFavoritesPage(
        session,
        sortOrder: sortOrder,
        page: page,
        pageSize: pageSize,
      );
    }

    logger.info(
      'Fetching favorite assets for ${session.user.email} page ${page ?? '1'}',
    );
    final Map<String, dynamic> requestBody = {
      'isFavorite': true,
      'size': pageSize,
      'order': sortOrder.apiValue,
    };
    if (page != null) {
      requestBody['page'] = int.tryParse(page) ?? page;
    }
    final response = await _dio.post<dynamic>(
      session.serverConfig.apiEndpoint('search/metadata').toString(),
      data: requestBody,
      options: Options(
        headers: {
          ...ImmichHeaders.sessionHeaders(session),
          'Content-Type': 'application/json',
        },
      ),
    );

    final items = _extractAssetMaps(response.data);
    logger.info('Favorite assets payload returned ${items.length} items');
    return MediaPage(
      items: items
          .map((item) => _mapAsset(item, session))
          .whereType<AssetSummary>()
          .toList(growable: false),
      nextPage: _extractNextPage(response.data),
    );
  }

  @override
  Future<MediaPage<AssetSummary>> fetchTimelinePage(
    AuthenticatedSession session, {
    String? page,
    int pageSize = 30,
    int? year,
  }) async {
    if (DemoMode.matchesServerUrl(session.serverConfig.serverUrl)) {
      return _mockMediaRepository.fetchTimelinePage(
        session,
        page: page,
        pageSize: pageSize,
        year: year,
      );
    }

    logger.info(
      'Fetching timeline assets for ${session.user.email} page ${page ?? '1'} year ${year?.toString() ?? 'all'}',
    );
    final searchTimeline = await _fetchTimelineViaSearchMetadata(
      session,
      page: page,
      pageSize: pageSize,
      year: year,
    );
    logger.info(
      'Timeline asset search returned ${searchTimeline.items.length} assets',
    );
    return searchTimeline;
  }

  Future<MediaPage<AssetSummary>> _fetchTimelineViaSearchMetadata(
    AuthenticatedSession session, {
    String? page,
    required int pageSize,
    int? year,
  }) async {
    final Map<String, dynamic> requestBody = {
      'size': pageSize,
      'visibility': 'timeline',
      'order': 'desc',
    };
    if (page != null) {
      requestBody['page'] = int.tryParse(page) ?? page;
    }
    if (year != null) {
      requestBody['takenAfter'] = DateTime.utc(year, 1, 1).toIso8601String();
      requestBody['takenBefore'] = DateTime.utc(
        year + 1,
        1,
        1,
      ).subtract(const Duration(milliseconds: 1)).toIso8601String();
    }
    final response = await _dio.post<dynamic>(
      session.serverConfig.apiEndpoint('search/metadata').toString(),
      data: requestBody,
      options: Options(
        headers: {
          ...ImmichHeaders.sessionHeaders(session),
          'Content-Type': 'application/json',
        },
      ),
    );

    final items = _extractAssetMaps(response.data);
    return MediaPage(
      items: items
          .map((item) => _mapAsset(item, session))
          .whereType<AssetSummary>()
          .toList(growable: false),
      nextPage: _extractNextPage(response.data),
    );
  }

  @override
  Future<List<MonthBucket>> fetchMonths(AuthenticatedSession session) async {
    if (DemoMode.matchesServerUrl(session.serverConfig.serverUrl)) {
      return _mockMediaRepository.fetchMonths(session);
    }
    // Before v2 the endpoint needed other parameters.
    if ((session.capabilities.major ?? 2) < 2) return const [];

    final response = await _dio.get<dynamic>(
      session.serverConfig.apiEndpoint('timeline/buckets').toString(),
      queryParameters: const {'visibility': 'timeline'},
      options: Options(headers: ImmichHeaders.sessionHeaders(session)),
    );
    final data = response.data;
    if (data is! List) return const [];
    final months = <MonthBucket>[
      for (final item in data.whereType<Map<String, dynamic>>())
        if (DateTime.tryParse(item['timeBucket']?.toString() ?? '')
            case final date?)
          MonthBucket(
            year: date.year,
            month: date.month,
            count: int.tryParse(item['count']?.toString() ?? '') ?? 0,
          ),
    ];
    return months..sort((a, b) => b.days.from.compareTo(a.days.from));
  }

  /// The server filters by the exact moment a photo was taken, in UTC. Asking
  /// for this much more on both sides covers every time zone; the local date
  /// then decides.
  static const _zoneMargin = Duration(hours: 14);

  @override
  Future<MediaPage<AssetSummary>> fetchPhotos(
    AuthenticatedSession session, {
    DayRange? days,
    PlaceSummary? place,
    bool favoritesOnly = false,
    AssetSortOrder sortOrder = AssetSortOrder.newestFirst,
    String? page,
    int pageSize = 60,
  }) async {
    if (DemoMode.matchesServerUrl(session.serverConfig.serverUrl)) {
      return _mockMediaRepository.fetchPhotos(
        session,
        days: days,
        place: place,
        favoritesOnly: favoritesOnly,
        sortOrder: sortOrder,
        page: page,
        pageSize: pageSize,
      );
    }

    final response = await _dio.post<dynamic>(
      session.serverConfig.apiEndpoint('search/metadata').toString(),
      data: {
        'page': int.tryParse(page ?? '1') ?? 1,
        'size': pageSize,
        'order': sortOrder.apiValue,
        'visibility': 'timeline',
        'withExif': true,
        if (favoritesOnly) 'isFavorite': true,
        if (days != null) ...{
          'takenAfter': days.from.subtract(_zoneMargin).toIso8601String(),
          'takenBefore': days.to
              .add(const Duration(days: 1) + _zoneMargin)
              .toIso8601String(),
        },
        if (place != null) ...{
          'city': place.city,
          if (place.state.isNotEmpty) 'state': place.state,
          if (place.country.isNotEmpty) 'country': place.country,
        },
      },
      options: Options(
        headers: {
          ...ImmichHeaders.sessionHeaders(session),
          'Content-Type': 'application/json',
        },
      ),
    );
    return MediaPage(
      items: [
        for (final item in _extractAssetMaps(response.data))
          if (_mapAsset(item, session) case final asset?)
            if (days == null || days.contains(asset.createdAt)) asset,
      ],
      nextPage: _extractNextPage(response.data),
    );
  }

  String? _extractNextPage(dynamic payload) {
    if (payload is Map<String, dynamic>) {
      final directNextPage = payload['nextPage'];
      if (directNextPage != null && directNextPage.toString().isNotEmpty) {
        return directNextPage.toString();
      }

      for (final key in const ['assets', 'items', 'results', 'data']) {
        final nested = payload[key];
        if (nested is Map<String, dynamic>) {
          final nestedNextPage = _extractNextPage(nested);
          if (nestedNextPage != null && nestedNextPage.isNotEmpty) {
            return nestedNextPage;
          }
        }
      }
    }

    return null;
  }

  String? _extractCountBasedNextPage(
    dynamic payload, {
    required int currentPage,
    required int pageSize,
    required int currentItemCount,
  }) {
    if (payload is Map<String, dynamic>) {
      final rawCount = payload['count'];
      final count = rawCount is int
          ? rawCount
          : int.tryParse(rawCount?.toString() ?? '');
      if (count != null) {
        return count > currentPage * pageSize ? '${currentPage + 1}' : null;
      }
    }

    return currentItemCount >= pageSize ? '${currentPage + 1}' : null;
  }

  List<Map<String, dynamic>> _extractAssetMaps(dynamic payload) {
    if (payload is List) {
      return payload.whereType<Map<String, dynamic>>().toList(growable: false);
    }

    if (payload is Map<String, dynamic>) {
      final directItems = payload['items'];
      if (directItems is List) {
        return directItems.whereType<Map<String, dynamic>>().toList(
          growable: false,
        );
      }

      final candidates = <dynamic>[
        payload['assets'],
        payload['items'],
        payload['results'],
        payload['data'],
      ];

      for (final nested in candidates) {
        if (nested is List) {
          return nested.whereType<Map<String, dynamic>>().toList(
            growable: false,
          );
        }

        if (nested is Map<String, dynamic>) {
          final nestedItems = _extractAssetMaps(nested);
          if (nestedItems.isNotEmpty) {
            return nestedItems;
          }
        }
      }
    }

    return const [];
  }

  List<Map<String, dynamic>> _extractPeopleMaps(dynamic payload) {
    if (payload is List) {
      return payload.whereType<Map<String, dynamic>>().toList(growable: false);
    }

    if (payload is Map<String, dynamic>) {
      final candidates = <dynamic>[
        payload['people'],
        payload['items'],
        payload['results'],
        payload['data'],
      ];

      for (final nested in candidates) {
        if (nested is List) {
          return nested.whereType<Map<String, dynamic>>().toList(
            growable: false,
          );
        }
      }
    }

    return const [];
  }

  List<Map<String, dynamic>> _extractMemoryMaps(dynamic payload) {
    if (payload is List) {
      return payload.whereType<Map<String, dynamic>>().toList(growable: false);
    }

    if (payload is Map<String, dynamic>) {
      for (final candidate in <dynamic>[
        payload['memories'],
        payload['items'],
        payload['results'],
      ]) {
        if (candidate is List) {
          return candidate.whereType<Map<String, dynamic>>().toList(
            growable: false,
          );
        }
      }
    }

    return const [];
  }

  List<AssetSummary> _memoryAssets(
    Map<String, dynamic> memory,
    AuthenticatedSession session,
  ) {
    final rawAssets = memory['assets'];
    if (rawAssets is! List) {
      return const <AssetSummary>[];
    }
    return rawAssets
        .whereType<Map<String, dynamic>>()
        .map((item) => _mapAsset(item, session))
        .whereType<AssetSummary>()
        .toList(growable: false);
  }

  AlbumSummary? _mapAlbum(
    Map<String, dynamic> item,
    AuthenticatedSession session,
  ) {
    final id = item['id'] as String?;
    final name = (item['albumName'] ?? item['name'] ?? item['title'])
        ?.toString();
    if (id == null || id.isEmpty || name == null || name.isEmpty) {
      return null;
    }

    final assetCountValue = item['assetCount'];
    final assetCount = assetCountValue is int
        ? assetCountValue
        : int.tryParse(assetCountValue?.toString() ?? '') ?? 0;

    final coverId = item['albumThumbnailAssetId']?.toString();
    return AlbumSummary(
      id: id,
      name: name,
      assetCount: assetCount,
      coverUrls: coverId == null || coverId.isEmpty
          ? const []
          : _buildThumbnailUrls(session, coverId, 'IMAGE'),
      coverAssetId: coverId == null || coverId.isEmpty ? null : coverId,
      updatedAt: DateTime.tryParse(
        (item['lastModifiedAssetTimestamp'] ?? item['updatedAt'])?.toString() ??
            '',
      ),
    );
  }

  PersonSummary? _mapPerson(
    Map<String, dynamic> item,
    AuthenticatedSession session,
  ) {
    final id = item['id'] as String?;
    final rawName = (item['name'] ?? item['personName'] ?? item['title'])
        ?.toString()
        .trim();
    if (id == null || id.isEmpty) {
      return null;
    }

    final assetCountValue =
        item['assetCount'] ?? item['assetsCount'] ?? item['photoCount'];
    final assetCount = assetCountValue is int
        ? assetCountValue
        : int.tryParse(assetCountValue?.toString() ?? '');

    return PersonSummary(
      id: id,
      name: rawName ?? '',
      assetCount: assetCount,
      thumbnailUrls: [
        session.serverConfig.apiEndpoint('people/$id/thumbnail').toString(),
      ],
    );
  }

  AssetSummary? _mapAsset(
    Map<String, dynamic> item,
    AuthenticatedSession session,
  ) {
    final id = item['id'] as String?;
    if (id == null || id.isEmpty) {
      return null;
    }

    final type = (item['type'] ?? item['originalPath'] ?? 'asset').toString();
    final createdAtRaw =
        item['localDateTime'] ??
        item['fileCreatedAt'] ??
        item['createdAt'] ??
        item['date'];
    final createdAt = DateTime.tryParse(createdAtRaw?.toString() ?? '');

    return AssetSummary(
      id: id,
      thumbnailUrls: _buildThumbnailUrls(session, id, type),
      displayUrls: _buildDisplayUrls(session, id, type),
      type: type,
      createdAt: createdAt ?? DateTime.fromMillisecondsSinceEpoch(0),
      hlsUrl:
          _playbackPreferences.hlsEnabled &&
              session.capabilities.supports(ServerFeature.hlsVideo) &&
              type.toUpperCase().contains('VIDEO')
          ? session.serverConfig
                .apiEndpoint('assets/$id/video/stream/main.m3u8')
                .toString()
          : null,
      city: _locationField(item, 'city'),
      state: _locationField(item, 'state'),
      country: _locationField(item, 'country'),
      isFavorite: item['isFavorite'] == true,
      isScreenshot: (item['originalFileName']?.toString().toLowerCase() ?? '')
          .contains('screenshot'),
      aspectRatio: _aspectRatio(item),
    );
  }

  /// The displayed shape. The thumbhash is made from the rotated preview, so
  /// it is right on every server version; `width` and `height` are newer.
  static double? _aspectRatio(Map<String, dynamic> item) {
    final hash = item['thumbhash'];
    if (hash is String && hash.isNotEmpty) {
      try {
        final bytes = base64.decode(base64.normalize(hash));
        if (bytes.length >= 5) {
          final longest = bytes[2] & 0x80 != 0 ? 5 : 7;
          final other = bytes[3] & 7;
          if (other > 0) {
            return bytes[4] & 0x80 != 0 ? longest / other : other / longest;
          }
        }
      } on FormatException {
        // Fall through to the pixel size.
      }
    }
    final width = item['width'];
    final height = item['height'];
    return width is num && height is num && width > 0 && height > 0
        ? width / height
        : null;
  }

  String? _locationField(Map<String, dynamic> item, String key) {
    final exif = item['exifInfo'];
    final value = exif is Map ? exif[key] : item[key];
    final text = value?.toString().trim();
    return text == null || text.isEmpty ? null : text;
  }

  List<String> _buildThumbnailUrls(
    AuthenticatedSession session,
    String id,
    String type,
  ) {
    final baseThumbnail = session.serverConfig.apiEndpoint(
      'assets/$id/thumbnail',
    );
    return <String>[
      baseThumbnail
          .replace(queryParameters: const {'size': 'thumbnail'})
          .toString(),
      baseThumbnail
          .replace(queryParameters: const {'size': 'preview'})
          .toString(),
    ];
  }

  List<String> _buildDisplayUrls(
    AuthenticatedSession session,
    String id,
    String type,
  ) {
    if (type.toUpperCase().contains('VIDEO')) {
      return [
        session.serverConfig.apiEndpoint('assets/$id/original').toString(),
        session.serverConfig
            .apiEndpoint('assets/$id/thumbnail')
            .replace(queryParameters: const {'size': 'preview'})
            .toString(),
        session.serverConfig
            .apiEndpoint('assets/$id/video/playback')
            .toString(),
      ];
    }

    final previewUrl = session.serverConfig
        .apiEndpoint('assets/$id/thumbnail')
        .replace(queryParameters: const {'size': 'preview'})
        .toString();
    final thumbnailUrl = session.serverConfig
        .apiEndpoint('assets/$id/thumbnail')
        .replace(queryParameters: const {'size': 'thumbnail'})
        .toString();
    final originalUrl = session.serverConfig
        .apiEndpoint('assets/$id/original')
        .toString();

    return [previewUrl, thumbnailUrl, originalUrl];
  }
}
