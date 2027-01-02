import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/app_exception.dart';
import '../../../../core/domain/entities/asset_sort_order.dart';
import '../../../../core/domain/entities/asset_summary.dart';
import '../../../../core/domain/entities/authenticated_session.dart';
import '../../../../core/domain/entities/media_page.dart';
import '../../../../core/domain/entities/person_summary.dart';
import '../../../../core/network/network_failure.dart';
import '../../../../core/domain/repositories/media_repository.dart';
import '../../../slideshow/domain/slideshow_page_loader.dart';
import '../../domain/asset_lists.dart';
import 'library_state.dart';

class LibraryViewModel extends Cubit<LibraryState> {
  LibraryViewModel(
    this._mediaRepository,
    this._session, {
    Duration refreshInterval = const Duration(minutes: 1),
  }) : _refreshInterval = refreshInterval,
       super(const LibraryState());

  final MediaRepository _mediaRepository;
  final AuthenticatedSession _session;
  final Duration _refreshInterval;
  Timer? _refreshTimer;
  bool _isRefreshing = false;

  Future<void> loadInitial() async {
    emit(state.copyWith(status: LibraryLoadStatus.loading, clearError: true));
    final memories = _loadMemoriesEarly();

    try {
      final timeline = await _mediaRepository.fetchTimelinePage(
        _session,
        year: state.timelineYearFilter,
      );

      _emitLoaded(
        state.copyWith(
          status: LibraryLoadStatus.success,
          timeline: timeline.items,
          timelineNextPage: timeline.nextPage,
          clearTimelineNextPage: timeline.nextPage == null,
          hasLoadedTimeline: true,
          isLoadingMore: false,
          clearError: true,
        ),
      );
      _ensureRefreshPolling();
      unawaited(_preloadInitialSupportingSections(memories));
    } catch (error) {
      _emitFailure(
        state.copyWith(
          status: LibraryLoadStatus.failure,
          errorMessage: error is AppException
              ? error.message
              : 'We could not load your library right now.',
        ),
        error,
      );
    }
  }

  /// Memories start with the timeline and show as soon as they arrive: they
  /// are what Home opens on. Returns what went wrong, if anything did.
  Future<Object?> _loadMemoriesEarly() async {
    try {
      final memories = await _mediaRepository.fetchMemories(_session);
      if (!isClosed) {
        emit(state.copyWith(memories: memories, hasLoadedMemories: true));
      }
      return null;
    } catch (error) {
      return error;
    }
  }

  LibraryState _loaded(LibraryState next) {
    return next.copyWith(lastUpdatedAt: DateTime.now(), isOffline: false);
  }

  void _emitLoaded(LibraryState next) {
    if (isClosed) {
      return;
    }
    emit(_loaded(next));
  }

  void _emitFailure(LibraryState next, Object error) {
    if (isClosed) {
      return;
    }
    emit(
      next.copyWith(
        isOffline: next.isOffline || NetworkFailure.isConnectivityIssue(error),
      ),
    );
  }

