import 'package:drift/drift.dart' show Value;

import '../../core/constants/app_constants.dart';
import '../../core/errors/failures.dart';
import '../../core/utils/app_uuid.dart';
import '../../core/utils/date_iso.dart';
import '../../core/utils/session_reader.dart';
import '../../domain/entities/routine_completion.dart';
import '../../domain/entities/routine_task.dart';
import '../../domain/repositories/routine_repository.dart';
import '../local/database/app_database.dart' as local;
import '../local/datasources/routine_local_data_source.dart';
import '../remote/supabase/cloud_data_source.dart';
import '../sync/sync_engine.dart';
import 'routine_mappers.dart';

/// Local-first routines + sync pusher.
///
/// PUSH INVARIANT (cloud FK: completions.task_id → routine_tasks):
/// task rows upsert BEFORE completion rows; synced only after both.
class RoutineRepositoryImpl
    implements RoutineRepository, SyncPusher, TablePuller {
  RoutineRepositoryImpl({
    required RoutineLocalDataSource local,
    required CloudDataSource cloud,
    required SessionReader session,
    required SyncTrigger trigger,
    int batchSize = 50,
  })  : _local = local,
        _cloud = cloud,
        _session = session,
        _trigger = trigger,
        _batchSize = batchSize;

  final RoutineLocalDataSource _local;
  final CloudDataSource _cloud;
  final SessionReader _session;
  final SyncTrigger _trigger;
  final int _batchSize;

  // ── Tasks ─────────────────────────────────────────────────────

  @override
  Future<RoutineTask> createTask({
    required String title,
    String? description,
    String? timeOfDay,
    String repeatRule = 'daily',
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final userId = _requireUserId();
    _validate(
      title: title,
      repeatRule: repeatRule,
      startDate: startDate ?? DateTime.now(),
      endDate: endDate,
    );

    final now = DateTime.now();
    final id = AppUuid.generate();

    await _local.insertTask(local.RoutineTasksCompanion.insert(
      id: id,
      userId: userId,
      title: title.trim(),
      description: Value(description?.trim()),
      timeOfDay: Value(timeOfDay),
      repeatRule: Value(repeatRule),
      startDate: DateIso.format(startDate ?? DateTime.now()),
      endDate: Value(endDate == null ? null : DateIso.format(endDate)),
      createdAt: Value(now),
      updatedAt: Value(now),
      syncStatus: const Value(AppConstants.syncStatusPending),
    ));

    _trigger.scheduleSync();

    return RoutineMappers.toTaskDomain((await _local.getTaskById(id))!);
  }

  @override
  Future<RoutineTask> updateTask(RoutineTask task) async {
    final existing = await _local.getTaskById(task.id);
    if (existing == null || existing.deletedAt != null) {
      throw const NotFoundFailure('Task not found.');
    }
    _validate(
      title: task.title,
      repeatRule: task.repeatRule,
      startDate: task.startDate,
      endDate: task.endDate,
    );

    await _local.updateTask(
      task.id,
      local.RoutineTasksCompanion(
        title: Value(task.title.trim()),
        description: Value(task.description?.trim()),
        timeOfDay: Value(task.timeOfDay),
        repeatRule: Value(task.repeatRule),
        startDate: Value(DateIso.format(task.startDate)),
        endDate: Value(
            task.endDate == null ? null : DateIso.format(task.endDate!)),
        enabled: Value(task.enabled),
        updatedAt: Value(DateTime.now()),
        syncStatus: const Value(AppConstants.syncStatusPending),
      ),
    );

    _trigger.scheduleSync();

    return RoutineMappers.toTaskDomain(
        (await _local.getTaskById(task.id))!);
  }

  @override
  Future<void> deleteTask(String id) async {
    final existing = await _local.getTaskById(id);
    if (existing == null || existing.deletedAt != null) {
      throw const NotFoundFailure('Task not found.');
    }

    await _local.updateTask(
      id,
      local.RoutineTasksCompanion(
        deletedAt: Value(DateTime.now()),
        updatedAt: Value(DateTime.now()),
        syncStatus: const Value(AppConstants.syncStatusPending),
      ),
    );

    _trigger.scheduleSync();
  }

  @override
  Future<List<RoutineTask>> getTasks() async {
    final userId = _session.currentUserId;
    if (userId == null) return const [];
    return (await _local.watchTasks(userId).first)
        .map(RoutineMappers.toTaskDomain)
        .toList();
  }

  @override
  Stream<List<RoutineTask>> watchTasks() {
    final userId = _session.currentUserId;
    if (userId == null) return const Stream.empty();
    return _local.watchTasks(userId).map(
        (rows) => rows.map(RoutineMappers.toTaskDomain).toList());
  }

  // ── Completions (duplicate-proof — spec requirement) ───────────

  @override
  Future<void> setCompleted({
    required String taskId,
    required DateTime date,
    required bool completed,
  }) async {
    final userId = _requireUserId();
    final iso = DateIso.format(date);
    final now = DateTime.now();

    final existing = await _local.getCompletion(taskId, iso);
    if (existing == null) {
      await _local.insertCompletion(
        local.RoutineCompletionsCompanion.insert(
          id: AppUuid.generate(),
          userId: userId,
          taskId: taskId,
          completionDate: iso,
          completed: Value(completed),
          completedAt: Value(completed ? now : null),
          createdAt: Value(now),
          updatedAt: Value(now),
          syncStatus: const Value(AppConstants.syncStatusPending),
        ),
      );
    } else {
      await _local.updateCompletion(
        existing.id,
        local.RoutineCompletionsCompanion(
          completed: Value(completed),
          completedAt: Value(completed ? now : null),
          updatedAt: Value(now),
          syncStatus: const Value(AppConstants.syncStatusPending),
        ),
      );
    }

    _trigger.scheduleSync();
  }

  @override
  Future<void> toggle(String taskId, DateTime date) async {
    final rows = await getCompletionsForDate(date);
    RoutineCompletion? row;
    for (final completion in rows) {
      if (completion.taskId == taskId) row = completion;
    }
    await setCompleted(
      taskId: taskId,
      date: date,
      completed: !(row?.completed ?? false),
    );
  }

  @override
  Future<List<RoutineCompletion>> getCompletionsForDate(
      DateTime date) async {
    final userId = _session.currentUserId;
    if (userId == null) return const [];
    final iso = DateIso.format(date);
    final all = await _local.watchCompletions(userId).first;
    return all
        .where((row) => row.completionDate == iso)
        .map(RoutineMappers.toCompletionDomain)
        .toList();
  }

  @override
  Stream<List<RoutineCompletion>> watchCompletions() {
    final userId = _session.currentUserId;
    if (userId == null) return const Stream.empty();
    return _local.watchCompletions(userId).map(
        (rows) => rows.map(RoutineMappers.toCompletionDomain).toList());
  }

  // ── Sync (SyncPusher): tasks BEFORE completions (cloud FK) ────

  @override
  Future<void> sync() => _trigger.syncNow();

  @override
  Future<int> pushPending() async {
    final userId = _session.currentUserId;
    if (userId == null) return 0;

    var pushed = 0;

    // 1. Tasks first.
    final tasks = await _local.pendingTasks(userId);
    for (var i = 0; i < tasks.length; i += _batchSize) {
      final batch = tasks.skip(i).take(_batchSize).toList();
      await _cloud.upsert(
        'routine_tasks',
        batch.map(RoutineMappers.taskCloudJson).toList(),
      );
      await _local.markTasksSynced(batch.map((t) => t.id).toList());
      pushed += batch.length;
    }

    // 2. Completions — only after their tasks exist in the cloud.
    final completions = await _local.pendingCompletions(userId);
    for (var i = 0; i < completions.length; i += _batchSize) {
      final batch = completions.skip(i).take(_batchSize).toList();
      await _cloud.upsert(
        'routine_completions',
        batch.map(RoutineMappers.completionCloudJson).toList(),
      );
      await _local.markCompletionsSynced(
          batch.map((c) => c.id).toList());
      pushed += batch.length;
    }

    return pushed;
  }

  @override
  Future<int> pull() async {
    final userId = _session.currentUserId;
    if (userId == null || !_cloud.canSync) return 0;

    var pulled = 0;
    try {
      final taskRows = await _cloud.fetchRows('routine_tasks', userId: userId);
      for (final row in taskRows) {
        await _local.insertOrUpdateTask(RoutineMappers.taskFromCloudJson(row));
      }
      pulled += taskRows.length;

      final compRows =
          await _cloud.fetchRows('routine_completions', userId: userId);
      for (final row in compRows) {
        await _local.insertOrUpdateCompletion(
            RoutineMappers.completionFromCloudJson(row));
      }
      pulled += compRows.length;
    } catch (_) {
      // Best-effort pull
    }
    return pulled;
  }

  // ── Helpers ───────────────────────────────────────────────────

  void _validate({
    required String title,
    required String repeatRule,
    required DateTime startDate,
    DateTime? endDate,
  }) {
    if (title.trim().isEmpty) {
      throw const ValidationFailure('Task name cannot be empty.');
    }
    if (repeatRule != 'daily' && repeatRule != 'weekdays') {
      throw const ValidationFailure('Unknown repeat rule.');
    }
    if (endDate != null) {
      final end = DateTime(endDate.year, endDate.month, endDate.day);
      final start =
          DateTime(startDate.year, startDate.month, startDate.day);
      if (end.isBefore(start)) {
        throw const ValidationFailure(
            'End date cannot be before the start date.');
      }
    }
  }

  String _requireUserId() {
    final userId = _session.currentUserId;
    if (userId == null) {
      throw const AuthFailure('You must be signed in first.');
    }
    return userId;
  }
}
