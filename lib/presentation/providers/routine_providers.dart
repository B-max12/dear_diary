import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/local/datasources/routine_local_data_source.dart';
import '../../data/repositories/routine_repository_impl.dart';
import '../../domain/entities/routine_completion.dart';
import '../../domain/entities/routine_task.dart';
import '../../domain/repositories/routine_repository.dart';
import 'app_providers.dart';
import 'diary_providers.dart';
import 'media_providers.dart';
import 'session_provider.dart';
import 'sync_providers.dart';

/// Routine repository — registered LAST with the sync engine
/// (push order: … → entries → blocks → media → routine; tasks before
/// completions inside the pusher — cloud FK order).
final Provider<RoutineRepository> routineRepositoryProvider =
    Provider<RoutineRepository>((ref) {
  final engine = ref.watch(syncEngineProvider);
  ref.watch(mediaRepositoryProvider); // ordering guarantee

  final repository = RoutineRepositoryImpl(
    local: RoutineLocalDataSource(ref.watch(appDatabaseProvider)),
    cloud: ref.watch(cloudDataSourceProvider),
    session: ref.watch(sessionReaderProvider),
    trigger: engine,
  );

  engine.register(repository);
  return repository;
});

/// Active tasks, ordered by time then title.
final routineTasksProvider =
    StreamProvider.autoDispose<List<RoutineTask>>((ref) {
  ref.watch(sessionProvider);
  return ref.watch(routineRepositoryProvider).watchTasks();
});

/// The selected date (normalized to day). Today by default.
final routineSelectedDateProvider =
    NotifierProvider.autoDispose<RoutineSelectedDateController, DateTime>(
        RoutineSelectedDateController.new);

class RoutineSelectedDateController extends Notifier<DateTime> {
  @override
  DateTime build() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  void setDate(DateTime date) => state = date;
}


/// ALL completion rows (the screen filters month/date client-side —
/// streaks need history beyond the current month).
final routineCompletionsProvider =
    StreamProvider.autoDispose<List<RoutineCompletion>>((ref) {
  ref.watch(sessionProvider);
  return ref.watch(routineRepositoryProvider).watchCompletions();
});
