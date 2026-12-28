import '../../../slideshow/domain/slideshow_page_loader.dart';
import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/domain/entities/asset_summary.dart';
import '../../../../core/domain/entities/authenticated_session.dart';
import '../../../../core/domain/entities/server_capabilities.dart';
import '../../../../core/domain/repositories/search_repository.dart';
import '../../../../core/domain/repositories/voice_input.dart';
import '../../../../core/errors/app_exception.dart';

enum SearchStatus { idle, loading, success, failure }

class SearchState extends Equatable {
  const SearchState({
    required this.mode,
    required this.smartSearchAvailable,
    this.query = '',
    this.status = SearchStatus.idle,
    this.results = const [],
    this.nextPage,
    this.isLoadingMore = false,
    this.recentQueries = const [],
    this.voiceAvailable = false,
    this.errorMessage,
  });

  /// The query the results belong to.
  final String query;
  final AssetSearchMode mode;
  final bool smartSearchAvailable;
  final SearchStatus status;
  final List<AssetSummary> results;
  final String? nextPage;
  final bool isLoadingMore;

  /// Most recent first, for this session.
  final List<String> recentQueries;

  /// The device has a speech recognizer, so the mic button shows.
  final bool voiceAvailable;
  final String? errorMessage;

  bool get hasMore => nextPage != null && nextPage!.isNotEmpty;

  SearchState copyWith({
    String? query,
    AssetSearchMode? mode,
    SearchStatus? status,
    List<AssetSummary>? results,
    String? Function()? nextPage,
    bool? isLoadingMore,
    List<String>? recentQueries,
    bool? voiceAvailable,
    String? Function()? errorMessage,
  }) {
    return SearchState(
      query: query ?? this.query,
      mode: mode ?? this.mode,
      smartSearchAvailable: smartSearchAvailable,
      status: status ?? this.status,
      results: results ?? this.results,
      nextPage: nextPage != null ? nextPage() : this.nextPage,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      recentQueries: recentQueries ?? this.recentQueries,
      voiceAvailable: voiceAvailable ?? this.voiceAvailable,
      errorMessage: errorMessage != null ? errorMessage() : this.errorMessage,
    );
  }

  @override
  List<Object?> get props => [
    query,
    mode,
    smartSearchAvailable,
    status,
    results,
    nextPage,
    isLoadingMore,
    recentQueries,
    voiceAvailable,
    errorMessage,
  ];
}

/// Library search. Results update as the user types (after a short pause),
/// and a stale response never replaces a newer query's results.
class SearchViewModel extends Cubit<SearchState> {
  SearchViewModel(
    this._repository,
    this._session, {
    Duration? debounce,
    VoiceInput voiceInput = const UnavailableVoiceInput(),
  }) : _debounce = debounce ?? const Duration(milliseconds: 650),
       _voiceInput = voiceInput,
       super(_initialState(_session));

  final SearchRepository _repository;
  final AuthenticatedSession _session;
  final Duration _debounce;
  final VoiceInput _voiceInput;
  Timer? _timer;
  int _generation = 0;
  bool _listening = false;

  static const voicePrompt = 'Describe the photos you want to find';

  static const maxRecentQueries = 6;
  static const _pageSize = 60;

  static SearchState _initialState(AuthenticatedSession session) {
    final smart = session.capabilities.supports(ServerFeature.smartSearch);
    return SearchState(
      mode: smart ? AssetSearchMode.smart : AssetSearchMode.fileName,
      smartSearchAvailable: smart,
    );
  }

  /// Asks the device once whether it can recognise speech.
  Future<void> checkVoice() async {
    final available = await _voiceInput.isAvailable();
    if (!isClosed) emit(state.copyWith(voiceAvailable: available));
  }

  /// Listens through the platform recognizer and searches for what was
  /// heard. Returns the recognised text, or null when nothing was heard,
  /// voice is unavailable or a recognizer is already open.
  Future<String?> searchByVoice() async {
    if (!state.voiceAvailable || _listening) return null;
    _listening = true;
    try {
      final text = (await _voiceInput.listen(prompt: voicePrompt))?.trim();
      if (text == null || text.isEmpty || isClosed) return null;
      unawaited(search(text));
      return text;
    } finally {
      _listening = false;
    }
  }

  /// Called on every edit: searches once typing pauses.
  void queryChanged(String text) {
    _timer?.cancel();
    if (text.trim().isEmpty) {
      _generation++;
      emit(
        state.copyWith(
          query: '',
          status: SearchStatus.idle,
          results: const [],
          nextPage: () => null,
          isLoadingMore: false,
          errorMessage: () => null,
        ),
      );
      return;
    }
    _timer = Timer(_debounce, () => unawaited(search(text)));
  }

  /// Searches now (the keyboard's Search key, a suggestion, a retry).
  Future<void> search(String text) async {
    _timer?.cancel();
    final query = text.trim();
    if (query.isEmpty) return;
    final generation = ++_generation;
    emit(
      state.copyWith(
        query: query,
        status: SearchStatus.loading,
        results: const [],
        nextPage: () => null,
        isLoadingMore: false,
        errorMessage: () => null,
      ),
    );
    try {
      final page = await _repository.searchAssets(
        _session,
        query: query,
        mode: state.mode,
        pageSize: _pageSize,
      );
      if (isClosed || generation != _generation) return;
      emit(
        state.copyWith(
          status: SearchStatus.success,
          results: page.items,
          nextPage: () => page.nextPage,
          recentQueries: _remember(query),
        ),
      );
    } catch (error) {
      if (isClosed || generation != _generation) return;
      emit(
        state.copyWith(
          status: SearchStatus.failure,
          errorMessage: () => _messageFor(error),
        ),
      );
    }
  }

  /// Loads the next page for a running slideshow and returns just its items.
  Future<SlideshowPage> fetchMoreForSlideshow() async {
    final before = state.results.length;
    await loadMore();
    return SlideshowPage(
      items: state.results.skip(before).toList(growable: false),
      hasMore: state.hasMore,
    );
  }

  Future<void> loadMore() async {
    if (!state.hasMore || state.isLoadingMore) return;
    final generation = _generation;
    emit(state.copyWith(isLoadingMore: true));
    try {
      final page = await _repository.searchAssets(
        _session,
        query: state.query,
        mode: state.mode,
        page: state.nextPage,
        pageSize: _pageSize,
      );
      if (isClosed || generation != _generation) return;
      emit(
        state.copyWith(
          results: [...state.results, ...page.items],
          nextPage: () => page.nextPage,
          isLoadingMore: false,
        ),
      );
    } catch (_) {
      if (isClosed || generation != _generation) return;
      emit(state.copyWith(isLoadingMore: false));
    }
  }

  /// Switches between smart and file-name search and reruns the query.
  void setMode(AssetSearchMode mode) {
    if (mode == state.mode) return;
    if (mode == AssetSearchMode.smart && !state.smartSearchAvailable) return;
    emit(state.copyWith(mode: mode));
    if (state.query.isNotEmpty) unawaited(search(state.query));
  }

  void clearRecent() => emit(state.copyWith(recentQueries: const []));

  List<String> _remember(String query) {
    final lower = query.toLowerCase();
    return [
      query,
      ...state.recentQueries.where((q) => q.toLowerCase() != lower),
    ].take(maxRecentQueries).toList(growable: false);
  }

  static String _messageFor(Object error) => error is AppException
      ? error.message
      : 'Search did not respond. Check the connection and try again.';

  @override
  Future<void> close() {
    _timer?.cancel();
    return super.close();
  }
}
