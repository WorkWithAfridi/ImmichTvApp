import 'dart:math';

import '../../../core/domain/entities/album_summary.dart';
import '../../../core/domain/entities/asset_summary.dart';
import '../../../core/domain/entities/day_range.dart';
import '../../../core/domain/entities/memory_summary.dart';
import '../../../core/domain/entities/person_summary.dart';
import '../../../core/domain/entities/place_summary.dart';
import '../../library/domain/asset_grouping.dart';
import 'home_feed.dart';
import 'home_settings.dart';
import 'trip_detector.dart';

/// A month and the photos loaded for it.
typedef MonthPhotos = ({MonthBucket bucket, List<AssetSummary> photos});

/// Chooses what Home shows from what has loaded so far. Pure: the same inputs
/// give the same feed, and random choices are fixed for the whole day.
class HomeFeedBuilder {
  HomeFeedBuilder({
    required DateTime today,
    this.settings = const HomeSettings(),
    this.hiddenPhotoIds = const {},
  }) : today = dayOf(today);

  final DateTime today;
  final HomeSettings settings;

  /// Photos of hidden people.
  final Set<String> hiddenPhotoIds;

  static const maxShelves = 7;
  static const maxStories = 5;
  static const _maxMemoryStories = 3;
  static const shelfLimit = 20;

  Random _random(int salt) => Random(
    today.year * 10000 + today.month * 100 + today.day + salt * 100000000,
  );

  List<T> _shuffled<T>(Iterable<T> items, int salt) =>
      items.toList()..shuffle(_random(salt));

  bool isVisible(AssetSummary asset) =>
      !hiddenPhotoIds.contains(asset.id) && !settings.hidesDay(asset.createdAt);

  List<AssetSummary> visible(Iterable<AssetSummary> assets) =>
      assets.where(isVisible).toList(growable: false);

  /// This month in earlier years, newest first.
  List<MonthBucket> monthsThroughYears(List<MonthBucket> months) => [
    for (final month in months)
      if (month.month == today.month &&
          month.year < today.year &&
          month.count >= 5 &&
          !settings.hidesAll(month.days))
        month,
  ].take(8).toList(growable: false);

  /// Older months to bring back today: the first for the opening view, the
  /// rest for Rediscover. Skips months featured on an earlier day until every
  /// month has had its turn.
  List<MonthBucket> archiveMonths(List<MonthBucket> months) {
    final yearAgo = DateTime.utc(today.year - 1, today.month, today.day);
    final old = [
      for (final month in months)
        if (month.days.to.isBefore(yearAgo) &&
            month.month != today.month &&
            month.count >= 12 &&
            !settings.hidesAll(month.days))
          month,
    ];
    bool isFresh(MonthBucket month) {
      final featured = settings.featuredMonths[month.key];
      return featured == null || featured == today;
    }

    // Shuffle everything first so today's picks stay the same once they are
    // recorded as featured today.
    final shuffled = _shuffled(old, 1);
    return [
      ...shuffled.where(isFresh),
      ...shuffled.where((month) => !isFresh(month)),
    ].take(3).toList(growable: false);
  }

  /// Places to look for past trips in today.
  List<PlaceSummary> tripPlaces(List<PlaceSummary> places, String? homeCity) =>
      _shuffled(
        places.where((place) => place.city != homeCity),
        2,
      ).take(6).toList(growable: false);

