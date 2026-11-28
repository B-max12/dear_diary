import 'package:drift/drift.dart';

import '../../../core/constants/app_constants.dart';
import '../database/app_database.dart' as local;

/// Drift data source for routine_tasks + routine_completions.
class RoutineLocalDataSource {
  RoutineLocalDataSource(this._db);

  final local.AppDatabase _db;

  // ── Tasks ─────────────────────────────────────────────────────

  Future<void> insertTask(local.RoutineTasksCompanion row) =>
      _db.into(_db.routineTasks).insert(row);

  Future<void> insertOrUpdateTask(local.RoutineTasksCompanion row) =>
      _db.into(_db.routineTasks).insertOnConflictUpdate(row);

  Future<local.RoutineTask?> getTaskById(String id) =>
      (_db.select(_db.routineTasks)..where((t) => t.id.equals(id)))
          .getSingleOrNull();

  Future<void> updateTask(String id, local.RoutineTasksCompanion patch) =>
      (_db.update(_db.routineTasks)..where((t) => t.id.equals(id)))
          .write(patch);

  Stream<List<local.RoutineTask>> watchTasks(String userId) =>
      (_db.select(_db.routineTasks)
            ..where((t) => t.userId.equals(userId) & t.deletedAt.isNull())
            ..orderBy([
              (t) => OrderingTerm.asc(t.timeOfDay),
              (t) => OrderingTerm.asc(t.title),
            ]))
          .watch();

  Future<List<local.RoutineTask>> pendingTasks(String userId) =>
      (_db.select(_db.routineTasks)
            ..where((t) =>
                t.userId.equals(userId) &
                t.syncStatus.isIn(const [
                  AppConstants.syncStatusLocal,
                  AppConstants.syncStatusPending,
                ]))
            ..orderBy([(t) => OrderingTerm.asc(t.updatedAt)]))
          .get();

  Future<void> markTasksSynced(List<String> ids) =>
      (_db.update(_db.routineTasks)..where((t) => t.id.isIn(ids))).write(
        const local.RoutineTasksCompanion(
          syncStatus: Value(AppConstants.syncStatusSynced),
        ),
      );

  // ── Completions ───────────────────────────────────────────────

  Future<void> insertCompletion(local.RoutineCompletionsCompanion row) =>
      _db.into(_db.routineCompletions).insert(row);

  Future<void> insertOrUpdateCompletion(
          local.RoutineCompletionsCompanion row) =>
      _db.into(_db.routineCompletions).insertOnConflictUpdate(row);

  /// The single active row for (task, date), if any — duplicate
  /// prevention starts here (spec: never two rows per pair).
  Future<local.RoutineCompletion?> getCompletion(
          String taskId, String isoDate) =>
      (_db.select(_db.routineCompletions)
            ..where((t) =>
                t.taskId.equals(taskId) &
                t.completionDate.equals(isoDate) &
                t.deletedAt.isNull()))
          .getSingleOrNull();

  Future<void> updateCompletion(
          String id, local.RoutineCompletionsCompanion patch) =>
      (_db.update(_db.routineCompletions)
            ..where((t) => t.id.equals(id)))
          .write(patch);

  /// ALL non-deleted completions (streaks need full history).
  Stream<List<local.RoutineCompletion>> watchCompletions(String userId) =>
      (_db.select(_db.routineCompletions)
            ..where((t) => t.userId.equals(userId) & t.deletedAt.isNull()))
          .watch();

  Future<List<local.RoutineCompletion>> pendingCompletions(String userId) =>
      (_db.select(_db.routineCompletions)
            ..where((t) =>
                t.userId.equals(userId) &
                t.syncStatus.isIn(const [
                  AppConstants.syncStatusLocal,
                  AppConstants.syncStatusPending,
                ]))
            ..orderBy([(t) => OrderingTerm.asc(t.updatedAt)]))
          .get();

  Future<void> markCompletionsSynced(List<String> ids) =>
      (_db.update(_db.routineCompletions)
              ..where((t) => t.id.isIn(ids)))
          .write(
        const local.RoutineCompletionsCompanion(
          syncStatus: Value(AppConstants.syncStatusSynced),
        ),
      );
}
