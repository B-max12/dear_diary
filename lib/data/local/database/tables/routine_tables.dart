import 'package:drift/drift.dart';

import 'table_mixins.dart';

/// Recurring routine tasks (spec §32).
@TableIndex(name: 'idx_routine_tasks_user', columns: {#userId})
class RoutineTasks extends Table with JournalColumns {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  TextColumn get title => text()();
  TextColumn get description => text().nullable()();
  /// 'HH:mm' 24-hour format.
  TextColumn get timeOfDay => text().nullable()();
  TextColumn get repeatRule => text().withDefault(const Constant('daily'))();
  /// ISO yyyy-MM-dd.
  TextColumn get startDate => text()();
  TextColumn get endDate => text().nullable()();
  BoolColumn get enabled => boolean().withDefault(const Constant(true))();

  @override
  Set<Column> get primaryKey => {id};
}

/// One completion record per task per day (spec §33).
/// Uniqueness is enforced by the repository layer (Task 14) —
/// Postgres has a partial unique index.
@TableIndex(name: 'idx_routine_completions_user_date', columns: {#userId, #completionDate})
class RoutineCompletions extends Table with JournalColumns {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  TextColumn get taskId => text()();
  /// ISO yyyy-MM-dd.
  TextColumn get completionDate => text()();
  BoolColumn get completed => boolean().withDefault(const Constant(true))();
  DateTimeColumn get completedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}
