import 'package:equatable/equatable.dart';

import '../../../core/domain/entities/asset_summary.dart';
import '../../../core/domain/entities/day_range.dart';

/// Several days of photos away from home.
class Trip extends Equatable {
  const Trip({required this.days, required this.cities, required this.assets});

  final DayRange days;

  /// Where it went, most photographed first.
  final List<String> cities;
  final List<AssetSummary> assets;

  @override
  List<Object?> get props => [days, cities, assets];
}

/// The city with photos on the most different days, or null when no photo
/// has a location.
String? homeCityOf(Iterable<AssetSummary> assets) {
  final days = <String, Set<DateTime>>{};
  for (final asset in assets) {
    final city = asset.city;
    if (city == null) continue;
    (days[city] ??= {}).add(dayOf(asset.createdAt));
  }
  if (days.isEmpty) return null;
  return days.entries
      .reduce((a, b) => b.value.length > a.value.length ? b : a)
      .key;
}

/// Finds trips: two or more days of photos outside [homeCity] with no photo
/// at home and no long gap in between.
///
/// Cities that come up in more than [maxVisits] separate runs are treated as
/// places the family goes often (work, grandparents), not as trips.
List<Trip> detectTrips(
  Iterable<AssetSummary> assets, {
  required String? homeCity,
  int minPhotos = 6,
  int maxVisits = 5,
}) {
  const maxGap = Duration(days: 2);
  const maxDays = 45; // Longer is living there.

  final seen = <String>{};
  final located = [
    for (final asset in assets)
      if (asset.city != null && seen.add(asset.id)) asset,
  ]..sort((a, b) => a.createdAt.compareTo(b.createdAt));

  final runs = <List<AssetSummary>>[];
  var open = false;
  for (final asset in located) {
    if (asset.city == homeCity) {
      open = false;
      continue;
    }
    if (open &&
        dayOf(asset.createdAt).difference(dayOf(runs.last.last.createdAt)) <=
            maxGap) {
      runs.last.add(asset);
    } else {
      runs.add([asset]);
      open = true;
    }
  }

  final visits = <String, int>{};
  for (final run in runs) {
    for (final city in {for (final asset in run) asset.city!}) {
      visits[city] = (visits[city] ?? 0) + 1;
    }
  }

  final trips = <Trip>[];
  for (final run in runs) {
    final days = DayRange(run.first.createdAt, run.last.createdAt);
    if (run.length < minPhotos || days.dayCount < 2) continue;
    if (days.dayCount > maxDays) continue;
    final counts = <String, int>{};
    for (final asset in run) {
      counts[asset.city!] = (counts[asset.city!] ?? 0) + 1;
    }
    final cities = counts.keys.toList()
      ..sort((a, b) => counts[b]!.compareTo(counts[a]!));
    if (visits[cities.first]! > maxVisits) continue;
    trips.add(Trip(days: days, cities: cities, assets: run));
  }
  return trips.reversed.toList(growable: false);
}
