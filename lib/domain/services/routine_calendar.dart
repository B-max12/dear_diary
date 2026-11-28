import '../../core/utils/date_iso.dart';
import '../entities/routine_task.dart';

/// PURE routine-calendar logic (spec §31–§34, Task 14 edge cases).
/// Eligibility ignores `enabled` (assumption 4) — pausing never erases
/// history; the checklist applies the enabled check separately.
abstract final class RoutineCalendar {
  /// Calendar eligibility: within the date range AND matching the
  /// repeat rule. Date-only comparisons — no timezone drift.
  static bool isScheduledOnDate(RoutineTask task, DateTime date) {
    final day = DateTime(date.year, date.month, date.day);
    final start = DateTime(
        task.startDate.year, task.startDate.month, task.startDate.day);
    if (day.isBefore(start)) return false;

    final end = task.endDate;
    if (end != null) {
      final last = DateTime(end.year, end.month, end.day);
      if (day.isAfter(last)) return false;
    }

    if (task.repeatRule == 'weekdays' && day.weekday > DateTime.friday) {
      return false; // Saturday (6) / Sunday (7)
    }
    return true;
  }

  /// Eligible days in the month: current month → up to today (future
  /// days aren't "missed" yet); past month → full; future month → none.
  static List<DateTime> scheduledDaysInMonth(
    RoutineTask task,
    int year,
    int month,
    DateTime today,
  ) {
    final now = DateTime(today.year, today.month, today.day);
    final daysInMonth = DateTime(year, month + 1, 0).day;

    final isCurrent = year == now.year && month == now.month;
    final isFuture =
        year > now.year || (year == now.year && month > now.month);
    final cutoff = isFuture
        ? 0
        : isCurrent
            ? now.day
            : daysInMonth;

    return [
      for (var day = 1; day <= cutoff; day++)
        if (isScheduledOnDate(task, DateTime(year, month, day)))
          DateTime(year, month, day)
    ];
  }

  /// Consecutive completed ELIGIBLE days ending today (grace: today not
  /// done yet ≠ broken) or yesterday. Non-eligible days are skipped,
  /// never broken (weekends don't break weekday streaks).
  static int taskStreak(
    RoutineTask task,
    Set<String> completedIsoDates,
    DateTime today,
  ) {
    final now = DateTime(today.year, today.month, today.day);
    final start = DateTime(
        task.startDate.year, task.startDate.month, task.startDate.day);

    var streak = 0;
    var cursor = now;
    while (!cursor.isBefore(start)) {
      if (isScheduledOnDate(task, cursor)) {
        if (completedIsoDates.contains(DateIso.format(cursor))) {
          streak++;
        } else if (cursor == now) {
          // Grace: today isn't over yet — doesn't break the streak.
        } else {
          break; // A genuinely missed eligible day.
        }
      }
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }

  /// Monthly stats (spec §34): completed vs. eligible days in the month.
  static ({int completed, int eligible}) monthlyStats(
    RoutineTask task,
    Set<String> completedIsoDates,
    int year,
    int month,
    DateTime today,
  ) {
    final eligible = scheduledDaysInMonth(task, year, month, today);
    final completed = eligible
        .where((day) => completedIsoDates.contains(DateIso.format(day)))
        .length;
    return (completed: completed, eligible: eligible.length);
  }
}