  HomeFeed build({
    List<MemorySummary> memories = const [],
    List<AssetSummary> recent = const [],
    bool recentIsComplete = true,
    List<AssetSummary> favorites = const [],
    List<MonthPhotos> months = const [],
    List<MonthPhotos> archive = const [],
    List<Trip> trips = const [],
    List<PersonSummary> people = const [],
    List<AlbumSummary> albums = const [],
    List<PlaceSummary> places = const [],

    /// The shelves on screen now. They keep their order, so a shelf that
    /// loads late never pushes the one someone is looking at.
    List<HomeShelfId> shown = const [],
  }) {
    final usedCovers = <String>{};
    final hiddenNames = {
      for (final person in people)
        if (settings.hiddenPeople.contains(person.id) && person.name.isNotEmpty)
          person.name,
    };
    final birthdays = [
      for (final memory in memories)
        if (memory.isBirthday &&
            memory.isFor(today) &&
            !settings.hiddenPeople.contains(memory.personId) &&
            !hiddenNames.contains(memory.personName))
          ?_birthday(memory, usedCovers),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    final onThisDay = _onThisDay(memories, usedCovers);
    final shownFavorites = visible(favorites);
    final recentDays = _recentDays(recent, recentIsComplete, usedCovers);
    final archiveStories = [
      for (final month in archive.take(1))
        ?_month(month, usedCovers, overline: 'From the archive'),
    ];

    var stories = <HomeStory>[
      for (final (daysAway, story) in birthdays)
        if (daysAway == 0) story,
      ...onThisDay.best.take(_maxMemoryStories),
      ...archiveStories,
      ?_favorites(shownFavorites, usedCovers),
    ].take(maxStories).toList();
    if (stories.isEmpty) stories = recentDays.take(1).toList();

    final thisDay = <HomeStory>[
      for (final (_, story) in birthdays) story,
      ...onThisDay.byYear,
    ];
    final monthStories = [
      for (final month in months) ?_month(month, usedCovers, overline: ''),
    ];
    final tripStories = _trips(trips, usedCovers);
    final inStories = {
      for (final story in stories)
        if (story.kind != HomeStoryKind.favorites)
          for (final asset in story.assets) asset.id,
    };
    final rediscover = _shuffled(
      visible([for (final month in archive.skip(1)) ...month.photos]).where(
        (asset) =>
            !asset.isVideo &&
            !asset.isScreenshot &&
            !inStories.contains(asset.id),
      ),
      3,
    ).take(shelfLimit).toList(growable: false);
    final shownPeople = [
      for (final person in people)
        if (person.name.trim().isNotEmpty &&
            !settings.hiddenPeople.contains(person.id))
          person,
    ].take(shelfLimit).toList(growable: false);
    final shownPlaces = _shuffled(
      places.where((place) => isVisible(place.preview)),
      4,
    ).take(shelfLimit).toList(growable: false);

    final candidates = <HomeShelf>[
      if (thisDay.length > 1 || birthdays.any((entry) => entry.$1 > 0))
        StoryShelf(
          id: HomeShelfId.onThisDay,
          title: 'On this day',
          stories: thisDay,
        ),
      if (monthStories.length > 1)
        StoryShelf(
          id: HomeShelfId.months,
          title: '${monthName(today.month)} through the years',
          stories: monthStories,
        ),
      if (recentDays.isNotEmpty)
        StoryShelf(
          id: HomeShelfId.recent,
          title: 'Recent days',
          stories: recentDays,
        ),
      if (tripStories.isNotEmpty)
        StoryShelf(id: HomeShelfId.trips, title: 'Trips', stories: tripStories),
      if (rediscover.length >= 6)
        PhotoShelf(
          id: HomeShelfId.rediscover,
          title: 'Rediscover',
          photos: rediscover,
        ),
      if (shownPeople.length > 1)
        PeopleShelf(title: 'People', people: shownPeople),
      // One of these takes the last place each day; the others fill in for
      // shelves that have nothing to show.
      ..._shuffled<HomeShelf>([
        if (shownFavorites.length >= 4)
          PhotoShelf(
            id: HomeShelfId.favorites,
            title: 'Favorites',
            photos: shownFavorites.take(shelfLimit).toList(growable: false),
          ),
        if (albums.isNotEmpty) _albums(albums),
        if (shownPlaces.length > 1)
          PlaceShelf(title: 'Places', places: shownPlaces),
      ], 5),
    ].where((shelf) => !settings.hiddenShelves.contains(shelf.id));

    final byId = {for (final shelf in candidates) shelf.id: shelf};
    final shelves = <HomeShelf>[
      for (final id in shown) ?byId.remove(id),
      ...byId.values,
    ].take(maxShelves).toList(growable: false);
    return HomeFeed(stories: stories, shelves: shelves);
  }

  /// The picture to represent [assets]: a favorite or a landscape photo
  /// rather than a screenshot or a video, and not one already on Home.
  AssetSummary cover(List<AssetSummary> assets, Set<String> used) {
    int score(AssetSummary asset) {
      final ratio = asset.aspectRatio;
      return (asset.isFavorite ? 4 : 0) +
          (ratio == null ? 1 : (ratio >= 1.2 && ratio <= 2.4 ? 3 : 0)) -
          (asset.isVideo ? 5 : 0) -
          (asset.isScreenshot ? 8 : 0) -
          (used.contains(asset.id) ? 20 : 0);
    }

    final best = assets.reduce((a, b) => score(b) > score(a) ? b : a);
    used.add(best.id);
    return best;
  }

  (int, HomeStory)? _birthday(MemorySummary memory, Set<String> used) {
    final assets = visible(memory.assets);
    if (assets.isEmpty) return null;
    final date = memory.memoryAt;
    final int daysAway = max(0, dayOf(date).difference(today).inDays);
    final name = memory.personName;
    final age = memory.year == null ? 0 : date.year - memory.year!;
    final when = switch (daysAway) {
      0 => 'today',
      1 => 'tomorrow',
      _ => 'in $daysAway days',
    };
    return (
      daysAway,
      HomeStory(
        id: 'birthday-${memory.id}',
        kind: HomeStoryKind.birthday,
        overline: 'Birthday',
        title: name == null
            ? memory.title
            : age > 0 && age < 130
            ? '$name turns $age $when'
            : "$name's birthday is $when",
        subtitle: photoCount(assets.length),
        assets: assets,
        cover: cover(assets, used),
        personId: memory.personId,
        personName: name,
      ),
    );
  }

  ({List<HomeStory> best, List<HomeStory> byYear}) _onThisDay(
    List<MemorySummary> memories,
    Set<String> used,
  ) {
    final years = groupMemoriesByYear([
      for (final memory in memories)
        if (!(memory.isBirthday && memory.personName != null) &&
            memory.memoryAt.year < today.year &&
            memory.isFor(today))
          memory,
    ]);
    final scored = <(int, HomeStory)>[];
    for (final year in years) {
      final assets = visible(year.assets);
      if (assets.isEmpty) continue;
      final ago = today.year - year.year;
      final date = year.memories.first.memoryAt;
      final int score =
          min<int>(assets.length, 15) +
          3 * min<int>(assets.where((asset) => asset.isFavorite).length, 5) +
          (ago % 5 == 0 ? 6 : 0) +
          (ago == 1 ? 2 : 0);
      scored.add((
        score,
        HomeStory(
          id: 'day-${year.year}',
          kind: HomeStoryKind.onThisDay,
          overline: 'On this day',
          title: '$ago ${ago == 1 ? 'year' : 'years'} ago today',
          subtitle: '${formatLongDate(date)} · ${_countAndPlace(assets)}',
          assets: assets.reversed.toList(growable: false),
          cover: cover(assets, used),
          days: DayRange.day(date),
        ),
      ));
    }
    final best = scored.toList()
      ..sort((a, b) {
        final byScore = b.$1.compareTo(a.$1);
        return byScore != 0 ? byScore : a.$2.id.compareTo(b.$2.id);
      });
    return (
      best: [for (final (_, story) in best) story],
      byYear: [for (final (_, story) in scored) story],
    );
  }

  HomeStory? _month(
    MonthPhotos month,
    Set<String> used, {
    required String overline,
  }) {
    final assets = visible(month.photos);
    if (assets.isEmpty) return null;
    final bucket = month.bucket;
    return HomeStory(
      id: 'month-${bucket.key}',
      kind: HomeStoryKind.month,
      overline: overline,
      title: formatMonth(bucket.days.from),
      subtitle: _monthCount(month, assets.length),
      assets: assets.reversed.toList(growable: false),
      cover: cover(assets, used),
      days: bucket.days,
      pagesDays: true,
    );
  }

  /// The server's count includes photos hidden here and only the first page
  /// is loaded, so the exact number is not always known.
  String _monthCount(MonthPhotos month, int shown) {
    final loaded = month.photos.length;
    if (loaded >= month.bucket.count) return photoCount(shown);
    if (shown == loaded) return photoCount(month.bucket.count);
    return 'More than ${photoCount(shown)}';
  }

  List<HomeStory> _recentDays(
    List<AssetSummary> recent,
    bool isComplete,
    Set<String> used,
  ) {
    final assets = visible(recent);
    final groups = groupAssetsByDay(assets);
    // The oldest day may have more photos on the next page.
    if (!isComplete && groups.length > 1) groups.removeLast();
    return [
      for (final group in groups.take(12))
        () {
          final day = assets.sublist(group.start, group.start + group.count);
          final date = group.day;
          final age = today.difference(dayOf(date)).inDays;
          return HomeStory(
            id: 'recent-${dayOf(date).toIso8601String()}',
            kind: HomeStoryKind.recentDay,
            overline: 'Recent',
            title: switch (age) {
              0 => 'Today',
              1 => 'Yesterday',
              _ => formatShortDay(date, today),
            },
            subtitle: _countAndPlace(day),
            assets: day,
            cover: cover(day, used),
            days: DayRange.day(date),
          );
        }(),
    ];
  }

  HomeStory? _favorites(List<AssetSummary> favorites, Set<String> used) {
    final photos = [
      for (final asset in favorites)
        if (!asset.isVideo) asset,
    ];
    if (photos.length < 5) return null;
    final picked = _shuffled(photos, 6).take(30).toList(growable: false);
    return HomeStory(
      id: 'favorites',
      kind: HomeStoryKind.favorites,
      overline: 'Favorites',
      title: 'Some of your favorites',
      subtitle: photoCount(picked.length),
      assets: picked,
      cover: cover(picked, used),
    );
  }

  List<HomeStory> _trips(List<Trip> trips, Set<String> used) {
    final stories = <(Trip, HomeStory)>[];
    for (final trip in trips) {
      final assets = visible(trip.assets);
      if (assets.isEmpty || settings.hidesAll(trip.days)) continue;
      final from = trip.days.from;
      final to = trip.days.to;
      stories.add((
        trip,
        HomeStory(
          id: 'trip-${from.toIso8601String()}-${trip.cities.first}',
          kind: HomeStoryKind.trip,
          overline: 'Trip',
          title: trip.cities.take(2).join(' & '),
          subtitle:
              '${trip.days.dayCount} days · '
              '${from.year == to.year && from.month == to.month ? formatMonth(from) : '${formatShortDay(from, to)} – ${formatShortDay(to, today)}'}',
          assets: assets,
          cover: cover(assets, used),
          days: trip.days,
          pagesDays: true,
        ),
      ));
    }
    // The latest trip first when it is fresh, the rest in a daily order.
    final fresh = stories
        .where((entry) => today.difference(entry.$1.days.to).inDays <= 60)
        .toList();
    return [
      for (final (_, story) in fresh) story,
      ..._shuffled([
        for (final entry in stories)
          if (!fresh.contains(entry)) entry.$2,
      ], 7),
    ].take(12).toList(growable: false);
  }

  AlbumShelf _albums(List<AlbumSummary> albums) {
    final dated = albums.any((album) => album.updatedAt != null);
    final sorted = albums.toList();
    if (dated) {
      final never = DateTime.utc(0);
      sorted.sort(
        (a, b) => (b.updatedAt ?? never).compareTo(a.updatedAt ?? never),
      );
    }
    return AlbumShelf(
      title: dated ? 'Recently updated albums' : 'Albums',
      albums: [
        for (final album in sorted.take(shelfLimit))
          // An album opens in full, but Home does not lead with a cover of
          // someone who is hidden here.
          hiddenPhotoIds.contains(album.coverAssetId)
              ? AlbumSummary(
                  id: album.id,
                  name: album.name,
                  assetCount: album.assetCount,
                  updatedAt: album.updatedAt,
                )
              : album,
      ],
    );
  }

  /// `41 photos`, or `Lisbon · 41 photos` when most have one location.
  static String _countAndPlace(List<AssetSummary> assets) {
    final cities = <String, int>{};
    for (final asset in assets) {
      if (asset.city case final city?) cities[city] = (cities[city] ?? 0) + 1;
    }
    final count = photoCount(assets.length);
    if (cities.isEmpty) return count;
    final top = cities.entries.reduce((a, b) => b.value > a.value ? b : a);
    return top.value * 2 > assets.length ? '${top.key} · $count' : count;
  }
}
