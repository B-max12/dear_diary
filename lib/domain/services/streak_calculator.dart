import '../../core/utils/date_iso.dart';
import '../entities/diary_entry.dart';
import '../entities/streak_and_score.dart';

/// Pure computation engine for user habit streaks.
abstract final class StreakCalculator {
  static StreakStatus calculateStreak({
    required List<DiaryEntry> entries,
    DateTime? now,
  }) {
    now ??= DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final todayIso = DateIso.format(today);

    final activeDates = <String>{};
    for (final e in entries) {
      if (e.deletedAt != null) continue;
      activeDates.add(DateIso.format(e.entryDate));
    }

    if (activeDates.isEmpty) {
      return StreakStatus.empty;
    }

    final completedToday = activeDates.contains(todayIso);

    // Calculate consecutive run backwards from today or yesterday
    var streak = 0;
    var checkDay = completedToday ? today : today.subtract(const Duration(days: 1));

    while (activeDates.contains(DateIso.format(checkDay))) {
      streak++;
      checkDay = checkDay.subtract(const Duration(days: 1));
    }

    // Longest streak calculation
    final sorted = activeDates.map(DateIso.parse).toList()
      ..sort((a, b) => a.compareTo(b));

    var best = 0;
    var currentRun = 0;
    DateTime? prev;

    for (final d in sorted) {
      if (prev == null) {
        currentRun = 1;
      } else {
        final diff = d.difference(prev).inDays;
        if (diff == 1) {
          currentRun++;
        } else if (diff > 1) {
          currentRun = 1;
        }
      }
      if (currentRun > best) best = currentRun;
      prev = d;
    }

    // Streak is at risk if not yet completed today and it's evening (>= 18:00)
    final isAtRisk = streak > 0 && !completedToday && now.hour >= 18;

    return StreakStatus(
      currentStreak: streak,
      longestStreak: best > streak ? best : streak,
      tier: StreakTier.fromDays(streak),
      completedToday: completedToday,
      isAtRisk: isAtRisk,
      streakDates: activeDates,
    );
  }
}
