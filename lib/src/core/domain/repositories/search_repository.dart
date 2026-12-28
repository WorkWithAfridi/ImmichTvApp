import '../entities/asset_summary.dart';
import '../entities/authenticated_session.dart';
import '../entities/media_page.dart';

/// How a library search matches photos.
enum AssetSearchMode {
  /// Immich smart search (CLIP): describe what is in the photo, such as
  /// "beach at sunset" or "dog in snow". Needs machine learning on the server.
  smart,

  /// Matches the original file name, such as "IMG_2041".
  fileName,
}

/// Read-only library search.
abstract interface class SearchRepository {
  Future<MediaPage<AssetSummary>> searchAssets(
    AuthenticatedSession session, {
    required String query,
    AssetSearchMode mode = AssetSearchMode.smart,
    String? page,
    int pageSize = 60,
  });
}

/// Used when the media repository cannot search (test fakes, no-op builds).
class UnavailableSearchRepository implements SearchRepository {
  const UnavailableSearchRepository();

  @override
  Future<MediaPage<AssetSummary>> searchAssets(
    AuthenticatedSession session, {
    required String query,
    AssetSearchMode mode = AssetSearchMode.smart,
    String? page,
    int pageSize = 60,
  }) async => const MediaPage(items: []);
}
