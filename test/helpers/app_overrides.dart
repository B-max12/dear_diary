import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:dear_diary/core/startup/app_bootstrap.dart';
import 'package:dear_diary/data/local/database/app_database.dart';
import 'package:dear_diary/domain/entities/user_profile.dart';
import 'package:dear_diary/presentation/providers/app_providers.dart';
import 'package:dear_diary/presentation/providers/bootstrap_provider.dart';
import 'package:dear_diary/core/utils/session_reader.dart';
import 'package:dear_diary/presentation/providers/audio_providers.dart';
import 'package:dear_diary/presentation/providers/diary_providers.dart';
import 'package:dear_diary/presentation/providers/media_providers.dart';
import 'package:dear_diary/presentation/providers/session_provider.dart';
import 'package:dear_diary/data/sync/sync_engine.dart';
import 'package:dear_diary/presentation/providers/sync_providers.dart';

import '../fakes/fake_audio_services.dart';
import '../fakes/fake_cloud_data_source.dart';
import '../fakes/fake_connectivity_service.dart';

/// Overrides for widget tests: real in-memory database + offline fake
/// cloud/network + a signed-in test user + mock preferences + temp
/// media directory.
class AppTestOverrides {
  AppTestOverrides({this.displayName = 'Aisha'}) {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    db = AppDatabase.forTesting(NativeDatabase.memory());
    cloud = FakeCloudDataSource(authenticated: false);
    connectivity = FakeConnectivityService(online: false);
    syncEngine = SyncEngine(
      cloud: cloud,
      connectivity: connectivity,
      debounce: Duration.zero,
    );
    mediaDirectory = Directory.systemTemp.createTempSync('dd_media_ui');
  }

  final String displayName;
  late final AppDatabase db;
  late final FakeCloudDataSource cloud;
  late final FakeConnectivityService connectivity;
  late final SyncEngine syncEngine;
  late final Directory mediaDirectory;

  List<Override> get overrides => [
        appDatabaseProvider.overrideWithValue(db),
        cloudDataSourceProvider.overrideWithValue(cloud),
        connectivityServiceProvider.overrideWithValue(connectivity),
        syncEngineProvider.overrideWithValue(syncEngine),
        mediaDirectoryProvider.overrideWith((ref) async => mediaDirectory),
        bootstrapProvider.overrideWith(
            (ref) async => AppStartupState.ready),
        sessionReaderProvider
            .overrideWithValue(SessionReader(() => 'u-1')),
        sessionProvider.overrideWith((ref) async* {
          yield UserProfile(
            id: 'u-1',
            email: 'test@dear.diary',
            displayName: displayName,
          );
        }),
        audioPlaybackServiceFactoryProvider
            .overrideWithValue(() => FakeAudioPlaybackService()),
        audioRecorderServiceProvider
            .overrideWithValue(FakeAudioRecorderService()),
      ];

  Future<void> dispose() async {
    syncEngine.dispose();
    await db.close();
    cloud.dispose();
    connectivity.dispose();
    if (mediaDirectory.existsSync()) {
      mediaDirectory.deleteSync(recursive: true);
    }
    await Future<void>.delayed(Duration.zero);
  }
}
