import '../entities/diary_statistics.dart';

/// Contract for diary analytics. Read-only, LOCAL-ONLY (spec Task 13:
/// statistics must work offline) — not a sync pusher.
abstract interface class StatisticsRepository {
  /// Statistics for entries whose entry_date is within [dateFrom]–[dateTo]
  /// (inclusive; null = unbounded). Media counts use their createdAt.
  Future<DiaryStatistics> getStatistics({DateTime? dateFrom, DateTime? dateTo});
}
