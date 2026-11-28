import 'package:drift/drift.dart' show Value;

import '../../core/constants/app_constants.dart';
import '../../core/utils/date_iso.dart';
import '../../domain/entities/routine_completion.dart';
import '../../domain/entities/routine_task.dart';
import '../local/database/app_database.dart' as local;

/// Drift row ↔ domain entity ↔ cloud JSON for routines.
abstract final class RoutineMappers {
  static RoutineTask toTaskDomain(local.RoutineTask row) => RoutineTask(
        id: row.id,
        userId: row.userId,
        title: row.title,
        description: row.description,
        timeOfDay: row.timeOfDay,
        repeatRule: row.repeatRule,
        startDate: DateIso.parse(row.startDate),
        endDate:
            row.endDate == null ? null : DateIso.parse(row.endDate!),
        enabled: row.enabled,
        createdAt: row.createdAt,
        updatedAt: row.updatedAt,
      );

  static RoutineCompletion toCompletionDomain(
          local.RoutineCompletion row) =>
      RoutineCompletion(
        id: row.id,
        userId: row.userId,
        taskId: row.taskId,
        date: DateIso.parse(row.completionDate),
        completed: row.completed,
        completedAt: row.completedAt,
      );

  static Map<String, dynamic> taskCloudJson(local.RoutineTask row) =>
      <String, dynamic>{
        'id': row.id,
        'user_id': row.userId,
        'title': row.title,
        'description': row.description,
        'time_of_day': row.timeOfDay,
        'repeat_rule': row.repeatRule,
        'start_date': row.startDate,
        'end_date': row.endDate,
        'enabled': row.enabled,
        'created_at': row.createdAt.toUtc().toIso8601String(),
        'updated_at': row.updatedAt.toUtc().toIso8601String(),
        'deleted_at': row.deletedAt?.toUtc().toIso8601String(),
      };

  static Map<String, dynamic> completionCloudJson(
          local.RoutineCompletion row) =>
      <String, dynamic>{
        'id': row.id,
        'user_id': row.userId,
        'task_id': row.taskId,
        'completion_date': row.completionDate,
        'completed': row.completed,
        'completed_at': row.completedAt?.toUtc().toIso8601String(),
        'created_at': row.createdAt.toUtc().toIso8601String(),
        'updated_at': row.updatedAt.toUtc().toIso8601String(),
        'deleted_at': row.deletedAt?.toUtc().toIso8601String(),
      };

  static local.RoutineTasksCompanion taskFromCloudJson(
          Map<String, dynamic> json) =>
      local.RoutineTasksCompanion(
        id: Value(json['id'] as String),
        userId: Value(json['user_id'] as String),
        title: Value(json['title'] as String),
        description: Value(json['description'] as String?),
        timeOfDay: Value(json['time_of_day'] as String?),
        repeatRule: Value((json['repeat_rule'] as String?) ?? 'daily'),
        startDate: Value(json['start_date'] as String),
        endDate: Value(json['end_date'] as String?),
        enabled: Value((json['enabled'] as bool?) ?? true),
        createdAt: Value(DateTime.parse(json['created_at'] as String)),
        updatedAt: Value(DateTime.parse(json['updated_at'] as String)),
        deletedAt: Value(json['deleted_at'] == null
            ? null
            : DateTime.parse(json['deleted_at'] as String)),
        syncStatus: const Value(AppConstants.syncStatusSynced),
      );

  static local.RoutineCompletionsCompanion completionFromCloudJson(
          Map<String, dynamic> json) =>
      local.RoutineCompletionsCompanion(
        id: Value(json['id'] as String),
        userId: Value(json['user_id'] as String),
        taskId: Value(json['task_id'] as String),
        completionDate: Value(json['completion_date'] as String),
        completed: Value((json['completed'] as bool?) ?? true),
        completedAt: Value(json['completed_at'] == null
            ? null
            : DateTime.parse(json['completed_at'] as String)),
        createdAt: Value(DateTime.parse(json['created_at'] as String)),
        updatedAt: Value(DateTime.parse(json['updated_at'] as String)),
        deletedAt: Value(json['deleted_at'] == null
            ? null
            : DateTime.parse(json['deleted_at'] as String)),
        syncStatus: const Value(AppConstants.syncStatusSynced),
      );
}
