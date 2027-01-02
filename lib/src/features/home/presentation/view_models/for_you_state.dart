import 'package:equatable/equatable.dart';

import '../../../../core/domain/entities/person_summary.dart';
import '../../domain/home_feed.dart';
import '../../domain/home_settings.dart';

enum ForYouStatus {
  /// Still choosing. Today's memories may already show; the shelves do not.
  loading,
  ready,
  failure,
}

class ForYouState extends Equatable {
  const ForYouState({
    this.status = ForYouStatus.loading,
    this.feed = const HomeFeed(),
    this.settings = const HomeSettings(),
    this.people = const [],
    this.errorMessage,
  });

  final ForYouStatus status;
  final HomeFeed feed;
  final HomeSettings settings;

  /// Named people, for choosing who to hide.
  final List<PersonSummary> people;
  final String? errorMessage;

  bool get isEmpty => feed.stories.isEmpty && feed.shelves.isEmpty;

  @override
  List<Object?> get props => [status, feed, settings, people, errorMessage];
}
