import '../entities/routine_completion.dart';
import '../entities/routine_task.dart';

/// Contract for routine tasks + daily completions (spec Task 14).
/// LOCAL-FIRST: everything works offline; sync via the engine.
abstract interface class RoutineRepository {
  Future<RoutineTask> createTask({
    required String title,
    String? description,
    String? timeOfDay,
    String repeatRule = 'daily',
    DateTime? startDate,
    DateTime? endDate,
  });

  /// Full-entity replace (the sheet always sends complete state).
  Future<RoutineTask> updateTask(RoutineTask task);

  /// Soft-delete: task disappears; past completion history stays.
  Future<void> deleteTask(String id);

  /// Active (non-deleted) tasks, ordered by time then title.
  Future<List<RoutineTask>> getTasks();

  Stream<List<RoutineTask>> watchTasks();

  /// Sets completion for (task, date) — INSERT-or-UPDATE on the pair:
  /// NEVER creates a duplicate row (spec requirement).
  Future<void> setCompleted({
    required String taskId,
    required DateTime date,
    required bool completed,
  });

  /// Convenience: flips the current state for (task, date).
  Future<void> toggle(String taskId, DateTime date);

  /// Completion rows for one date (all tasks).
  Future<List<RoutineCompletion>> getCompletionsForDate(DateTime date);

  /// ALL non-deleted completion rows (screen filters month/date
  /// client-side — streaks need history beyond the current month).
  Stream<List<RoutineCompletion>> watchCompletions();

  Future<void> sync();
}
