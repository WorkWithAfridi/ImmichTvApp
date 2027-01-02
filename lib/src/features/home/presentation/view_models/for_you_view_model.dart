import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/domain/entities/asset_sort_order.dart';
import '../../../../core/domain/entities/asset_summary.dart';
import '../../../../core/domain/entities/authenticated_session.dart';
import '../../../../core/domain/entities/day_range.dart';
import '../../../../core/domain/entities/media_page.dart';
import '../../../../core/domain/repositories/home_feed_repository.dart';
import '../../../../core/domain/repositories/media_repository.dart';
import '../../../library/presentation/view_models/library_state.dart';
import '../../domain/home_feed.dart';
import '../../domain/home_feed_builder.dart';
import '../../domain/home_settings.dart';
import '../../domain/trip_detector.dart';
import 'for_you_state.dart';

/// Chooses what Home shows today. Memories, people, albums and places come
/// from the library; recent photos, month counts, past months and trips are
/// loaded here.
///
/// Hidden people fail closed: until their photos are known, or if they can't
/// be looked up, Home shows no photos at all.
class ForYouViewModel extends Cubit<ForYouState> {
  ForYouViewModel({
    required HomeFeedRepository feed,
    required MediaRepository media,
    required HomePreferences preferences,
    required AuthenticatedSession session,
    required LibraryState library,
    required Stream<LibraryState> libraryChanges,
    DateTime Function()? clock,
  }) : _feed = feed,
       _media = media,
       _preferences = preferences,
       _session = session,
       _library = library,
       _clock = clock ?? DateTime.now,
       super(const ForYouState()) {
    _librarySubscription = libraryChanges.listen(_onLibrary);
  }

  final HomeFeedRepository _feed;
  final MediaRepository _media;
  final HomePreferences _preferences;
  final AuthenticatedSession _session;
  final DateTime Function() _clock;
  late final StreamSubscription<LibraryState> _librarySubscription;
  LibraryState _library;

  static const _refreshInterval = Duration(minutes: 30);

  /// How long the shelves wait for everything before showing what there is.
  static const _patience = Duration(seconds: 4);
  static const _monthPageSize = 60;
  static const _tripPageSize = 200;
  static const _recentPageSize = 250;

  static const _hiddenLookupFailed =
      'Home could not check which photos to hide, so it is not showing any.';

  Timer? _ticker;
  Timer? _patienceTimer;
  HomeSettings? _settings;

  /// Photo ids per hidden person. A hidden person missing here has not been
  /// looked up yet.
  final _hiddenPhotos = <String, Set<String>>{};
  bool _lookupFailed = false;

  List<AssetSummary>? _recent;
  bool _recentIsComplete = true;
  List<AssetSummary>? _favorites;
  List<MonthPhotos> _months = const [];
  List<MonthPhotos> _archive = const [];
  List<Trip> _trips = const [];

  /// Whether the shelves may show: everything loaded, or patience ran out.
  bool _settled = false;
  DateTime? _loadedDay;
  DateTime? _loadedAt;
  int _generation = 0;

  DateTime get _today => dayOf(_clock());

  Future<void> start() async {
    _ticker ??= Timer.periodic(const Duration(minutes: 1), (_) => _onTick());
    await reload();
  }

  /// Loads everything again. What is on screen stays until it is replaced.
  Future<void> reload() async {
    final generation = ++_generation;
    bool stale() => isClosed || generation != _generation;

    if (_loadedDay != null && _loadedDay != _today) {
      // Yesterday's memories and months must not linger.
      _months = const [];
      _archive = const [];
    }
    _loadedDay = _today;
    _loadedAt = _clock();
    if (!_settled) {
      _patienceTimer?.cancel();
      _patienceTimer = Timer(_patience, () {
        _settled = true;
        _publish();
      });
    }

    try {
      _settings ??= await _preferences.load(_session.user.id);
    } catch (_) {
      if (stale()) return;
      _patienceTimer?.cancel();
      emit(
        const ForYouState(
          status: ForYouStatus.failure,
          errorMessage: 'Your Home settings could not be read on this TV.',
        ),
      );
      return;
    }
    if (stale()) return;
    await _lookUpHiddenPeople(refresh: true);
    if (stale()) return;
    _publish();

    final results = await Future.wait<Object?>([
      _quietly(() => _feed.fetchPhotos(_session, pageSize: _recentPageSize)),
      _quietly(
        () => _feed.fetchPhotos(
          _session,
          favoritesOnly: true,
          pageSize: _monthPageSize,
        ),
      ),
      _quietly(() => _feed.fetchMonths(_session)),
    ]);
    if (stale()) return;
    if (results[0] case final MediaPage<AssetSummary> page) {
      _recent = page.items;
      _recentIsComplete = !page.hasMore;
    }
    if (results[1] case final MediaPage<AssetSummary> page) {
      _favorites = page.items;
    }

    final loads = <Future<void>>[_loadTrips(stale)];
    if (results[2] case final List<MonthBucket> buckets) {
      loads.add(_loadMonths(buckets, stale));
    }
    await Future.wait(loads);
    if (stale()) return;
    _patienceTimer?.cancel();
    _settled = true;
    _publish();
    await _rememberFeaturedMonths();
  }

