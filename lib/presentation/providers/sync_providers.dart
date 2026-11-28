import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/remote/supabase/cloud_data_source.dart';
import '../../data/sync/connectivity_service.dart';
import '../../data/sync/sync_engine.dart';

/// Network reachability (connectivity_plus behind an interface).
final Provider<ConnectivityService> connectivityServiceProvider =
    Provider<ConnectivityService>((ref) {
  final service = ConnectivityPlusService();
  ref.onDispose(service.dispose);
  return service;
});

/// The journal stays on device. Drive snapshots are explicitly requested by the writer.
final Provider<CloudDataSource> cloudDataSourceProvider =
    Provider<CloudDataSource>((ref) => const DisabledCloudDataSource());

/// The single sync engine instance.
final Provider<SyncEngine> syncEngineProvider = Provider<SyncEngine>((ref) {
  final engine = SyncEngine(
    cloud: ref.watch(cloudDataSourceProvider),
    connectivity: ref.watch(connectivityServiceProvider),
  );
  engine.start();
  ref.onDispose(engine.dispose);
  return engine;
});

/// Sync state for the UI (offline / pending / syncing / synced / error).
final StreamProvider<SyncState> syncStateProvider =
    StreamProvider<SyncState>((ref) {
  return ref.watch(syncEngineProvider).stateStream;
});
