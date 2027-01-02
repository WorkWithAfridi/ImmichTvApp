import 'package:equatable/equatable.dart';

import '../../../core/domain/entities/album_summary.dart';
import '../../../core/domain/entities/asset_summary.dart';
import '../../../core/domain/entities/day_range.dart';
import '../../../core/domain/entities/person_summary.dart';
import '../../../core/domain/entities/place_summary.dart';
import 'home_settings.dart';

enum HomeStoryKind { birthday, onThisDay, month, trip, recentDay, favorites }

/// A set of photos with a reason to look at it: the unit Home opens on and
/// fills its card shelves with.
class HomeStory extends Equatable {
  const HomeStory({
    required this.id,
    required this.kind,
    required this.overline,
    required this.title,
    required this.subtitle,
    required this.assets,
    required this.cover,
    this.days,
    this.pagesDays = false,
    this.personId,
    this.personName,
  });

  final String id;
  final HomeStoryKind kind;
  final String overline;
  final String title;
  final String subtitle;

  /// What Play shows. For a month or trip this may be only part of it.
  final List<AssetSummary> assets;
  final AssetSummary cover;

  /// When the photos were taken, if they belong to one date or period.
  final DayRange? days;

  /// Whether [assets] is a sample and the full set is everything in [days].
  final bool pagesDays;

  final String? personId;
  final String? personName;

  @override
  List<Object?> get props => [
    id,
    kind,
    overline,
    title,
    subtitle,
    assets,
    cover,
    days,
    pagesDays,
    personId,
    personName,
  ];
}

/// One titled row on Home.
sealed class HomeShelf extends Equatable {
  const HomeShelf({required this.id, required this.title});

  final HomeShelfId id;
  final String title;
}

class StoryShelf extends HomeShelf {
  const StoryShelf({
    required super.id,
    required super.title,
    required this.stories,
  });

  final List<HomeStory> stories;

  @override
  List<Object?> get props => [id, title, stories];
}

class PhotoShelf extends HomeShelf {
  const PhotoShelf({
    required super.id,
    required super.title,
    required this.photos,
  });

  final List<AssetSummary> photos;

  @override
  List<Object?> get props => [id, title, photos];
}

class PeopleShelf extends HomeShelf {
  const PeopleShelf({required super.title, required this.people})
    : super(id: HomeShelfId.people);

  final List<PersonSummary> people;

  @override
  List<Object?> get props => [id, title, people];
}

class AlbumShelf extends HomeShelf {
  const AlbumShelf({required super.title, required this.albums})
    : super(id: HomeShelfId.albums);

  final List<AlbumSummary> albums;

  @override
  List<Object?> get props => [id, title, albums];
}

class PlaceShelf extends HomeShelf {
  const PlaceShelf({required super.title, required this.places})
    : super(id: HomeShelfId.places);

  final List<PlaceSummary> places;

  @override
  List<Object?> get props => [id, title, places];
}

/// What Home shows: the stories it opens on, then its shelves.
class HomeFeed extends Equatable {
  const HomeFeed({this.stories = const [], this.shelves = const []});

  final List<HomeStory> stories;
  final List<HomeShelf> shelves;

  /// "Play my day": today's birthdays and memories, oldest first, then a few
  /// favorites. Photos only, each once.
  List<AssetSummary> get dayMix {
    final seen = <String>{};
    List<AssetSummary> from(Set<HomeStoryKind> kinds, int limit) => [
      for (final story in stories)
        if (kinds.contains(story.kind))
          for (final asset in story.assets)
            if (!asset.isVideo && seen.add(asset.id)) asset,
    ].take(limit).toList();
    final today = from(const {
      HomeStoryKind.birthday,
      HomeStoryKind.onThisDay,
    }, 120)..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return [
      ...today,
      ...from(const {HomeStoryKind.favorites}, 20),
    ];
  }

  @override
  List<Object?> get props => [stories, shelves];
}
