import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/domain/entities/asset_sort_order.dart';
import '../../../../core/domain/entities/authenticated_session.dart';
import '../../../../core/domain/repositories/media_repository.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../slideshow/domain/slideshow_page_loader.dart';
import '../../domain/asset_collection_source.dart';
import '../../domain/asset_lists.dart';
import 'asset_collection_state.dart';

/// Pages, sorts and refreshes the photos of one album, person, place or
/// memory year. One instance backs one collection screen.
class AssetCollectionViewModel extends Cubit<AssetCollectionState> {
  AssetCollectionViewModel({
    required MediaRepository repository,
    required AuthenticatedSession session,
    required this.source,
    Duration refreshInterval = const Duration(minutes: 1),
  }) : _repository = repository,
       _session = session,
       _refreshInterval = refreshInterval,
       super(const AssetCollectionState());

  final MediaRepository _repository;
  final AuthenticatedSession _session;
  final Duration _refreshInterval;
  final AssetCollectionSource source;
  Timer? _refreshTimer;

  /// Bumped on every reload so late responses for an older sort are dropped.
  int _generation = 0;

  Future<void> load() async {
    final generation = ++_generation;
    emit(
      state.copyWith(
        status: AssetCollectionStatus.loading,
        assets: const [],
        clearNextPage: true,
        isLoadingMore: false,
        clearError: true,
      ),
    );
    try {
      final page = await source.fetch(
        _repository,
        _session,
        sortOrder: state.sortOrder,
      );
      if (isClosed || generation != _generation) return;
      emit(
        state.copyWith(
          status: AssetCollectionStatus.success,
          assets: List.unmodifiable(page.items),
          nextPage: page.nextPage,
          clearNextPage: page.nextPage == null,
        ),
      );
      _startPolling();
    } catch (error) {
      if (isClosed || generation != _generation) return;
      emit(
        state.copyWith(
          status: AssetCollectionStatus.failure,
          errorMessage: _message(error, 'We could not load these photos.'),
        ),
      );
    }
  }

  Future<void> setSortOrder(AssetSortOrder sortOrder) async {
    if (!source.supportsSort || sortOrder == state.sortOrder) return;
    emit(state.copyWith(sortOrder: sortOrder));
    await load();
  }

  Future<void> loadMore() async {
    await _appendNextPage();
  }

  /// Next page for a running slideshow: only the assets it has not seen.
  Future<SlideshowPage> fetchMoreForSlideshow() async {
    final before = state.assets.length;
    await _appendNextPage();
    final fresh = state.assets.skip(before).toList(growable: false);
    return SlideshowPage(items: fresh, hasMore: state.hasMore);
  }

  Future<void> _appendNextPage() async {
    final page = state.nextPage;
    if (state.status != AssetCollectionStatus.success ||
        state.isLoadingMore ||
        page == null ||
        page.isEmpty) {
      return;
    }
    final generation = _generation;
    emit(state.copyWith(isLoadingMore: true, clearError: true));
    try {
      final response = await source.fetch(
        _repository,
        _session,
        page: page,
        sortOrder: state.sortOrder,
      );
      if (isClosed || generation != _generation) return;
      emit(
        state.copyWith(
          assets: List.unmodifiable([
            ...state.assets,
            ...newAssets(state.assets, response.items),
          ]),
          nextPage: response.nextPage,
          clearNextPage: response.nextPage == null,
          isLoadingMore: false,
        ),
      );
    } catch (error) {
      if (isClosed || generation != _generation) return;
      emit(
        state.copyWith(
          isLoadingMore: false,
          errorMessage: _message(error, 'We could not load more photos.'),
        ),
      );
    }
  }

  /// Re-reads the first page in the background and merges it in place, so
  /// focus and scroll position survive a refresh.
  Future<void> refresh() async {
    if (state.status != AssetCollectionStatus.success || state.isLoadingMore) {
      return;
    }
    final generation = _generation;
    try {
      final page = await source.fetch(
        _repository,
        _session,
        sortOrder: state.sortOrder,
      );
      if (isClosed || generation != _generation) return;
      final merged = mergeRefreshedFirstPage(
        existing: state.assets,
        refreshedFirstPage: page.items,
      );
      if (identical(merged, state.assets)) return;
      emit(state.copyWith(assets: merged));
    } catch (_) {
      // Keep what is on screen; the library shell reports connectivity.
    }
  }

  void _startPolling() {
    if (!source.refreshes) return;
    _refreshTimer ??= Timer.periodic(_refreshInterval, (_) => refresh());
  }

  static String _message(Object error, String fallback) =>
      error is AppException ? error.message : fallback;

  @override
  Future<void> close() {
    _refreshTimer?.cancel();
    return super.close();
  }
}
