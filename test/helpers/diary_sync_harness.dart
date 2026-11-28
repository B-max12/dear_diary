import 'dart:io';

import 'package:drift/native.dart';

import 'package:dear_diary/core/utils/session_reader.dart';
import 'package:dear_diary/data/local/database/app_database.dart';
import 'package:dear_diary/data/local/datasources/diary_local_data_source.dart';
import 'package:dear_diary/data/local/datasources/entry_block_local_data_source.dart';
import 'package:dear_diary/data/local/datasources/lookup_local_data_source.dart';
import 'package:dear_diary/data/local/datasources/media_local_data_source.dart';
import 'package:dear_diary/data/local/files/media_file_service.dart';
import 'package:dear_diary/data/repositories/diary_repository_impl.dart';
import 'package:dear_diary/data/repositories/entry_block_repository_impl.dart';
import 'package:dear_diary/data/repositories/lookup_repository_impl.dart';
import 'package:dear_diary/data/repositories/media_repository_impl.dart';
import 'package:dear_diary/data/repositories/statistics_repository_impl.dart';
import 'package:dear_diary/data/sync/sync_engine.dart';

import '../fakes/fake_cloud_data_source.dart';
import '../fakes/fake_connectivity_service.dart';

/// Wires a real in-memory database + real SyncEngine + fake cloud/network
/// + a real temp media directory.
class DiarySyncHarness {
  DiarySyncHarness({
    bool online = true,
    bool authenticated = true,
    this.debounce = Duration.zero,
    Duration retryBase = const Duration(milliseconds: 200),
  }) {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    cloud = FakeCloudDataSource(authenticated: authenticated);
    connectivity = FakeConnectivityService(online: online);
    engine = SyncEngine(
      cloud: cloud,
      connectivity: connectivity,
      debounce: debounce,
      retryBase: retryBase,
      retryMax: retryBase,
    );

    // Registration order = push order (cloud FK integrity):
    // lookups → diary entries → entry blocks → media.
    lookupRepository = LookupRepositoryImpl(
      local: LookupLocalDataSource(db),
      cloud: cloud,
      session: SessionReader(() => 'user-1'),
      trigger: engine,
    );
    engine.register(lookupRepository);

    repository = DiaryRepositoryImpl(
      local: DiaryLocalDataSource(db),
      cloud: cloud,
      session: SessionReader(() => 'user-1'),
      trigger: engine,
    );
    engine.register(repository);

    blockRepository = EntryBlockRepositoryImpl(
      local: EntryBlockLocalDataSource(db),
      cloud: cloud,
      session: SessionReader(() => 'user-1'),
      trigger: engine,
    );
    engine.register(blockRepository);

    mediaDirectory = Directory.systemTemp.createTempSync('dd_media_sync');
    mediaRepository = MediaRepositoryImpl(
      local: MediaLocalDataSource(db),
      cloud: cloud,
      session: SessionReader(() => 'user-1'),
      trigger: engine,
      files: MediaFileService(baseDirResolver: () async => mediaDirectory),
    );
    engine.register(mediaRepository);

    // Read-only analytics (not a sync pusher).
    statisticsRepository = StatisticsRepositoryImpl(
      diaryLocal: DiaryLocalDataSource(db),
      mediaLocal: MediaLocalDataSource(db),
      session: SessionReader(() => 'user-1'),
    );

    engine.start();
  }

  final Duration debounce;

  late final AppDatabase db;
  late final FakeCloudDataSource cloud;
  late final FakeConnectivityService connectivity;
  late final SyncEngine engine;
  late final LookupRepositoryImpl lookupRepository;
  late final DiaryRepositoryImpl repository;
  late final EntryBlockRepositoryImpl blockRepository;
  EntryBlockRepositoryImpl get entryBlockRepository => blockRepository;
  late final MediaRepositoryImpl mediaRepository;
  late final StatisticsRepositoryImpl statisticsRepository;
  late final Directory mediaDirectory;

  /// Lets timers / stream events settle.
  Future<void> settle() async {
    for (var i = 0; i < 10; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  Future<void> dispose() async {
    await engine.dispose();
    await db.close();
    cloud.dispose();
    connectivity.dispose();
    if (mediaDirectory.existsSync()) {
      mediaDirectory.deleteSync(recursive: true);
    }
  }
}

/// Convenience: builds the harness and closes it after the body runs.
Future<void> withHarness(
  Future<void> Function(DiarySyncHarness h) body, {
  bool online = true,
  bool authenticated = true,
  Duration debounce = Duration.zero,
}) async {
  final h = DiarySyncHarness(
    online: online,
    authenticated: authenticated,
    debounce: debounce,
  );
  try {
    await body(h);
  } finally {
    await h.dispose();
  }
}
