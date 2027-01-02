import 'package:equatable/equatable.dart';

class PersonSummary extends Equatable {
  const PersonSummary({
    required this.id,
    required this.name,
    this.assetCount,
    required this.thumbnailUrls,
  });

  final String id;

  /// Empty when the face has no name yet.
  final String name;

  /// Null when the server does not report a count (Immich does not).
  final int? assetCount;
  final List<String> thumbnailUrls;

  @override
  List<Object?> get props => [id, name, assetCount, thumbnailUrls];
}