  HomeFeedBuilder _builder() => HomeFeedBuilder(
    today: _today,
    settings: _settings ?? const HomeSettings(),
    hiddenPhotoIds: {
      for (final person in _current.hiddenPeople) ...?_hiddenPhotos[person],
    },
  );

  Future<void> _loadMonths(
    List<MonthBucket> buckets,
    bool Function() stale,
  ) async {
    final builder = _builder();
    Future<List<MonthPhotos>> photosOf(List<MonthBucket> months) async => [
      for (final month in await Future.wait([
        for (final bucket in months)
          _quietly<MonthPhotos>(
            () async => (
              bucket: bucket,
              photos: (await _feed.fetchPhotos(
                _session,
                days: bucket.days,
                pageSize: _monthPageSize,
              )).items,
            ),
          ),
      ]))
        ?month,
    ];
    final (months, archive) = await (
      photosOf(builder.monthsThroughYears(buckets)),
      photosOf(builder.archiveMonths(buckets)),
    ).wait;
    if (stale()) return;
    _months = months;
    _archive = archive;
  }

  Future<void> _loadTrips(bool Function() stale) async {
    // Places arrive with the library's own sections.
    while (!_library.hasPreloadedSections &&
        _library.status != LibraryLoadStatus.failure) {
      final next = _libraryArrived ??= Completer<void>();
      await next.future;
      if (stale()) return;
    }
    final recent = _recent ?? const <AssetSummary>[];
    final home = homeCityOf(recent);
    final pages = await Future.wait([
      for (final place in _builder().tripPlaces(_library.places, home))
        _quietly(
          () => _feed.fetchPhotos(
            _session,
            place: place,
            pageSize: _tripPageSize,
          ),
        ),
    ]);
    if (stale()) return;
    final photos = <AssetSummary>[...recent];
    // Where a page ends, the trip around it is cut off.
    final cutOff = <DateTime>{
      if (!_recentIsComplete && recent.isNotEmpty) dayOf(recent.last.createdAt),
    };
    for (final page in pages) {
      if (page == null || page.items.isEmpty) continue;
      photos.addAll(page.items);
      if (page.hasMore) cutOff.add(dayOf(page.items.last.createdAt));
    }
    _trips = [
      for (final trip in detectTrips(
        photos,
        homeCity: home ?? homeCityOf(photos),
      ))
        if (!cutOff.any(trip.days.contains)) trip,
    ];
  }

  Completer<void>? _libraryArrived;

  static Future<T?> _quietly<T>(Future<T> Function() load) async {
    try {
      return await load();
    } catch (_) {
      // One missing shelf must not take Home down; connectivity is reported
      // by the library.
      return null;
    }
  }

  void _onLibrary(LibraryState library) {
    final before = _library;
    _library = library;
    _libraryArrived?.complete();
    _libraryArrived = null;
    if (before.memories != library.memories ||
        before.timeline != library.timeline ||
        before.favorites != library.favorites ||
        before.albums != library.albums ||
        before.people != library.people ||
        before.places != library.places ||
        before.status != library.status ||
        before.errorMessage != library.errorMessage ||
        before.hasPreloadedSections != library.hasPreloadedSections) {
      _publish();
    }
  }

  void _onTick() {
    final loadedAt = _loadedAt;
    if (_loadedDay == _today &&
        loadedAt != null &&
        _clock().difference(loadedAt) < _refreshInterval) {
      return;
    }
    unawaited(reload());
  }

  bool get _hiddenPeopleKnown =>
      _settings?.hiddenPeople.every(_hiddenPhotos.containsKey) ?? false;

  /// Finds every photo Immich recognised a hidden person in. Keeps an earlier
  /// answer when a [refresh] fails.
  Future<void> _lookUpHiddenPeople({bool refresh = false}) async {
    final hidden = _settings?.hiddenPeople ?? const <String>{};
    _hiddenPhotos.removeWhere((id, _) => !hidden.contains(id));
    _lookupFailed = false;
    for (final person in hidden) {
      if (!refresh && _hiddenPhotos.containsKey(person)) continue;
      try {
        final ids = <String>{};
        String? page;
        do {
          final result = await _media.fetchPersonAssetsPage(
            _session,
            personId: person,
            page: page,
            pageSize: 1000,
          );
          ids.addAll(result.items.map((asset) => asset.id));
          page = result.hasMore ? result.nextPage : null;
        } while (page != null && !isClosed);
        _hiddenPhotos[person] = ids;
      } catch (_) {
        if (!_hiddenPhotos.containsKey(person)) _lookupFailed = true;
      }
    }
  }

