import 'package:flutter_test/flutter_test.dart';
import 'package:immichtv/src/core/domain/entities/asset_summary.dart';
import 'package:immichtv/src/core/domain/entities/day_range.dart';
import 'package:immichtv/src/core/domain/entities/memory_summary.dart';
import 'package:immichtv/src/core/domain/entities/person_summary.dart';
import 'package:immichtv/src/features/home/domain/home_feed.dart';
import 'package:immichtv/src/features/home/domain/home_feed_builder.dart';
import 'package:immichtv/src/features/home/domain/home_settings.dart';
import 'package:immichtv/src/features/home/domain/trip_detector.dart';

final _today = DateTime.utc(2026, 6, 15);

AssetSummary _photo(
  String id,
  DateTime date, {
  String? city,
  bool favorite = false,
  bool screenshot = false,
  double? ratio,
  String type = 'IMAGE',
}) => AssetSummary(
  id: id,
  thumbnailUrls: const [],
  displayUrls: const [],
  type: type,
  createdAt: date,
  city: city,
  isFavorite: favorite,
  isScreenshot: screenshot,
  aspectRatio: ratio,
);

List<AssetSummary> _photos(String prefix, DateTime date, int count) => [
  for (var i = 0; i < count; i++) _photo('$prefix-$i', date),
];

MemorySummary _memory(
  DateTime date, {
  DateTime? showAt,
  int count = 3,
  List<AssetSummary>? assets,
}) => MemorySummary(
  id: 'm-${date.toIso8601String()}',
  title: '${date.year}',
  subtitle: '',
  memoryAt: date,
  showAt: showAt ?? DateTime.utc(_today.year, date.month, date.day),
  hideAt: showAt ?? DateTime.utc(_today.year, date.month, date.day),
  assets: assets ?? _photos('m${date.year}${date.day}', date, count),
);

MemorySummary _birthday(String name, DateTime when, {int born = 2019}) =>
    MemorySummary(
      id: 'b-$name',
      title: "$name's birthday",
      subtitle: '',
      type: 'birthday',
      memoryAt: when,
      showAt: _today,
      hideAt: when,
      personId: 'p-$name',
      personName: name,
      year: born,
      assets: _photos('b$name', DateTime.utc(2022), 4),
    );

