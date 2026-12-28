import '../../../core/domain/entities/asset_summary.dart';

/// Items of [incoming] whose ids are not already in [existing].
List<AssetSummary> newAssets(
  List<AssetSummary> existing,
  List<AssetSummary> incoming,
) {
  final ids = {for (final asset in existing) asset.id};
  return [
    for (final asset in incoming)
      if (!ids.contains(asset.id)) asset,
  ];
}

/// Merges a refreshed first page into an already paged list: the refreshed
/// page wins and previously loaded later pages stay, so a background refresh
/// never collapses what the user has scrolled through. Returns [existing]
/// unchanged when nothing moved, so equality checks can skip a rebuild.
List<AssetSummary> mergeRefreshedFirstPage({
  required List<AssetSummary> existing,
  required List<AssetSummary> refreshedFirstPage,
}) {
  if (existing.isEmpty) return refreshedFirstPage;
  if (_sameIds(existing, refreshedFirstPage)) return existing;
  final refreshed = {for (final asset in refreshedFirstPage) asset.id};
  return List<AssetSummary>.unmodifiable([
    ...refreshedFirstPage,
    ...existing.where((asset) => !refreshed.contains(asset.id)),
  ]);
}

bool _sameIds(List<AssetSummary> a, List<AssetSummary> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
