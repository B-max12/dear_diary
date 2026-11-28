import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/local/datasources/reflection_local_data_source.dart';
import '../../data/repositories/reflection_repository_impl.dart';
import '../../domain/repositories/reflection_repository.dart';
import 'app_providers.dart';
import 'diary_providers.dart';
import 'routine_providers.dart';
import 'sync_providers.dart';

/// Reflection repository provider — registered with the sync engine.
final Provider<ReflectionRepository> reflectionRepositoryProvider =
    Provider<ReflectionRepository>((ref) {
  final engine = ref.watch(syncEngineProvider);
  ref.watch(routineRepositoryProvider); // ordering guarantee

  final repository = ReflectionRepositoryImpl(
    local: ReflectionLocalDataSource(ref.watch(appDatabaseProvider)),
    cloud: ref.watch(cloudDataSourceProvider),
    session: ref.watch(sessionReaderProvider),
    trigger: engine,
  );

  engine.register(repository);
  return repository;
});

final Provider<ReflectionLocalDataSource> reflectionLocalDataSourceProvider =
    Provider<ReflectionLocalDataSource>((ref) {
  return ReflectionLocalDataSource(ref.watch(appDatabaseProvider));
});

