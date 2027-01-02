import '../entities/asset_sort_order.dart';
import '../entities/asset_summary.dart';
import '../entities/authenticated_session.dart';
import '../entities/day_range.dart';
import '../entities/media_page.dart';
import '../entities/place_summary.dart';

/// Read-only queries behind Home's shelves that the library sections do not
/// need: photo counts per month, and photos by date with their location.
abstract class HomeFeedRepository {
  /// Photo counts per month, newest first; empty when the server has none.
  Future<List<MonthBucket>> fetchMonths(AuthenticatedSession session);

  /// Timeline photos and videos, with location where known. [days] filters
  /// by the local date a photo was taken.
  Future<MediaPage<AssetSummary>> fetchPhotos(
    AuthenticatedSession session, {
    DayRange? days,
    PlaceSummary? place,
    bool favoritesOnly = false,
    AssetSortOrder sortOrder = AssetSortOrder.newestFirst,
    String? page,
    int pageSize = 60,
  });
}

/// Used when the media source has no home queries. Home then builds its
/// shelves from the library data alone.
class UnavailableHomeFeedRepository implements HomeFeedRepository {
  const UnavailableHomeFeedRepository();

  @override
  Future<List<MonthBucket>> fetchMonths(AuthenticatedSession session) async =>
      const [];

  @override
  Future<MediaPage<AssetSummary>> fetchPhotos(
    AuthenticatedSession session, {
    DayRange? days,
    PlaceSummary? place,
    bool favoritesOnly = false,
    AssetSortOrder sortOrder = AssetSortOrder.newestFirst,
    String? page,
    int pageSize = 60,
  }) async => const MediaPage(items: []);
}
