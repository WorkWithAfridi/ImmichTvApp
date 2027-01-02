import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:immichtv/src/core/domain/entities/asset_sort_order.dart';
import 'package:immichtv/src/core/domain/entities/asset_summary.dart';
import 'package:immichtv/src/core/domain/entities/authenticated_session.dart';
import 'package:immichtv/src/core/domain/entities/day_range.dart';
import 'package:immichtv/src/core/domain/entities/media_page.dart';
import 'package:immichtv/src/core/domain/entities/memory_summary.dart';
import 'package:immichtv/src/core/domain/entities/person_summary.dart';
import 'package:immichtv/src/core/domain/entities/place_summary.dart';
import 'package:immichtv/src/core/domain/repositories/home_feed_repository.dart';
import 'package:immichtv/src/features/home/domain/home_settings.dart';
import 'package:immichtv/src/features/home/presentation/view_models/for_you_state.dart';
import 'package:immichtv/src/features/home/presentation/view_models/for_you_view_model.dart';
import 'package:immichtv/src/features/library/presentation/view_models/library_state.dart';
import 'package:immichtv/src/features/mock/data/mock_media_repository.dart';

import '../../../../../support/tv_harness.dart';

void main() {
  const avery = PersonSummary(id: 'avery', name: 'Avery', thumbnailUrls: []);
  final library = LibraryState(
    status: LibraryLoadStatus.success,
    hasPreloadedSections: true,
    people: const [avery],
    memories: [_memory(2021), _memory(2020), _memory(2019, day: 16)],
  );

  late _Feed feed;
  late _Media media;
  late StreamController<LibraryState> changes;
  late DateTime now;

  setUp(() {
    feed = _Feed();
    media = _Media();
    changes = StreamController.broadcast(sync: true);
    now = DateTime(2026, 6, 15, 23, 50);
  });

  ForYouViewModel create({LibraryState? state, HomePreferences? preferences}) =>
      ForYouViewModel(
        feed: feed,
        media: media,
        preferences: preferences ?? InMemoryHomePreferences(),
        session: demoSession(),
        library: state ?? library,
        libraryChanges: changes.stream,
        clock: () => now,
      );

  Set<String> shownIds(ForYouViewModel viewModel) => {
    for (final story in viewModel.state.feed.stories)
      for (final asset in story.assets) asset.id,
  };

  InMemoryHomePreferences hiding(Set<String> people) =>
      InMemoryHomePreferences({'demo': HomeSettings(hiddenPeople: people)});

  testWidgets('shows today\'s memories before the rest has loaded', (
    tester,
  ) async {
    feed.hold = Completer<void>();
    final viewModel = create()..start();
    await tester.pump();
    expect(viewModel.state.status, ForYouStatus.loading);
    expect(viewModel.state.feed.stories, hasLength(2));
    expect(viewModel.state.feed.shelves, isEmpty);

    // A server that never answers does not hold the shelves back for long.
    await tester.pump(const Duration(seconds: 5));
    expect(viewModel.state.status, ForYouStatus.ready);
    expect(viewModel.state.feed.shelves, isNotEmpty);
    await viewModel.close();
  });

  test('hidden people\'s photos never show, not even while looking', () async {
    media.hold = Completer<void>();
    media.personPhotos = ['m2021'];
    final viewModel = create(preferences: hiding({'avery'}));
    final seen = <String>{};
    viewModel.stream.listen((_) => seen.addAll(shownIds(viewModel)));
    final started = viewModel.start();
    await pumpEventQueue();
    expect(viewModel.state.isEmpty, isTrue);

    media.hold!.complete();
    await started;
    await pumpEventQueue();
    expect(shownIds(viewModel), {'m2020'});
    expect(seen, isNot(contains('m2021')));
    await viewModel.close();
  });

  test('shows no photos when hidden people cannot be looked up', () async {
    media.fails = true;
    final viewModel = create(preferences: hiding({'avery'}));
    await viewModel.start();
    expect(viewModel.state.status, ForYouStatus.failure);
    expect(viewModel.state.isEmpty, isTrue);

    media.fails = false;
    await viewModel.reload();
    expect(viewModel.state.status, ForYouStatus.ready);
    await viewModel.close();
  });

  test('showing a person again brings their photos back at once', () async {
    media.personPhotos = ['m2021'];
    final viewModel = create();
    await viewModel.start();
    expect(shownIds(viewModel), {'m2020', 'm2021'});

    await viewModel.setPersonHidden('avery', true);
    expect(shownIds(viewModel), {'m2020'});
    await viewModel.setPersonHidden('avery', false);
    expect(shownIds(viewModel), {'m2020', 'm2021'});
    await viewModel.close();
  });

  test('unreadable settings show nothing and are never overwritten', () async {
    final preferences = _BrokenPreferences();
    final viewModel = create(preferences: preferences);
    await viewModel.start();
    expect(viewModel.state.status, ForYouStatus.failure);
    expect(viewModel.state.isEmpty, isTrue);
    await viewModel.setShelfHidden(HomeShelfId.people, true);
    expect(preferences.saves, 0);
    await viewModel.close();
  });

  testWidgets('turns to the new day after midnight', (tester) async {
    final viewModel = create()..start();
    await tester.pump();
    expect(viewModel.state.feed.stories.map((story) => story.title), [
      '5 years ago today',
      '6 years ago today',
    ]);
    now = DateTime(2026, 6, 16, 0, 1);
    await tester.pump(const Duration(minutes: 1));
    expect(viewModel.state.feed.stories.map((story) => story.title), [
      '7 years ago today',
    ]);
    await viewModel.close();
  });

  test('hiding a date applies and is stored', () async {
    final preferences = InMemoryHomePreferences();
    final viewModel = create(preferences: preferences);
    await viewModel.start();
    await viewModel.hideDays(DayRange.day(DateTime.utc(2020, 6, 15)));
    await viewModel.hideDays(DayRange.year(2020));
    expect(shownIds(viewModel), {'m2021'});
    // The year covers the day.
    expect((await preferences.load('demo')).hiddenDays, [DayRange.year(2020)]);
    await viewModel.showDays(DayRange.year(2020));
    expect(shownIds(viewModel), {'m2020', 'm2021'});
    await viewModel.close();
  });

  test('a failed query costs its shelf, not the page', () async {
    feed.fails = true;
    final viewModel = create();
    await viewModel.start();
    expect(viewModel.state.status, ForYouStatus.ready);
    expect(viewModel.state.feed.stories, isNotEmpty);
    await viewModel.close();
  });

  test('a page with only hidden photos is skipped, not the end', () async {
    media.personPhotos = ['one'];
    feed.pages = [
      MediaPage(items: [_photo('one', 2020)], nextPage: '2'),
      MediaPage(items: [_photo('two', 2020)]),
    ];
    final viewModel = create(preferences: hiding({'avery'}));
    await viewModel.start();
    final page = await viewModel.loadDays(
      DayRange.year(2020),
      null,
      AssetSortOrder.newestFirst,
    );
    expect(page.items.single.id, 'two');
    expect(page.hasMore, isFalse);
    await viewModel.close();
  });
}