  void _publish() {
    final settings = _settings;
    if (isClosed || settings == null) return;
    final people = [
      for (final person in _library.people)
        if (person.name.trim().isNotEmpty) person,
    ];
    if (!_hiddenPeopleKnown) {
      emit(
        ForYouState(
          status: _lookupFailed ? ForYouStatus.failure : ForYouStatus.loading,
          settings: settings,
          people: people,
          errorMessage: _lookupFailed ? _hiddenLookupFailed : null,
        ),
      );
      return;
    }

    final libraryFailed = _library.status == LibraryLoadStatus.failure;
    final ready = _settled && (_library.hasPreloadedSections || libraryFailed);
    // A server without home queries answers with nothing: use the library's
    // own lists, unless they are filtered to one year.
    final ownRecent = _recent ?? const [];
    final useTimeline =
        ownRecent.isEmpty && _library.timelineYearFilter == null;
    final ownFavorites = _favorites ?? const [];
    final feed = _builder().build(
      memories: _library.memories,
      recent: useTimeline ? _library.timeline : ownRecent,
      recentIsComplete: useTimeline
          ? !_library.hasMoreTimeline
          : _recentIsComplete,
      favorites: ownFavorites.isEmpty ? _library.favorites : ownFavorites,
      months: _months,
      archive: _archive,
      trips: _trips,
      people: _library.people,
      albums: _library.albums,
      places: _library.places,
      shown: _loadedDay == _today
          ? [for (final shelf in state.feed.shelves) shelf.id]
          : const [],
    );
    emit(
      ForYouState(
        status: !ready
            ? ForYouStatus.loading
            : libraryFailed && feed.stories.isEmpty && feed.shelves.isEmpty
            ? ForYouStatus.failure
            : ForYouStatus.ready,
        // Before everything is in, only today's memories are certain to be
        // what Home opens on.
        feed: ready
            ? feed
            : HomeFeed(
                stories: [
                  for (final story in feed.stories)
                    if (story.kind == HomeStoryKind.birthday ||
                        story.kind == HomeStoryKind.onThisDay)
                      story,
                ],
              ),
        settings: settings,
        people: people,
        errorMessage: _library.errorMessage,
      ),
    );
  }

  /// Every photo in [days], a page at a time, without hidden ones.
  Future<MediaPage<AssetSummary>> loadDays(
    DayRange days,
    String? page,
    AssetSortOrder sortOrder,
  ) async {
    var next = page;
    while (true) {
      final result = await _feed.fetchPhotos(
        _session,
        days: days,
        sortOrder: sortOrder,
        page: next,
        pageSize: 120,
      );
      final items = _hiddenPeopleKnown
          ? _builder().visible(result.items)
          : const <AssetSummary>[];
      // A page whose photos are all hidden is not the end.
      if (items.isNotEmpty || !result.hasMore) {
        return MediaPage(items: items, nextPage: result.nextPage);
      }
      next = result.nextPage;
    }
  }

  Future<void> setShelfHidden(HomeShelfId shelf, bool hidden) {
    final shelves = {..._current.hiddenShelves};
    hidden ? shelves.add(shelf) : shelves.remove(shelf);
    return _update(_current.copyWith(hiddenShelves: shelves));
  }

  Future<void> setPersonHidden(String personId, bool hidden) {
    final people = {..._current.hiddenPeople};
    hidden ? people.add(personId) : people.remove(personId);
    return _update(_current.copyWith(hiddenPeople: people));
  }

  Future<void> hideDays(DayRange days) => _update(
    _current.copyWith(
      hiddenDays: [
        for (final hidden in _current.hiddenDays)
          if (!days.covers(hidden)) hidden,
        days,
      ],
    ),
  );

  Future<void> showDays(DayRange days) => _update(
    _current.copyWith(
      hiddenDays: [
        for (final hidden in _current.hiddenDays)
          if (hidden != days) hidden,
      ],
    ),
  );

  HomeSettings get _current => _settings ?? const HomeSettings();

  Future<void> _update(HomeSettings settings) async {
    if (_settings == null) return; // Never overwrite choices not yet read.
    _settings = settings;
    _publish();
    await _save();
    if (!_hiddenPeopleKnown) {
      await _lookUpHiddenPeople();
      _publish();
    }
  }

  Future<void> _save() async {
    try {
      await _preferences.save(_session.user.id, _current);
    } catch (_) {
      // The choice still applies until the app closes.
    }
  }

  /// Notes the months featured today so other days bring back others.
  Future<void> _rememberFeaturedMonths() async {
    final keys = [for (final month in _archive) month.bucket.key];
    if (keys.every((key) => _current.featuredMonths[key] == _today)) return;
    final featured = {
      ..._current.featuredMonths,
      for (final key in keys) key: _today,
    };
    // Keep about two months' worth; after that a month may return.
    final latest = featured.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    _settings = _current.copyWith(
      featuredMonths: Map.fromEntries(latest.take(180)),
    );
    await _save();
  }

  @override
  Future<void> close() {
    _ticker?.cancel();
    _patienceTimer?.cancel();
    _libraryArrived?.complete();
    _libraryArrived = null;
    unawaited(_librarySubscription.cancel());
    return super.close();
  }
}
