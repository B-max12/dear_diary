/// Aggregated diary activity for one calendar date (spec §12, §103).
///
/// Lightweight by design: the calendar NEVER loads full entries —
/// only these aggregates per day.
class CalendarDay {
  const CalendarDay({
    required this.date,
    required this.entryCount,
    this.moodId,
    this.hasMedia = false,
  });

  final DateTime date;

  /// Number of non-deleted entries on this date.
  final int entryCount;

  /// Mood of the MOST RECENTLY created entry of the day (documented
  /// assumption: with multiple entries, the latest feeling wins).
  final String? moodId;

  /// True when any entry of the day has attached media (Task 10).
  final bool hasMedia;

  bool get hasEntries => entryCount > 0;
}