void main() {
  HomeFeedBuilder builder({
    HomeSettings settings = const HomeSettings(),
    Set<String> hidden = const {},
  }) => HomeFeedBuilder(
    today: _today,
    settings: settings,
    hiddenPhotoIds: hidden,
  );

  test('only memories of today count as on this day', () {
    final feed = builder().build(
      memories: [
        _memory(DateTime.utc(2021, 6, 15)),
        _memory(DateTime.utc(2020, 6, 14)),
        _memory(DateTime.utc(2019, 6, 17)),
      ],
    );
    expect(feed.stories.map((story) => story.title), ['5 years ago today']);
  });

  test('a birthday today leads and is titled by the person', () {
    final feed = builder().build(
      memories: [
        _memory(DateTime.utc(2021, 6, 15), count: 15),
        _birthday('Avery', _today),
        _birthday('Sam', _today.add(const Duration(days: 1)), born: 1990),
      ],
    );
    expect(feed.stories.first.title, 'Avery turns 7 today');
    expect(
      feed.stories.map((story) => story.title),
      isNot(contains('Sam turns 36 tomorrow')),
    );
    final shelf = feed.shelves.first as StoryShelf;
    expect(shelf.id, HomeShelfId.onThisDay);
    expect(shelf.stories.map((story) => story.title), [
      'Avery turns 7 today',
      'Sam turns 36 tomorrow',
      '5 years ago today',
    ]);
  });

  test('at most three years open Home, the best first', () {
    final feed = builder().build(
      memories: [
        for (var year = 2016; year < 2026; year++)
          _memory(DateTime.utc(year, 6, 15), count: year == 2018 ? 15 : 2),
      ],
    );
    expect(feed.stories, hasLength(3));
    expect(feed.stories.first.title, '8 years ago today');
  });

  test('without memories Home opens on the latest day', () {
    final feed = builder().build(
      recent: [
        ..._photos('new', DateTime.utc(2026, 6, 14, 9), 3),
        ..._photos('old', DateTime.utc(2026, 6, 2, 9), 2),
      ],
    );
    expect(feed.stories.single.title, 'Yesterday');
    expect(feed.stories.single.assets, hasLength(3));
  });

  test('a cut-off oldest day is left out', () {
    final feed = builder().build(
      recentIsComplete: false,
      recent: [
        ..._photos('new', DateTime.utc(2026, 6, 14), 3),
        ..._photos('old', DateTime.utc(2026, 6, 2), 2),
      ],
    );
    final shelf = feed.shelves.single as StoryShelf;
    expect(shelf.stories.map((story) => story.title), ['Yesterday']);
  });

  test('covers prefer favorites and landscape, never screenshots', () {
    final day = DateTime.utc(2026);
    final shot = _photo('shot', day, screenshot: true, ratio: 1.5);
    final video = _photo('video', day, type: 'VIDEO', ratio: 1.5);
    final tall = _photo('tall', day, ratio: .75);
    final wide = _photo('wide', day, ratio: 1.5);
    final loved = _photo('loved', day, favorite: true, ratio: .75);
    final pick = builder().cover;
    expect(pick([shot, video, tall, wide], {}).id, 'wide');
    expect(pick([shot, wide, loved], {}).id, 'loved');
    expect(pick([wide, tall], {'wide'}).id, 'tall');
  });

  test('hidden photos, dates and shelves stay off Home', () {
    final memories = [
      _memory(DateTime.utc(2021, 6, 15)),
      _memory(DateTime.utc(2020, 6, 15)),
    ];
    final byDate = builder(
      settings: HomeSettings(hiddenDays: [DayRange.year(2020)]),
    ).build(memories: memories);
    expect(byDate.stories.map((story) => story.title), ['5 years ago today']);

    final byPerson = builder(
      hidden: {for (final asset in memories.last.assets) asset.id},
    ).build(memories: memories);
    expect(byPerson.stories.map((story) => story.title), ['5 years ago today']);

    final byShelf = builder(
      settings: const HomeSettings(hiddenShelves: {HomeShelfId.onThisDay}),
    ).build(memories: memories);
    expect(byShelf.shelves, isEmpty);
  });

  test('a hidden person is not on the shelf and has no birthday', () {
    const people = [
      PersonSummary(id: 'p-Avery', name: 'Avery', thumbnailUrls: []),
      PersonSummary(id: 'x', name: '', thumbnailUrls: []),
      PersonSummary(id: 'p-Sam', name: 'Sam', thumbnailUrls: []),
      PersonSummary(id: 'p-Kim', name: 'Kim', thumbnailUrls: []),
    ];
    final feed = builder(
      settings: const HomeSettings(hiddenPeople: {'p-Avery'}),
    ).build(memories: [_birthday('Avery', _today)], people: people);
    expect(feed.stories, isEmpty);
    final shelf = feed.shelves.single as PeopleShelf;
    expect(shelf.people.map((person) => person.name), ['Sam', 'Kim']);
  });

  test('archive months stay the same all day and change once featured', () {
    final months = [
      for (var year = 2018; year < 2025; year++)
        for (final month in [1, 3, 9])
          MonthBucket(year: year, month: month, count: 40),
    ];
    final first = builder().archiveMonths(months);
    expect(first, hasLength(3));
    HomeSettings featured(DateTime day) =>
        HomeSettings(featuredMonths: {for (final m in first) m.key: day});
    expect(builder(settings: featured(_today)).archiveMonths(months), first);
    final others = builder(
      settings: featured(_today.subtract(const Duration(days: 1))),
    ).archiveMonths(months);
    expect(others.toSet().intersection(first.toSet()), isEmpty);
  });

  test('this month through the years skips thin and current months', () {
    const months = [
      MonthBucket(year: 2026, month: 6, count: 50),
      MonthBucket(year: 2025, month: 6, count: 50),
      MonthBucket(year: 2024, month: 6, count: 2),
      MonthBucket(year: 2024, month: 5, count: 50),
      MonthBucket(year: 2023, month: 6, count: 5),
    ];
    expect(builder().monthsThroughYears(months).map((m) => m.key), [
      '2025-06',
      '2023-06',
    ]);
  });

  test('a shelf that loads late goes below the ones on screen', () {
    final recent = _photos('new', DateTime.utc(2026, 6, 14), 3);
    final memories = [
      _memory(DateTime.utc(2021, 6, 15)),
      _memory(DateTime.utc(2020, 6, 15)),
    ];
    final feed = builder().build(
      memories: memories,
      recent: recent,
      shown: const [HomeShelfId.recent],
    );
    expect(feed.shelves.map((shelf) => shelf.id), [
      HomeShelfId.recent,
      HomeShelfId.onThisDay,
    ]);
  });

  test('the day mix is photos only, oldest first, each once', () {
    final shared = _photo('shared', DateTime.utc(2020, 6, 15));
    final feed = builder().build(
      memories: [
        _memory(
          DateTime.utc(2021, 6, 15),
          assets: [
            _photo('late', DateTime.utc(2021, 6, 15)),
            _photo('clip', DateTime.utc(2021, 6, 15), type: 'VIDEO'),
            shared,
          ],
        ),
        _memory(DateTime.utc(2020, 6, 15), assets: [shared]),
      ],
    );
    expect(feed.dayMix.map((asset) => asset.id), ['shared', 'late']);
  });

  group('trips', () {
    List<AssetSummary> at(String city, DateTime from, int days, int perDay) => [
      for (var d = 0; d < days; d++)
        for (var i = 0; i < perDay; i++)
          _photo(
            '$city-${from.toIso8601String()}-$d-$i',
            from.add(Duration(days: d, hours: 9, minutes: i)),
            city: city,
          ),
    ];

    test('are days in a row away from the usual city', () {
      final photos = [
        ...at('Berlin', DateTime.utc(2025, 1), 20, 1),
        ...at('Lisbon', DateTime.utc(2025, 2), 3, 4),
        ...at('Porto', DateTime.utc(2025, 2, 4), 2, 3),
        ...at('Berlin', DateTime.utc(2025, 2, 10), 5, 1),
        ...at('Hamburg', DateTime.utc(2025, 3), 1, 20),
      ];
      final home = homeCityOf(photos);
      expect(home, 'Berlin');
      final trip = detectTrips(photos, homeCity: home).single;
      expect(trip.cities, ['Lisbon', 'Porto']);
      expect(
        trip.days,
        DayRange(DateTime.utc(2025, 2), DateTime.utc(2025, 2, 5)),
      );
    });

    test('leave out a city visited all the time', () {
      final photos = [
        ...at('Berlin', DateTime.utc(2025, 1), 20, 1),
        for (var month = 2; month < 9; month++)
          ...at('Potsdam', DateTime.utc(2025, month), 2, 5),
      ];
      expect(detectTrips(photos, homeCity: 'Berlin'), isEmpty);
    });
  });

  test('settings survive being stored', () {
    final settings = HomeSettings(
      hiddenShelves: const {HomeShelfId.trips},
      hiddenPeople: const {'a', 'b'},
      hiddenDays: [DayRange.month(2020, 2)],
      featuredMonths: {'2019-04': _today},
    );
    expect(HomeSettings.fromJson(settings.toJson()), settings);
    expect(HomeSettings.fromJson(const {}), const HomeSettings());
  });
}
