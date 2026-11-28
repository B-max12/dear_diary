import '../entities/diary_analysis.dart';

/// Contract for AI analysis storage + retrieval (spec Task 20).
/// LOCAL-FIRST, synced via the engine (both tables have JournalColumns).
abstract interface class AnalysisRepository {
  /// Stores an analysis (INSERT or REPLACE for the same period+type).
  Future<void> save(DiaryAnalysis analysis);

  /// Stores extracted insights (recurring topics — spec §42).
  Future<void> saveInsights(List<DiaryInsight> insights);

  /// The cached analysis for a period+type, or null.
  Future<DiaryAnalysis?> get({
    required String type,
    required DateTime periodStart,
    required DateTime periodEnd,
  });

  /// All analyses, newest first.
  Stream<List<DiaryAnalysis>> watchAll();

  /// All insights, newest first.
  Stream<List<DiaryInsight>> watchInsights();

  Future<void> sync();
}
