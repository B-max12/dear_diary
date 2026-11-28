import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/local/datasources/lookup_local_data_source.dart';
import '../../data/repositories/lookup_repository_impl.dart';
import '../../domain/repositories/lookup_repository.dart';
import 'app_providers.dart';
import 'diary_providers.dart' show sessionReaderProvider;
import 'session_provider.dart';
import 'sync_providers.dart';

/// Lookup repository (categories & moods) — local-first + sync pusher.
///
/// REGISTERED WITH THE SYNC ENGINE BEFORE the diary repository
/// (cloud FK integrity: categories/moods must exist before entries).
final Provider<LookupRepository> lookupRepositoryProvider =
    Provider<LookupRepository>((ref) {
  final engine = ref.watch(syncEngineProvider);

  final repository = LookupRepositoryImpl(
    local: LookupLocalDataSource(ref.watch(appDatabaseProvider)),
    cloud: ref.watch(cloudDataSourceProvider),
    session: ref.watch(sessionReaderProvider),
    trigger: engine,
  );

  engine.register(repository);
  return repository;
});

/// Idempotently ensures default categories & moods exist for the
/// signed-in user and re-announces them to the sync engine.
/// Screens watch this to kick seeding off.
final FutureProvider<void> lookupSeedingProvider =
    FutureProvider<void>((ref) async {
  final session = await ref.watch(sessionProvider.future);
  if (session == null) return;
  await ref
      .watch(lookupRepositoryProvider)
      .ensureDefaultsFor(session.id);
});