AssetSummary _photo(String id, int year, {int day = 15}) => AssetSummary(
  id: id,
  thumbnailUrls: const [],
  displayUrls: const [],
  type: 'IMAGE',
  createdAt: DateTime.utc(year, 6, day),
);

MemorySummary _memory(int year, {int day = 15}) => MemorySummary(
  id: '$year',
  title: '$year',
  subtitle: '',
  memoryAt: DateTime.utc(year, 6, day),
  showAt: DateTime.utc(2026, 6, day),
  hideAt: DateTime.utc(2026, 6, day, 23, 59),
  assets: [_photo('m$year', year, day: day)],
);

class _Feed implements HomeFeedRepository {
  Completer<void>? hold;
  bool fails = false;
  List<MediaPage<AssetSummary>>? pages;

  @override
  Future<List<MonthBucket>> fetchMonths(AuthenticatedSession session) async {
    await hold?.future;
    if (fails) throw StateError('offline');
    return const [];
  }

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
    await hold?.future;
    if (fails) throw StateError('offline');
    if (days == null) return const MediaPage(items: []);
    return pages?[int.parse(page ?? '1') - 1] ?? const MediaPage(items: []);
  }
}

class _Media extends MockMediaRepository {
  Completer<void>? hold;
  bool fails = false;
  List<String> personPhotos = const [];

  @override
  Future<MediaPage<AssetSummary>> fetchPersonAssetsPage(
    AuthenticatedSession session, {
    required String personId,
    AssetSortOrder sortOrder = AssetSortOrder.newestFirst,
    String? page,
    int pageSize = 120,
  }) async {
    await hold?.future;
    if (fails) throw StateError('offline');
    return MediaPage(items: [for (final id in personPhotos) _photo(id, 2020)]);
  }
}

class _BrokenPreferences implements HomePreferences {
  int saves = 0;

  @override
  Future<HomeSettings> load(String userId) => throw const FormatException();

  @override
  Future<void> save(String userId, HomeSettings settings) async => saves++;
}
