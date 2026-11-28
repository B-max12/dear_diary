import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dear_diary/core/constants/app_constants.dart';
import 'package:dear_diary/core/startup/app_bootstrap.dart';
import 'package:dear_diary/data/local/database/app_database.dart';
import 'package:dear_diary/domain/entities/user_profile.dart';
import 'package:dear_diary/presentation/providers/app_providers.dart';
import 'package:dear_diary/presentation/providers/bootstrap_provider.dart';
import 'package:dear_diary/presentation/providers/diary_providers.dart';
import 'package:dear_diary/presentation/providers/session_provider.dart';
import 'package:dear_diary/presentation/providers/sync_providers.dart';

import 'fakes/fake_cloud_data_source.dart';
import 'fakes/fake_connectivity_service.dart';

void main() {
  test('full provider wiring creates entries while offline', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final cloud = FakeCloudDataSource(authenticated: false);
    final connectivity = FakeConnectivityService(online: false);

    final container = ProviderContainer(overrides: [
      appDatabaseProvider.overrideWithValue(db),
      cloudDataSourceProvider.overrideWithValue(cloud),
      connectivityServiceProvider.overrideWithValue(connectivity),
      bootstrapProvider.overrideWith(
          (ref) async => AppStartupState.readyOffline),
      sessionProvider.overrideWith((ref) async* {
        await ref.watch(bootstrapProvider.future);
        yield const UserProfile(id: 'u-1', email: 'a@b.c', displayName: 'A');
      }),
    ]);
    addTearDown(container.dispose);
    addTearDown(db.close);
    addTearDown(cloud.dispose);
    addTearDown(connectivity.dispose);

    // Wait for the session before writing (offline session restore).
    container.listen(sessionProvider, (_, __) {});
    await container.read(sessionProvider.future);

    final repo = container.read(diaryRepositoryProvider);
    final entry =
        await repo.create(entryDate: DateTime(2026, 8, 24), title: 'Offline');

    expect(entry.userId, 'u-1');

    final rows = await db.select(db.diaryEntries).get();
    expect(rows.single.syncStatus, AppConstants.syncStatusPending);
    expect(cloud.rowsOf('diary_entries'), isEmpty);
  });
}
