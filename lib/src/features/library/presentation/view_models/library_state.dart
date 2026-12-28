import 'package:equatable/equatable.dart';

import '../../../../core/domain/entities/album_summary.dart';
import '../../../../core/domain/entities/asset_sort_order.dart';
import '../../../../core/domain/entities/asset_summary.dart';
import '../../../../core/domain/entities/memory_summary.dart';
import '../../../../core/domain/entities/person_summary.dart';
import '../../../../core/domain/entities/place_summary.dart';

enum LibraryTab {
  home,
  timeline,
  albums,
  people,
  favorites,
  memories,
  places,
  search,
  settings,
}

enum LibraryLoadStatus { idle, loading, success, failure }

class LibraryState extends Equatable {
  const LibraryState({
    this.selectedTab = LibraryTab.home,
    this.selectedTimelineYear = allTimelineYears,
    this.favoritesSortOrder = AssetSortOrder.newestFirst,
    this.status = LibraryLoadStatus.idle,
    this.timeline = const [],
    this.albums = const [],
    this.people = const [],
    this.favorites = const [],
    this.memories = const [],
    this.places = const [],
    this.hasLoadedTimeline = false,
    this.hasLoadedAlbums = false,
    this.hasLoadedPeople = false,
    this.hasLoadedFavorites = false,
    this.hasLoadedMemories = false,
    this.hasLoadedPlaces = false,
    this.hasPreloadedSections = false,
    this.timelineNextPage,
    this.favoritesNextPage,
    this.isLoadingMore = false,
    this.errorMessage,
    this.isOffline = false,
    this.lastUpdatedAt,
  });

  /// [selectedTimelineYear] value that shows every year.
  static const allTimelineYears = 0;

  final LibraryTab selectedTab;

  /// A calendar year, or [allTimelineYears].
  final int selectedTimelineYear;

  /// The year to request from the server; null means every year.
  int? get timelineYearFilter =>
      selectedTimelineYear == allTimelineYears ? null : selectedTimelineYear;
  final AssetSortOrder favoritesSortOrder;
  final LibraryLoadStatus status;
  final List<AssetSummary> timeline;
  final List<AlbumSummary> albums;
  final List<PersonSummary> people;
  final List<AssetSummary> favorites;
  final List<MemorySummary> memories;
  final List<PlaceSummary> places;
  final bool hasLoadedTimeline;
  final bool hasLoadedAlbums;
  final bool hasLoadedPeople;
  final bool hasLoadedFavorites;
  final bool hasLoadedMemories;
  final bool hasLoadedPlaces;

  /// Whether the first fetch of albums, favorites, people, memories and
  /// places has finished (each may still have failed). Home waits for it so
  /// its shelves appear together instead of shifting as each one arrives.
  final bool hasPreloadedSections;
  final String? timelineNextPage;
  final String? favoritesNextPage;
  final bool isLoadingMore;
  final String? errorMessage;
  final bool isOffline;
  final DateTime? lastUpdatedAt;

  bool get isLoading => status == LibraryLoadStatus.loading;

  bool get hasMoreTimeline =>
      timelineNextPage != null && timelineNextPage!.isNotEmpty;

  bool get hasMoreFavorites =>
      favoritesNextPage != null && favoritesNextPage!.isNotEmpty;

  bool get hasMoreForSelectedTab {
    return switch (selectedTab) {
      LibraryTab.timeline => hasMoreTimeline,
      LibraryTab.people => false,
      LibraryTab.favorites => hasMoreFavorites,
      LibraryTab.memories => false,
      LibraryTab.places => false,
      LibraryTab.albums => false,
      LibraryTab.home || LibraryTab.search || LibraryTab.settings => false,
    };
  }

  List<Object> get activeItems {
    return switch (selectedTab) {
      LibraryTab.timeline => timeline,
      LibraryTab.albums => albums,
      LibraryTab.people => people,
      LibraryTab.favorites => favorites,
      LibraryTab.memories => memories,
      LibraryTab.places => places,
      LibraryTab.home ||
      LibraryTab.search ||
      LibraryTab.settings => const <Object>[],
    };
  }

  LibraryState copyWith({
    LibraryTab? selectedTab,
    int? selectedTimelineYear,
    AssetSortOrder? favoritesSortOrder,
    LibraryLoadStatus? status,
    List<AssetSummary>? timeline,
    List<AlbumSummary>? albums,
    List<PersonSummary>? people,
    List<AssetSummary>? favorites,
    List<MemorySummary>? memories,
    List<PlaceSummary>? places,
    bool? hasLoadedTimeline,
    bool? hasLoadedAlbums,
    bool? hasLoadedPeople,
    bool? hasLoadedFavorites,
    bool? hasLoadedMemories,
    bool? hasLoadedPlaces,
    bool? hasPreloadedSections,
    String? timelineNextPage,
    String? favoritesNextPage,
    bool? isLoadingMore,
    String? errorMessage,
    bool? isOffline,
    DateTime? lastUpdatedAt,
    bool clearError = false,
    bool clearTimelineNextPage = false,
    bool clearFavoritesNextPage = false,
  }) {
    return LibraryState(
      selectedTab: selectedTab ?? this.selectedTab,
      selectedTimelineYear: selectedTimelineYear ?? this.selectedTimelineYear,
      favoritesSortOrder: favoritesSortOrder ?? this.favoritesSortOrder,
      status: status ?? this.status,
      timeline: timeline ?? this.timeline,
      albums: albums ?? this.albums,
      people: people ?? this.people,
      favorites: favorites ?? this.favorites,
      memories: memories ?? this.memories,
      places: places ?? this.places,
      hasLoadedTimeline: hasLoadedTimeline ?? this.hasLoadedTimeline,
      hasLoadedAlbums: hasLoadedAlbums ?? this.hasLoadedAlbums,
      hasLoadedPeople: hasLoadedPeople ?? this.hasLoadedPeople,
      hasLoadedFavorites: hasLoadedFavorites ?? this.hasLoadedFavorites,
      hasLoadedMemories: hasLoadedMemories ?? this.hasLoadedMemories,
      hasLoadedPlaces: hasLoadedPlaces ?? this.hasLoadedPlaces,
      hasPreloadedSections: hasPreloadedSections ?? this.hasPreloadedSections,
      timelineNextPage: clearTimelineNextPage
          ? null
          : (timelineNextPage ?? this.timelineNextPage),
      favoritesNextPage: clearFavoritesNextPage
          ? null
          : (favoritesNextPage ?? this.favoritesNextPage),
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      isOffline: isOffline ?? this.isOffline,
      lastUpdatedAt: lastUpdatedAt ?? this.lastUpdatedAt,
    );
  }

  @override
  List<Object?> get props => [
    selectedTab,
    selectedTimelineYear,
    favoritesSortOrder,
    status,
    timeline,
    albums,
    people,
    favorites,
    memories,
    places,
    hasLoadedTimeline,
    hasLoadedAlbums,
    hasLoadedPeople,
    hasLoadedFavorites,
    hasLoadedMemories,
    hasLoadedPlaces,
    hasPreloadedSections,
    timelineNextPage,
    favoritesNextPage,
    isLoadingMore,
    errorMessage,
    isOffline,
    lastUpdatedAt,
  ];
}
