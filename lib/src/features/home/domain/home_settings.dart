import 'package:equatable/equatable.dart';

import '../../../core/domain/entities/day_range.dart';

/// The shelves Home can show.
enum HomeShelfId {
  onThisDay('On this day'),
  months('This month through the years'),
  recent('Recent days'),
  trips('Trips'),
  rediscover('Rediscover'),
  people('People'),
  albums('Albums'),
  favorites('Favorites'),
  places('Places');

  const HomeShelfId(this.label);

  /// Its name in the customize dialog.
  final String label;
}

/// One profile's choices for Home. Stored on this TV only; nothing here is
/// sent to Immich.
class HomeSettings extends Equatable {
  const HomeSettings({
    this.hiddenShelves = const {},
    this.hiddenPeople = const {},
    this.hiddenDays = const [],
    this.featuredMonths = const {},
  });

  factory HomeSettings.fromJson(Map<String, dynamic> json) {
    List<Object?> list(String key) => switch (json[key]) {
      final List<Object?> value => value,
      _ => const [],
    };
    final names = list('hiddenShelves').whereType<String>().toSet();
    return HomeSettings(
      hiddenShelves: {
        for (final id in HomeShelfId.values)
          if (names.contains(id.name)) id,
      },
      hiddenPeople: list('hiddenPeople').whereType<String>().toSet(),
      hiddenDays: [
        for (final entry in list('hiddenDays'))
          if (entry is Map)
            if ((
                  DateTime.tryParse('${entry['from']}'),
                  DateTime.tryParse('${entry['to']}'),
                )
                case (final from?, final to?))
              DayRange(from, to),
      ],
      featuredMonths: {
        if (json['featuredMonths'] case final Map<dynamic, dynamic> months)
          for (final entry in months.entries)
            if (DateTime.tryParse('${entry.value}') case final day?)
              '${entry.key}': dayOf(day),
      },
    );
  }

  final Set<HomeShelfId> hiddenShelves;

  /// Ids of people whose recognised photos never show on Home.
  final Set<String> hiddenPeople;
  final List<DayRange> hiddenDays;

  /// Which past months Home featured and on what day, so it picks others
  /// next time.
  final Map<String, DateTime> featuredMonths;

  bool hidesDay(DateTime date) => hiddenDays.any((days) => days.contains(date));

  bool hidesAll(DayRange days) =>
      hiddenDays.any((hidden) => hidden.covers(days));

  HomeSettings copyWith({
    Set<HomeShelfId>? hiddenShelves,
    Set<String>? hiddenPeople,
    List<DayRange>? hiddenDays,
    Map<String, DateTime>? featuredMonths,
  }) => HomeSettings(
    hiddenShelves: hiddenShelves ?? this.hiddenShelves,
    hiddenPeople: hiddenPeople ?? this.hiddenPeople,
    hiddenDays: hiddenDays ?? this.hiddenDays,
    featuredMonths: featuredMonths ?? this.featuredMonths,
  );

  Map<String, dynamic> toJson() => {
    'hiddenShelves': [for (final id in hiddenShelves) id.name],
    'hiddenPeople': hiddenPeople.toList(),
    'hiddenDays': [
      for (final days in hiddenDays)
        {'from': days.from.toIso8601String(), 'to': days.to.toIso8601String()},
    ],
    'featuredMonths': {
      for (final entry in featuredMonths.entries)
        entry.key: entry.value.toIso8601String(),
    },
  };

  @override
  List<Object?> get props => [
    hiddenShelves,
    hiddenPeople,
    hiddenDays,
    featuredMonths,
  ];
}

/// Keeps [HomeSettings] per signed-in user on this device.
abstract class HomePreferences {
  Future<HomeSettings> load(String userId);

  Future<void> save(String userId, HomeSettings settings);
}

/// Non-persistent preferences for tests and previews.
class InMemoryHomePreferences implements HomePreferences {
  InMemoryHomePreferences([Map<String, HomeSettings> initial = const {}])
    : _settings = {...initial};

  final Map<String, HomeSettings> _settings;

  @override
  Future<HomeSettings> load(String userId) async =>
      _settings[userId] ?? const HomeSettings();

  @override
  Future<void> save(String userId, HomeSettings settings) async =>
      _settings[userId] = settings;
}
