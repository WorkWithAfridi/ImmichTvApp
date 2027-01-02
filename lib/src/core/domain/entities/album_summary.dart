import 'package:equatable/equatable.dart';

class AlbumSummary extends Equatable {
  const AlbumSummary({
    required this.id,
    required this.name,
    required this.assetCount,
    this.coverUrls = const [],
    this.coverRequiresAuth = true,
    this.coverAssetId,
    this.updatedAt,
  });

  final String id;
  final String name;
  final int assetCount;

  /// Thumbnail of the album's cover photo; empty when it has none.
  final List<String> coverUrls;
  final bool coverRequiresAuth;
  final String? coverAssetId;

  /// When its photos last changed.
  final DateTime? updatedAt;

  @override
  List<Object?> get props => [
    id,
    name,
    assetCount,
    coverUrls,
    coverRequiresAuth,
    coverAssetId,
    updatedAt,
  ];
}
