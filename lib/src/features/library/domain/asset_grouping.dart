import '../../../core/domain/entities/asset_summary.dart';
import '../../../core/domain/entities/memory_summary.dart';

/// A run of consecutive assets taken on the same calendar day.
class AssetDayGroup {
  const AssetDayGroup({
    required this.day,
    required this.start,
    required this.count,
  });

  final DateTime day;

  /// Index of the group's first asset in the source list.
  final int start;
  final int count;
}

/// Groups an already sorted asset list into consecutive day runs.
List<AssetDayGroup> groupAssetsByDay(List<AssetSummary> assets) {
  final groups = <AssetDayGroup>[];
  var start = 0;
  for (var i = 1; i <= assets.length; i++) {
    if (i == assets.length ||
        !_sameDay(assets[i].createdAt, assets[start].createdAt)) {
      if (assets.isNotEmpty) {
        final at = assets[start].createdAt;
        groups.add(
          AssetDayGroup(
            day: DateTime(at.year, at.month, at.day),
            start: start,
            count: i - start,
          ),
        );
      }
      start = i;
    }
  }
  return groups;
}

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _shortMonths = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];
const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// `Mon, Jan 5, 2025`.
String formatDayHeading(DateTime date) =>
    '${_weekdays[date.weekday - 1]}, ${_shortMonths[date.month - 1]} '
    '${date.day}, ${date.year}';

/// `January 2025`.
String formatMonth(DateTime date) => '${_months[date.month - 1]} ${date.year}';

/// `January`.
String monthName(int month) => _months[month - 1];

/// `Jan 5`, with the year when it is not [today]'s.
String formatShortDay(DateTime date, DateTime today) =>
    '${_shortMonths[date.month - 1]} ${date.day}'
    '${date.year == today.year ? '' : ', ${date.year}'}';

/// `January 5, 2025`.
String formatLongDate(DateTime date) =>
    '${_months[date.month - 1]} ${date.day}, ${date.year}';

/// `07:05`, 24-hour.
String formatClock(DateTime date) =>
    '${date.hour.toString().padLeft(2, '0')}:'
    '${date.minute.toString().padLeft(2, '0')}';

/// `January 5, 2025 at 07:05`, in local time.
String formatDateAndTime(DateTime date) {
  final local = date.toLocal();
  return '${formatLongDate(local)} at ${formatClock(local)}';
}

/// `1 photo`, `12 photos`.
String photoCount(int count) => '$count ${count == 1 ? 'photo' : 'photos'}';

/// Memories for one year, with their assets de-duplicated newest first.
class MemoryYear {
  const MemoryYear({
    required this.year,
    required this.memories,
    required this.assets,
    String? title,
  }) : title = title ?? '$year';

  final int year;

  /// The year, or whose birthday it is.
  final String title;
  final List<MemorySummary> memories;
  final List<AssetSummary> assets;

  bool get hasBirthday => memories.any((memory) => memory.isBirthday);

  String get dateLabel {
    if (memories.isEmpty) return '$year';
    final dates = memories.map((memory) => memory.memoryAt).toList()..sort();
    final start = dates.first;
    final end = dates.last;
    if (_sameDay(start, end)) return formatLongDate(start);
    return '${_shortMonths[start.month - 1]} ${start.day} – '
        '${_shortMonths[end.month - 1]} ${end.day}, $year';
  }
}

/// Groups memories by year, newest year first. Birthdays come first, each
/// under the person's name: they are dated this year but their photos are not.
List<MemoryYear> groupMemoriesByYear(List<MemorySummary> memories) {
  final byYear = <int, List<MemorySummary>>{};
  final birthdays = <MemorySummary>[];
  for (final memory in memories) {
    if (memory.isBirthday && memory.personName != null) {
      birthdays.add(memory);
      continue;
    }
    (byYear[memory.memoryAt.year] ??= []).add(memory);
  }
  final years = byYear.keys.toList()..sort((a, b) => b.compareTo(a));
  return [
    for (final memory in birthdays)
      MemoryYear(
        year: memory.memoryAt.year,
        title: memory.title,
        memories: [memory],
        assets: memory.assets,
      ),
    for (final year in years)
      () {
        final seen = <String>{};
        final assets = [
          for (final memory in byYear[year]!)
            for (final asset in memory.assets)
              if (seen.add(asset.id)) asset,
        ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return MemoryYear(
          year: year,
          memories: byYear[year]!,
          assets: List.unmodifiable(assets),
        );
      }(),
  ];
}
