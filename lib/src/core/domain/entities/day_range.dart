import 'package:equatable/equatable.dart';

/// The calendar day of [date], from its own fields. Immich sends the local
/// time a photo was taken as if it were UTC, so converting would shift days.
DateTime dayOf(DateTime date) => DateTime.utc(date.year, date.month, date.day);

/// Whole calendar days, both ends included.
class DayRange extends Equatable {
  DayRange(DateTime from, DateTime to) : from = dayOf(from), to = dayOf(to);

  DayRange.day(DateTime day) : this(day, day);

  DayRange.month(int year, int month)
    : this(DateTime.utc(year, month), DateTime.utc(year, month + 1, 0));

  DayRange.year(int year)
    : this(DateTime.utc(year), DateTime.utc(year, 12, 31));

  final DateTime from;
  final DateTime to;

  int get dayCount => to.difference(from).inDays + 1;

  bool contains(DateTime date) {
    final day = dayOf(date);
    return !day.isBefore(from) && !day.isAfter(to);
  }

  bool covers(DayRange other) =>
      !other.from.isBefore(from) && !other.to.isAfter(to);

  @override
  List<Object?> get props => [from, to];
}

/// How many photos the timeline holds for one month.
class MonthBucket extends Equatable {
  const MonthBucket({
    required this.year,
    required this.month,
    required this.count,
  });

  final int year;
  final int month;
  final int count;

  DayRange get days => DayRange.month(year, month);

  /// `2024-01`.
  String get key => '$year-${month.toString().padLeft(2, '0')}';

  @override
  List<Object?> get props => [year, month, count];
}
