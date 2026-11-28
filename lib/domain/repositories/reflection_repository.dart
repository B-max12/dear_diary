import '../entities/daily_reflection.dart';
import '../entities/resolved_reflection.dart';

/// Contract for daily reflections (spec §35, §37, §38, Task 16).
abstract interface class ReflectionRepository {
  /// Seeds initial quotes, puzzles, and verses if needed.
  Future<void> ensureContentSeeded();

  /// Saves a response to a quote, puzzle, or verse (upsert).
  Future<void> saveResponse({
    required DateTime date,
    required String type, // 'philosopher' | 'puzzle' | 'quran'
    required String contentId,
    required String response,
  });

  /// All reflections (daily + quran) with resolved content,
  /// newest date first — for the history timeline (Task 16).
  Stream<List<ResolvedReflection>> watchHistory();

  /// Gets current user's reflection for a specific date and type.
  Future<DailyReflection?> getDailyReflection(DateTime date, String type);

  /// Gets current user's Quran reflection for a specific date.
  Future<QuranReflection?> getQuranReflection(DateTime date);

  /// Syncs reflection data with cloud.
  Future<void> sync();
}
