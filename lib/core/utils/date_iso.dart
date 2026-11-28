/// Date-only helpers.
///
/// DESIGN DECISION: date-only values (entry_date, completion_date, …) are
/// stored as ISO 'yyyy-MM-dd' TEXT locally and as `date` in PostgreSQL.
/// Reasons:
///  1. Timezone-safe — no midnight-shift bugs between devices.
///  2. ISO strings sort chronologically, so range queries work as text.
///  3. Perfect sync parity with PostgreSQL's date serialization.
abstract final class DateIso {
  static String format(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static String today([DateTime? now]) => format(now ?? DateTime.now());

  static DateTime parse(String iso) => DateTime.parse(iso);
}
