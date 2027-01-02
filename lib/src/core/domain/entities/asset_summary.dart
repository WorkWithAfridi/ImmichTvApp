import 'package:equatable/equatable.dart';

class AssetSummary extends Equatable {
  const AssetSummary({
    required this.id,
    required this.thumbnailUrls,
    required this.displayUrls,
    required this.type,
    required this.createdAt,
    this.requiresAuth = true,
    this.hlsUrl,
    this.city,
    this.state,
    this.country,
    this.isFavorite = false,
    this.isScreenshot = false,
    this.aspectRatio,
  });

  final String id;
  final List<String> thumbnailUrls;
  final List<String> displayUrls;
  final String type;
  final DateTime createdAt;
  final bool requiresAuth;

  /// Alpha Immich HLS playlist URL for videos. Present only when the connected
  /// server supports adaptive streaming; the viewer falls back to the regular
  /// playback URLs if it fails.
  final String? hlsUrl;

  /// Location fields from `exifInfo`, used by Places browsing.
  final String? city;
  final String? state;
  final String? country;

  final bool isFavorite;

  /// Whether the file name marks it as a screenshot. Home never uses one as
  /// its main picture.
  final bool isScreenshot;

  /// Width over height as displayed, or null when the server did not say.
  final double? aspectRatio;

  bool get isVideo => type.toUpperCase().contains('VIDEO');

  String get thumbnailUrl => thumbnailUrls.first;

  String get displayUrl => displayUrls.first;

  /// A large still picture: the preview of a photo, or a video's poster.
  List<String> get stillUrls =>
      isVideo ? thumbnailUrls.reversed.toList(growable: false) : displayUrls;

  @override
  List<Object?> get props => [
    id,
    thumbnailUrls,
    displayUrls,
    type,
    createdAt,
    requiresAuth,
    hlsUrl,
    city,
    state,
    country,
    isFavorite,
    isScreenshot,
    aspectRatio,
  ];
}
