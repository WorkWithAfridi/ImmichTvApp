import 'package:equatable/equatable.dart';

import '../../../../core/domain/entities/asset_sort_order.dart';
import '../../../../core/domain/entities/asset_summary.dart';

enum AssetCollectionStatus { loading, success, failure }

class AssetCollectionState extends Equatable {
  const AssetCollectionState({
    this.status = AssetCollectionStatus.loading,
    this.assets = const [],
    this.nextPage,
    this.isLoadingMore = false,
    this.sortOrder = AssetSortOrder.newestFirst,
    this.errorMessage,
  });

  final AssetCollectionStatus status;
  final List<AssetSummary> assets;
  final String? nextPage;
  final bool isLoadingMore;
  final AssetSortOrder sortOrder;
  final String? errorMessage;

  bool get hasMore => nextPage != null && nextPage!.isNotEmpty;

  AssetCollectionState copyWith({
    AssetCollectionStatus? status,
    List<AssetSummary>? assets,
    String? nextPage,
    bool clearNextPage = false,
    bool? isLoadingMore,
    AssetSortOrder? sortOrder,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AssetCollectionState(
      status: status ?? this.status,
      assets: assets ?? this.assets,
      nextPage: clearNextPage ? null : nextPage ?? this.nextPage,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      sortOrder: sortOrder ?? this.sortOrder,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
    );
  }

  @override
  List<Object?> get props => [
    status,
    assets,
    nextPage,
    isLoadingMore,
    sortOrder,
    errorMessage,
  ];
}
