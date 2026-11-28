import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/local/datasources/diary_local_data_source.dart';
import '../../domain/entities/sync_conflict.dart';
import '../../services/sync/conflict_resolver.dart';
import 'app_providers.dart';
import 'diary_providers.dart';
import 'sync_providers.dart';

/// Conflicts detected during sync (spec §75).
final Provider<List<SyncConflict>> syncConflictsProvider =
    Provider<List<SyncConflict>>((ref) {
  return ref.watch(syncEngineProvider).conflictStore.conflicts;
});

/// The conflict resolver (applies user's choice — spec §75).
final Provider<ConflictResolver> conflictResolverProvider =
    Provider<ConflictResolver>((ref) {
  final engine = ref.watch(syncEngineProvider);
  final sessionReader = ref.watch(sessionReaderProvider);

  return ConflictResolver(
    conflictStore: engine.conflictStore,
    engine: engine,
    local: DiaryLocalDataSource(ref.watch(appDatabaseProvider)),
    currentUserId: () => sessionReader.currentUserId,
  );
});
