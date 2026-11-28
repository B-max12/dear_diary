import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/local/datasources/private_letter_local_data_source.dart';
import '../../data/repositories/private_letter_repository_impl.dart';
import '../../domain/entities/private_letter.dart';
import '../../domain/repositories/private_letter_repository.dart';
import 'app_providers.dart';
import 'diary_providers.dart';
import 'reflection_providers.dart';
import 'session_provider.dart';
import 'sync_providers.dart';

/// Private letter vault — registered LAST in sync order.
/// ISOLATED from diary features by table separation (spec Task 17).
final Provider<PrivateLetterRepository> privateLetterRepositoryProvider =
    Provider<PrivateLetterRepository>((ref) {
  final engine = ref.watch(syncEngineProvider);
  ref.watch(reflectionRepositoryProvider); // ordering guarantee

  final repository = PrivateLetterRepositoryImpl(
    local: PrivateLetterLocalDataSource(ref.watch(appDatabaseProvider)),
    cloud: ref.watch(cloudDataSourceProvider),
    session: ref.watch(sessionReaderProvider),
    trigger: engine,
  );

  engine.register(repository);
  return repository;
});

/// All letters (non-archived), newest first.
final lettersProvider =
    StreamProvider.autoDispose<List<PrivateLetter>>((ref) {
  ref.watch(sessionProvider);
  return ref.watch(privateLetterRepositoryProvider).watchAll();
});
