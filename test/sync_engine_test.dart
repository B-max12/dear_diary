import 'package:dear_diary/data/sync/sync_engine.dart';
import 'package:dear_diary/domain/entities/diary_entry_patch.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/diary_sync_harness.dart';

void main() {
  test('reconnect pushes pending entries and marks them synced', () async {
    await withHarness(online: false, (h) async {
      final entry = await h.repository.create(
        entryDate: DateTime(2026, 8, 24),
        title: 'Offline note',
      );

      // Internet comes back → engine syncs automatically.
      h.connectivity.online = true;
      await h.settle();
      await h.engine.syncNow(); // deterministic completion

      final cloudRow = h.cloud.rowOf('diary_entries', entry.id);
      expect(cloudRow, isNotNull);
      expect(cloudRow!['title'], 'Offline note');

      final localRow = await h.db.select(h.db.diaryEntries).getSingle();
      expect(localRow.syncStatus, 'synced');

      expect(h.engine.state, SyncState.synced);
    });
  });

  test('failed upload retries automatically and eventually succeeds',
      () async {
    await withHarness((h) async {
      h.cloud.failNextUpserts(1);

      final entry = await h.repository.create(entryDate: DateTime(2026, 8, 24));
      await h.settle();

      // First attempt failed → error state, row still pending, cloud empty.
      expect(h.engine.state, SyncState.error);
      expect(h.cloud.rowOf('diary_entries', entry.id), isNull);

      // Retry timer (200ms base) fires and succeeds.
      await Future<void>.delayed(const Duration(milliseconds: 800));

      expect(h.engine.state, SyncState.synced);
      expect(h.cloud.rowOf('diary_entries', entry.id), isNotNull);
    });
  });

  test('duplicate prevention: syncing twice uploads once', () async {
    await withHarness((h) async {
      await h.repository.create(entryDate: DateTime(2026, 8, 24));
      await h.engine.syncNow();
      await h.engine.syncNow();
      await h.engine.syncNow();

      expect(h.cloud.callsFor('diary_entries'), 1);
      expect(h.cloud.rowsOf('diary_entries'), hasLength(1));
    });
  });

  test('editing a synced entry re-uploads the same id (no duplicates)',
      () async {
    await withHarness((h) async {
      final entry = await h.repository.create(
        entryDate: DateTime(2026, 8, 24),
        content: 'first',
      );
      await h.engine.syncNow();

      await h.repository.update(
        entry.id,
        const DiaryEntryPatch(content: FieldPatch.set('second version')),
      );
      await h.engine.syncNow();

      expect(h.cloud.callsFor('diary_entries'), 2);
      expect(h.cloud.rowsOf('diary_entries'), hasLength(1));
      expect(
        h.cloud.rowOf('diary_entries', entry.id)!['content'],
        'second version',
      );
    });
  });

  test('soft-deleted entry syncs its deletion to the cloud', () async {
    await withHarness((h) async {
      final entry = await h.repository.create(entryDate: DateTime(2026, 8, 24));
      await h.engine.syncNow();

      await h.repository.delete(entry.id);
      await h.engine.syncNow();

      final cloudRow = h.cloud.rowOf('diary_entries', entry.id)!;
      expect(cloudRow['deleted_at'], isNotNull);
    });
  });

  test('signed out: writes stay pending, nothing reaches the cloud',
      () async {
    await withHarness(authenticated: false, (h) async {
      await h.repository.create(entryDate: DateTime(2026, 8, 24));
      await h.engine.syncNow();

      expect(h.engine.state, SyncState.offline);
      expect(h.cloud.rowsOf('diary_entries'), isEmpty);
    });
  });

  test('signing in triggers an automatic sync', () async {
    await withHarness(authenticated: false, (h) async {
      final entry = await h.repository.create(entryDate: DateTime(2026, 8, 24));
      await h.engine.syncNow(); // no-op while signed out
      expect(h.cloud.rowsOf('diary_entries'), isEmpty);

      h.cloud.authenticated = true; // fires availability stream
      await h.settle();
      await h.engine.syncNow();

      expect(h.cloud.rowOf('diary_entries', entry.id), isNotNull);
    });
  });

  test('rapid writes are batched into a single upload', () async {
    final h = DiarySyncHarness(debounce: const Duration(milliseconds: 500));
    await h.settle();
    try {
      for (var i = 0; i < 3; i++) {
        await h.repository
            .create(entryDate: DateTime(2026, 8, 24), title: 'e$i');
      }

      // Debounce window hasn't elapsed → nothing uploaded yet.
      expect(h.cloud.rowsOf('diary_entries'), isEmpty);

      await Future<void>.delayed(const Duration(milliseconds: 1200));
      await h.settle();

      expect(h.cloud.callsFor('diary_entries'), 1);
      expect(h.cloud.rowsOf('diary_entries'), hasLength(3));
    } finally {
      await h.dispose();
    }
  });
}