  Future<void> _preloadInitialSupportingSections(
    Future<Object?> memories,
  ) async {
    Object? connectivityFailure;

    Future<T?> safely<T>(Future<T> Function() fetch) async {
      try {
        return await fetch();
      } catch (error) {
        if (NetworkFailure.isConnectivityIssue(error)) {
          connectivityFailure ??= error;
        }
        return null;
      }
    }

    // Started together so Home's shelves arrive in one round trip.
    final albumsFuture = safely(() => _mediaRepository.fetchAlbums(_session));
    final favoritesFuture = safely(
      () => _mediaRepository.fetchFavoritesPage(
        _session,
        sortOrder: state.favoritesSortOrder,
      ),
    );
    final peopleFuture = safely(() => _mediaRepository.fetchPeople(_session));
    final placesFuture = safely(() => _mediaRepository.fetchPlaces(_session));
    final nextAlbums = await albumsFuture;
    final nextFavorites = await favoritesFuture;
    final nextPeople = await peopleFuture;
    final memoriesError = await memories;
    if (memoriesError != null &&
        NetworkFailure.isConnectivityIssue(memoriesError)) {
      connectivityFailure ??= memoriesError;
    }
    final nextPlaces = await placesFuture;

    if (isClosed) {
      return;
    }

    final nextState = state.copyWith(
      albums: nextAlbums ?? state.albums,
      hasLoadedAlbums: nextAlbums != null || state.hasLoadedAlbums,
      favorites: nextFavorites?.items ?? state.favorites,
      favoritesNextPage: nextFavorites?.nextPage,
      clearFavoritesNextPage:
          nextFavorites != null && nextFavorites.nextPage == null,
      hasLoadedFavorites: nextFavorites != null || state.hasLoadedFavorites,
      people: nextPeople ?? state.people,
      hasLoadedPeople: nextPeople != null || state.hasLoadedPeople,
      places: nextPlaces ?? state.places,
      hasLoadedPlaces: nextPlaces != null || state.hasLoadedPlaces,
      hasPreloadedSections: true,
      isOffline: connectivityFailure != null,
    );

    if (nextState != state) {
      emit(nextState);
    }
  }

