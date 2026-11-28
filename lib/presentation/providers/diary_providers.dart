import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/session_reader.dart';
import '../../data/local/datasources/diary_local_data_source.dart';
import '../../data/local/datasources/entry_block_local_data_source.dart';
import '../../data/repositories/diary_repository_impl.dart';
import '../../data/repositories/entry_block_repository_impl.dart';
import '../../data/sync/diary_puller.dart';
import '../../domain/entities/diary_entry.dart';
import '../../domain/repositories/diary_repository.dart';
import '../../domain/repositories/entry_block_repository.dart';
import 'app_providers.dart';
import 'lookup_providers.dart';
import 'session_provider.dart';
import 'sync_providers.dart';

/// Reads the current user id at call time, so repository instances stay
/// stable across login/logout.
final Provider<SessionReader> sessionReaderProvider =
    Provider<SessionReader>((ref) {
  return SessionReader(() => ref.read(sessionProvider).value?.id);
});

/// Diary repository — local-first, offline-first.
final Provider<DiaryRepository> diaryRepositoryProvider =
    Provider<DiaryRepository>((ref) {
  final engine = ref.watch(syncEngineProvider);

  // Lookups (categories/moods) MUST be registered with the sync engine
  // BEFORE diary entries — cloud foreign keys require parents first.
  ref.watch(lookupRepositoryProvider);

  final repository = DiaryRepositoryImpl(
    local: DiaryLocalDataSource(ref.watch(appDatabaseProvider)),
    cloud: ref.watch(cloudDataSourceProvider),
    session: ref.watch(sessionReaderProvider),
    trigger: engine,
  );

  engine.register(repository);

  // Register the PULLER with conflict detection (cloud → local, Task 25).
  engine.registerPuller(DiaryPuller(
    cloud: ref.watch(cloudDataSourceProvider),
    local: DiaryLocalDataSource(ref.watch(appDatabaseProvider)),
    currentUserId: () => ref.read(sessionProvider).value?.id,
    conflictStore: engine.conflictStore,
  ));

  return repository;
});

/// Entry-block repository — registered AFTER diary so cloud FK
/// (entry_blocks.entry_id → diary_entries.id) is satisfied.
final Provider<EntryBlockRepository> entryBlockRepositoryProvider =
    Provider<EntryBlockRepository>((ref) {
  final engine = ref.watch(syncEngineProvider);

  // Force diary repo to register first.
  ref.watch(diaryRepositoryProvider);

  final repository = EntryBlockRepositoryImpl(
    local: EntryBlockLocalDataSource(ref.watch(appDatabaseProvider)),
    cloud: ref.watch(cloudDataSourceProvider),
    session: ref.watch(sessionReaderProvider),
    trigger: engine,
  );

  engine.register(repository);
  return repository;
});

/// Stream of all active diary entries.
final StreamProvider<List<DiaryEntry>> diaryEntriesStreamProvider =
    StreamProvider<List<DiaryEntry>>((ref) {
  final repository = ref.watch(diaryRepositoryProvider);
  return repository.watchAll();
});

