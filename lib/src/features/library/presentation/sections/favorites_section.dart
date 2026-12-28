import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/design_system/components/zora_status_view.dart';
import '../../../../core/domain/entities/authenticated_session.dart';
import '../../../slideshow/presentation/start_slideshow.dart';
import '../collection/asset_collection_screen.dart';
import '../view_models/library_state.dart';
import '../view_models/library_view_model.dart';
import '../widgets/asset_grid.dart';
import '../widgets/library_section.dart';

class FavoritesSection extends StatelessWidget {
  const FavoritesSection({super.key, required this.session});

  final AuthenticatedSession session;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LibraryViewModel, LibraryState>(
      buildWhen: (a, b) =>
          a.status != b.status ||
          a.favorites != b.favorites ||
          a.favoritesNextPage != b.favoritesNextPage ||
          a.isLoadingMore != b.isLoadingMore ||
          a.favoritesSortOrder != b.favoritesSortOrder ||
          a.errorMessage != b.errorMessage,
      builder: (context, state) {
        final viewModel = context.read<LibraryViewModel>();
        return LibrarySection(
          title: 'Favorites',
          actions: SectionActions(
            sort: SortChips(
              value: state.favoritesSortOrder,
              onChanged: viewModel.updateFavoritesSortOrder,
            ),
            onSlideshow: state.favorites.any((a) => !a.isVideo)
                ? () => startSlideshow(
                    context,
                    assets: state.favorites,
                    session: session,
                    pageLoader: viewModel.fetchMoreForSlideshow,
                    hasMore: state.hasMoreFavorites,
                  )
                : null,
          ),
          body: librarySectionBody(
            loading: state.status == LibraryLoadStatus.loading,
            failed: state.status == LibraryLoadStatus.failure,
            isEmpty: state.favorites.isEmpty,
            errorMessage: state.errorMessage,
            onRetry: viewModel.retry,
            empty: const ZoraStatusView(
              kind: ZoraStatusKind.empty,
              title: 'No favorites yet',
              message: 'Photos you mark as favorite in Immich appear here.',
            ),
            content: () => AssetGrid(
              session: session,
              assets: state.favorites,
              storageKey: 'favorites-${state.favoritesSortOrder.name}',
              hasMore: state.hasMoreFavorites,
              isLoadingMore: state.isLoadingMore,
              onLoadMore: viewModel.loadMore,
              slideshowPageLoader: viewModel.fetchMoreForSlideshow,
            ),
          ),
        );
      },
    );
  }
}
