import 'dart:math';

import '../../../core/domain/entities/asset_summary.dart';
import '../../../core/domain/entities/authenticated_session.dart';
import '../../../core/domain/entities/media_page.dart';
import '../../../core/domain/repositories/media_repository.dart';
import '../../../core/domain/repositories/screensaver_preferences.dart';

/// Collects shuffled photos for the screensaver. Videos are skipped; a source
/// with no photos falls back to the whole library.
class ScreensaverFeed {
  ScreensaverFeed(this._media, this._session, {Random? random})
    : _random = random ?? Random();

  final MediaRepository _media;
  final AuthenticatedSession _session;
  final Random _random;

  /// Enough for hours at the default interval without pulling a whole library.
  static const maxPhotos = 240;
  static const _pageSize = 60;
  static const _maxPages = 4;

  Future<List<AssetSummary>> load(ScreensaverSource source) async {
    var photos = await _photosFrom(source);
    if (photos.isEmpty && source != ScreensaverSource.library) {
      photos = await _photosFrom(ScreensaverSource.library);
    }
    return photos..shuffle(_random);
  }

  Future<List<AssetSummary>> _photosFrom(ScreensaverSource source) async {
    try {
      final assets = switch (source) {
        ScreensaverSource.memories => [
          for (final memory in await _media.fetchMemories(_session))
            ...memory.assets,
        ],
        ScreensaverSource.favorites => await _pages(
          (page) => _media.fetchFavoritesPage(
            _session,
            page: page,
            pageSize: _pageSize,
          ),
        ),
        ScreensaverSource.library => await _pages(
          (page) => _media.fetchTimelinePage(
            _session,
            page: page,
            pageSize: _pageSize,
          ),
        ),
      };
      final seen = <String>{};
      return [
        for (final asset in assets)
          if (!asset.isVideo && seen.add(asset.id)) asset,
      ].take(maxPhotos).toList();
    } catch (_) {
      // An unreachable source just yields no photos; the caller falls back.
      return [];
    }
  }

  Future<List<AssetSummary>> _pages(
    Future<MediaPage<AssetSummary>> Function(String? page) fetch,
  ) async {
    final assets = <AssetSummary>[];
    String? page;
    for (var i = 0; i < _maxPages; i++) {
      final result = await fetch(page);
      assets.addAll(result.items);
      if (!result.hasMore || assets.length >= maxPhotos) break;
      page = result.nextPage;
    }
    return assets;
  }
}