  Future<void> selectTab(LibraryTab tab) async {
    if (_isTabLoaded(tab)) {
      emit(
        state.copyWith(
          selectedTab: tab,
          status: LibraryLoadStatus.success,
          clearError: true,
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        selectedTab: tab,
        status: LibraryLoadStatus.loading,
        clearError: true,
      ),
    );

    try {
      switch (tab) {
        case LibraryTab.timeline:
          final timeline = await _mediaRepository.fetchTimelinePage(
            _session,
            year: state.timelineYearFilter,
          );
          _emitLoaded(
            state.copyWith(
              selectedTab: tab,
              timeline: timeline.items,
              timelineNextPage: timeline.nextPage,
              clearTimelineNextPage: timeline.nextPage == null,
              hasLoadedTimeline: true,
              status: LibraryLoadStatus.success,
              isLoadingMore: false,
              clearError: true,
            ),
          );
          _ensureRefreshPolling();
        case LibraryTab.albums:
          final albums = await _mediaRepository.fetchAlbums(_session);
          _emitLoaded(
            state.copyWith(
              selectedTab: tab,
              albums: albums,
              hasLoadedAlbums: true,
              status: LibraryLoadStatus.success,
              isLoadingMore: false,
              clearError: true,
            ),
          );
          _ensureRefreshPolling();
        case LibraryTab.people:
          final people = await _mediaRepository.fetchPeople(_session);
          _emitLoaded(
            state.copyWith(
              selectedTab: tab,
              people: people,
              hasLoadedPeople: true,
              status: LibraryLoadStatus.success,
              isLoadingMore: false,
              clearError: true,
            ),
          );
          _ensureRefreshPolling();
        case LibraryTab.favorites:
          final favorites = await _mediaRepository.fetchFavoritesPage(
            _session,
            sortOrder: state.favoritesSortOrder,
          );
          _emitLoaded(
            state.copyWith(
              selectedTab: tab,
              favorites: favorites.items,
              favoritesNextPage: favorites.nextPage,
              clearFavoritesNextPage: favorites.nextPage == null,
              hasLoadedFavorites: true,
              status: LibraryLoadStatus.success,
              isLoadingMore: false,
              clearError: true,
            ),
          );
          _ensureRefreshPolling();
        case LibraryTab.memories:
          final memories = await _mediaRepository.fetchMemories(_session);
          _emitLoaded(
            state.copyWith(
              selectedTab: tab,
              memories: memories,
              hasLoadedMemories: true,
              status: LibraryLoadStatus.success,
              isLoadingMore: false,
              clearError: true,
            ),
          );
          _ensureRefreshPolling();
        case LibraryTab.places:
          final places = await _mediaRepository.fetchPlaces(_session);
          _emitLoaded(
            state.copyWith(
              selectedTab: tab,
              places: places,
              hasLoadedPlaces: true,
              status: LibraryLoadStatus.success,
              isLoadingMore: false,
              clearError: true,
            ),
          );
          _ensureRefreshPolling();
        case LibraryTab.home:
        case LibraryTab.search:
        case LibraryTab.settings:
          // Home shows data that is already preloaded; Search and Settings
          // have their own cubits. None of them loads library data here.
          emit(
            state.copyWith(
              selectedTab: tab,
              status: LibraryLoadStatus.success,
              isLoadingMore: false,
              clearError: true,
            ),
          );
      }
    } catch (error) {
      _emitFailure(
        state.copyWith(
          selectedTab: tab,
          status: LibraryLoadStatus.failure,
          errorMessage: error is AppException
              ? error.message
              : 'We could not load this section right now.',
        ),
        error,
      );
    }
  }

  /// Fetches the next page for a running slideshow and returns only the new
  /// assets. The library state is updated as well so returning to the grid
  /// shows the same assets the slideshow just played.
  Future<SlideshowPage> fetchMoreForSlideshow() async {
    try {
      switch (state.selectedTab) {
        case LibraryTab.timeline:
          final page = state.timelineNextPage;
          if (page == null || page.isEmpty) break;
          final response = await _mediaRepository.fetchTimelinePage(
            _session,
            page: page,
            year: state.timelineYearFilter,
          );
          final fresh = _dedupeAssets(
            state.timeline,
            response,
          ).cast<AssetSummary>();
          _emitLoaded(
            state.copyWith(
              timeline: [...state.timeline, ...fresh],
              timelineNextPage: response.nextPage,
              clearTimelineNextPage: response.nextPage == null,
            ),
          );
          return SlideshowPage(items: fresh, hasMore: response.hasMore);
        case LibraryTab.favorites:
          final page = state.favoritesNextPage;
          if (page == null || page.isEmpty) break;
          final response = await _mediaRepository.fetchFavoritesPage(
            _session,
            page: page,
            sortOrder: state.favoritesSortOrder,
          );
          final fresh = _dedupeAssets(
            state.favorites,
            response,
          ).cast<AssetSummary>();
          _emitLoaded(
            state.copyWith(
              favorites: [...state.favorites, ...fresh],
              favoritesNextPage: response.nextPage,
              clearFavoritesNextPage: response.nextPage == null,
            ),
          );
          return SlideshowPage(items: fresh, hasMore: response.hasMore);
        default:
          break;
      }
    } catch (_) {
      // The slideshow falls back to wrapping when paging is unavailable.
    }
    return const SlideshowPage(items: [], hasMore: false);
  }

  Future<void> loadMore() async {
    if (state.status != LibraryLoadStatus.success || state.isLoadingMore) {
      return;
    }

    switch (state.selectedTab) {
      case LibraryTab.timeline:
        if (!state.hasMoreTimeline) {
          return;
        }
        await _appendTimelinePage(state.timelineNextPage!);
      case LibraryTab.favorites:
        if (!state.hasMoreFavorites) {
          return;
        }
        await _appendFavoritesPage(state.favoritesNextPage!);
      case LibraryTab.people:
        return;
      case LibraryTab.albums:
        return;
      case LibraryTab.memories:
        return;
      case LibraryTab.places:
        return;
      case LibraryTab.home:
      case LibraryTab.search:
      case LibraryTab.settings:
        return;
    }
  }

  Future<void> selectTimelineYear(int year) async {
    if (state.selectedTimelineYear == year &&
        state.selectedTab == LibraryTab.timeline &&
        state.hasLoadedTimeline) {
      return;
    }

    emit(
      state.copyWith(
        selectedTimelineYear: year,
        selectedTab: LibraryTab.timeline,
        status: LibraryLoadStatus.loading,
        clearError: true,
      ),
    );

    try {
      final timeline = await _mediaRepository.fetchTimelinePage(
        _session,
        year: year == LibraryState.allTimelineYears ? null : year,
      );
      _emitLoaded(
        state.copyWith(
          selectedTimelineYear: year,
          selectedTab: LibraryTab.timeline,
          timeline: timeline.items,
          timelineNextPage: timeline.nextPage,
          clearTimelineNextPage: timeline.nextPage == null,
          hasLoadedTimeline: true,
          status: LibraryLoadStatus.success,
          isLoadingMore: false,
          clearError: true,
        ),
      );
      _ensureRefreshPolling();
    } catch (error) {
      _emitFailure(
        state.copyWith(
          selectedTimelineYear: year,
          selectedTab: LibraryTab.timeline,
          status: LibraryLoadStatus.failure,
          errorMessage: error is AppException
              ? error.message
              : 'We could not load this year right now.',
        ),
        error,
      );
    }
  }

  Future<void> updateFavoritesSortOrder(AssetSortOrder sortOrder) async {
    if (state.favoritesSortOrder == sortOrder) {
      return;
    }

    emit(
      state.copyWith(
        favoritesSortOrder: sortOrder,
        selectedTab: LibraryTab.favorites,
        status: LibraryLoadStatus.loading,
        favorites: const [],
        clearFavoritesNextPage: true,
        hasLoadedFavorites: false,
        clearError: true,
      ),
    );

    try {
      final favorites = await _mediaRepository.fetchFavoritesPage(
        _session,
        sortOrder: sortOrder,
      );
      _emitLoaded(
        state.copyWith(
          favoritesSortOrder: sortOrder,
          selectedTab: LibraryTab.favorites,
          favorites: favorites.items,
          favoritesNextPage: favorites.nextPage,
          clearFavoritesNextPage: favorites.nextPage == null,
          hasLoadedFavorites: true,
          status: LibraryLoadStatus.success,
          isLoadingMore: false,
          clearError: true,
        ),
      );
      _ensureRefreshPolling();
    } catch (error) {
      _emitFailure(
        state.copyWith(
          favoritesSortOrder: sortOrder,
          selectedTab: LibraryTab.favorites,
          status: LibraryLoadStatus.failure,
          errorMessage: error is AppException
              ? error.message
              : 'We could not load this section right now.',
        ),
        error,
      );
    }
  }

  Future<void> _appendTimelinePage(String page) async {
    emit(state.copyWith(isLoadingMore: true, clearError: true));

    try {
      final response = await _mediaRepository.fetchTimelinePage(
        _session,
        page: page,
        year: state.timelineYearFilter,
      );
      emit(
        state.copyWith(
          timeline: [
            ...state.timeline,
            ..._dedupeAssets(state.timeline, response),
          ],
          timelineNextPage: response.nextPage,
          clearTimelineNextPage: response.nextPage == null,
          isLoadingMore: false,
          clearError: true,
        ),
      );
    } catch (error) {
      _emitFailure(
        state.copyWith(
          isLoadingMore: false,
          errorMessage: error is AppException
              ? error.message
              : 'We could not load more timeline photos right now.',
        ),
        error,
      );
    }
  }

  Future<void> _appendFavoritesPage(String page) async {
    emit(state.copyWith(isLoadingMore: true, clearError: true));

    try {
      final response = await _mediaRepository.fetchFavoritesPage(
        _session,
        page: page,
        sortOrder: state.favoritesSortOrder,
      );
      emit(
        state.copyWith(
          favorites: [
            ...state.favorites,
            ..._dedupeAssets(state.favorites, response),
          ],
          favoritesNextPage: response.nextPage,
          clearFavoritesNextPage: response.nextPage == null,
          isLoadingMore: false,
          clearError: true,
        ),
      );
    } catch (error) {
      _emitFailure(
        state.copyWith(
          isLoadingMore: false,
          errorMessage: error is AppException
              ? error.message
              : 'We could not load more favorite photos right now.',
        ),
        error,
      );
    }
  }

  List<dynamic> _dedupeAssets(
    List<dynamic> existing,
    MediaPage<dynamic> response,
  ) {
    final existingIds = existing.map((item) => item.id as String).toSet();
    return response.items
        .where((item) => !existingIds.contains(item.id))
        .toList(growable: false);
  }

  bool _isTabLoaded(LibraryTab tab) {
    return switch (tab) {
      LibraryTab.timeline => state.hasLoadedTimeline,
      LibraryTab.albums => state.hasLoadedAlbums,
      LibraryTab.people => state.hasLoadedPeople,
      LibraryTab.favorites => state.hasLoadedFavorites,
      LibraryTab.memories => state.hasLoadedMemories,
      LibraryTab.places => state.hasLoadedPlaces,
      LibraryTab.home || LibraryTab.search || LibraryTab.settings => true,
    };
  }

  void _ensureRefreshPolling() {
    _refreshTimer ??= Timer.periodic(_refreshInterval, (_) {
      unawaited(refreshContent());
    });
  }

  /// Manual retry entry point used by the offline banner.
  Future<void> retry() => refreshContent(force: true);

  Future<void> refreshContent({bool force = false}) async {
    if (_isRefreshing || state.isLoadingMore) {
      return;
    }
    if (!force && state.status != LibraryLoadStatus.success) {
      return;
    }

    _isRefreshing = true;
    try {
      final timelineFuture = _mediaRepository.fetchTimelinePage(
        _session,
        year: state.timelineYearFilter,
      );
      final favoritesFuture = _mediaRepository.fetchFavoritesPage(
        _session,
        sortOrder: state.favoritesSortOrder,
      );
      final albumsFuture = _mediaRepository.fetchAlbums(_session);
      final memoriesFuture = _mediaRepository.fetchMemories(_session);
      final placesFuture = _mediaRepository.fetchPlaces(_session);
      // People change rarely and take several requests, so they are only
      // read again on a retry or when they never loaded. A key without the
      // people permission must not fail the whole refresh.
      final peopleFuture = force || !state.hasLoadedPeople
          ? _mediaRepository
                .fetchPeople(_session)
                .then<List<PersonSummary>?>(
                  (people) => people,
                  onError: (Object _) => null,
                )
          : Future<List<PersonSummary>?>.value();
      // Waited on together, so a request that fails while another is still
      // in flight is caught below instead of escaping as an unhandled error.
      await Future.wait<Object?>([
        timelineFuture,
        favoritesFuture,
        albumsFuture,
        memoriesFuture,
        placesFuture,
        peopleFuture,
      ]);
      final timeline = await timelineFuture;
      final favorites = await favoritesFuture;
      final albums = await albumsFuture;
      final memories = await memoriesFuture;
      final places = await placesFuture;
      final people = await peopleFuture;

      final refreshedTimeline = mergeRefreshedFirstPage(
        existing: state.timeline,
        refreshedFirstPage: timeline.items,
      );
      final refreshedFavorites = mergeRefreshedFirstPage(
        existing: state.favorites,
        refreshedFirstPage: favorites.items,
      );

      final nextState = state.copyWith(
        timeline: refreshedTimeline,
        timelineNextPage: timeline.nextPage,
        clearTimelineNextPage: timeline.nextPage == null,
        favorites: refreshedFavorites,
        favoritesNextPage: favorites.nextPage,
        clearFavoritesNextPage: favorites.nextPage == null,
        albums: albums,
        memories: memories,
        places: places,
        people: people,
        hasLoadedPeople: people != null || state.hasLoadedPeople,
        hasLoadedTimeline: true,
        hasLoadedFavorites: true,
        hasLoadedAlbums: true,
        hasLoadedMemories: true,
        hasLoadedPlaces: true,
        hasPreloadedSections: true,
        status: LibraryLoadStatus.success,
        isOffline: false,
        clearError: true,
      );

      if (nextState != state) {
        emit(nextState.copyWith(lastUpdatedAt: DateTime.now()));
      }
    } catch (error) {
      // Keep the current surface stable on background refresh failures, but
      // let the UI know that the data on screen may be stale.
      _emitFailure(state, error);
    } finally {
      _isRefreshing = false;
    }
  }

  @override
  Future<void> close() {
    _refreshTimer?.cancel();
    return super.close();
  }
}
