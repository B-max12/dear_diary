/// Pure month-grid math for the calendar (Monday-first weeks, spec §12).
abstract final class MonthGrid {
  /// Cells for one month: `null` = blank padding, `DateTime` = a day.
  /// Length is always a multiple of 7.
  static List<DateTime?> cells(int year, int month) {
    final first = DateTime(year, month, 1);
    final daysInMonth = DateTime(year, month + 1, 0).day; // last day
    final leadingBlanks = first.weekday - DateTime.monday; // Mon=1 → 0
    final total = leadingBlanks + daysInMonth;
    final weeks = (total / 7).ceil();
    final cells = List<DateTime?>.filled(weeks * 7, null);
    for (var day = 1; day <= daysInMonth; day++) {
      cells[leadingBlanks + day - 1] = DateTime(year, month, day);
    }
    return cells;
  }

  static const List<String> weekdayLabels = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];
}
