import '../entities/diary_entry.dart';
import '../entities/diary_statistics.dart';
import '../../core/utils/date_iso.dart';

/// Statistics range filter (spec §29).
enum StatisticsRange { week, month, year, all, custom }

/// The selected range + its custom bounds (when [StatisticsRange.custom]).
class StatisticsRangeSelection {
  const StatisticsRangeSelection(this.range, {this.customFrom, this.customTo});

  final StatisticsRange range;
  final DateTime? customFrom;
  final DateTime? customTo;
}

/// Resolves a selection into inclusive date bounds (midnight-anchored,
/// from ≤ to). Returns (null, null) for all-time.
(DateTime?, DateTime?) resolveStatisticsRange(
  StatisticsRangeSelection selection,
  DateTime now,
) {
  DateTime day(DateTime d) => DateTime(d.year, d.month, d.day);

  switch (selection.range) {
    case StatisticsRange.week:
      // Monday-first weeks (matches the Task 06 calendar).
      final monday = day(now).subtract(Duration(days: now.weekday - 1));
      return (monday, monday.add(const Duration(days: 6)));
    case StatisticsRange.month:
      return (DateTime(now.year, now.month),
          DateTime(now.year, now.month + 1, 0));
    case StatisticsRange.year:
      return (DateTime(now.year), DateTime(now.year, 12, 31));
    case StatisticsRange.all:
      return (null, null);
    case StatisticsRange.custom:
      var from = day(selection.customFrom ?? now);
      var to = day(selection.customTo ?? now);
      if (from.isAfter(to)) {
        final swap = from;
        from = to;
        to = swap;
      }
      return (from, to);
  }
}

/// Pure statistics engine (spec §26–§29). Every metric is derived from
/// the given entries — deterministic, offline, unit-testable.
abstract final class StatisticsCalculator {
  static DiaryStatistics calculate({
    required List<DiaryEntry> entries,
    int totalPhotos = 0,
    int totalAudios = 0,
    DateTime? now,
  }) {
    now ??= DateTime.now();

    if (entries.isEmpty) {
      return DiaryStatistics(
        totalEntries: 0,
        totalWords: 0,
        averageWords: 0,
        currentStreak: 0,
        longestStreak: 0,
        totalPhotos: totalPhotos,
        totalAudios: totalAudios,
        entriesByHour: _emptyHours(),
      );
    }

    var totalWords = 0;
    DiaryEntry? longest;
    DiaryEntry? shortest;

    final dailyCounts = <String, int>{};
    final monthlyCounts = <String, int>{};
    final entriesByHour = _emptyHours();
    final moodCounts = <String, int>{};
    final categoryCounts = <String, int>{};

    for (final entry in entries) {
      totalWords += entry.wordCount;

      if (longest == null || entry.wordCount > longest.wordCount) {
        longest = entry;
      }
      if (shortest == null || entry.wordCount < shortest.wordCount) {
        shortest = entry;
      }

      final iso = DateIso.format(entry.entryDate);
      dailyCounts[iso] = (dailyCounts[iso] ?? 0) + 1;

      final monthKey = '${entry.entryDate.year}-'
          '${entry.entryDate.month.toString().padLeft(2, '0')}';
      monthlyCounts[monthKey] = (monthlyCounts[monthKey] ?? 0) + 1;

      entriesByHour[entry.createdAt.hour] =
          (entriesByHour[entry.createdAt.hour] ?? 0) + 1;

      final moodId = entry.moodId;
      if (moodId != null) {
        moodCounts[moodId] = (moodCounts[moodId] ?? 0) + 1;
      }
      final categoryId = entry.categoryId;
      if (categoryId != null) {
        categoryCounts[categoryId] = (categoryCounts[categoryId] ?? 0) + 1;
      }
    }

    final (currentStreak, longestStreak) = _streaks(dailyCounts.keys.toSet(), now);

    return DiaryStatistics(
      totalEntries: entries.length,
      totalWords: totalWords,
      averageWords: totalWords / entries.length,
      longestEntry: longest,
      shortestEntry: shortest,
      currentStreak: currentStreak,
      longestStreak: longestStreak,
      totalPhotos: totalPhotos,
      totalAudios: totalAudios,
      dailyCounts: dailyCounts,
      monthlyCounts: monthlyCounts,
      entriesByHour: entriesByHour,
      moodCounts: moodCounts,
      categoryCounts: categoryCounts,
    );
  }

  /// Current streak counts consecutive days ending TODAY or YESTERDAY
  /// (assumption 2). Longest streak is the best run ever.
  static (int, int) _streaks(Set<String> dates, DateTime now) {
    if (dates.isEmpty) return (0, 0);

    final sorted = dates.map(DateIso.parse).toList()
      ..sort((a, b) => a.compareTo(b));

    // Longest run.
    var longest = 1;
    var run = 1;
    for (var i = 1; i < sorted.length; i++) {
      if (sorted[i].difference(sorted[i - 1]).inDays == 1) {
        run++;
        if (run > longest) longest = run;
      } else {
        run = 1;
      }
    }

    // Current streak (anchor: today, else yesterday).
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));

    DateTime anchor;
    if (dates.contains(DateIso.format(today))) {
      anchor = today;
    } else if (dates.contains(DateIso.format(yesterday))) {
      anchor = yesterday;
    } else {
      return (0, longest);
    }

    var current = 0;
    var cursor = anchor;
    while (dates.contains(DateIso.format(cursor))) {
      current++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return (current, longest);
  }

  static Map<int, int> _emptyHours() =>
      {for (var hour = 0; hour < 24; hour++) hour: 0};
}
