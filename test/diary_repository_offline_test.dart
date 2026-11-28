import 'package:flutter_test/flutter_test.dart';

import 'package:dear_diary/core/constants/app_constants.dart';
import 'package:dear_diary/data/sync/sync_engine.dart';
import 'package:dear_diary/domain/entities/diary_entry_patch.dart';

import 'helpers/diary_sync_harness.dart';

void main() {
  test('offline create: saved locally, marked pending, cloud untouched',
      () async {
    await withHarness(online: false, (h) async {
      final entry = await h.repository.create(
        entryDate: DateTime(2026, 8, 24),
        title: 'Morning Thoughts',
        content: 'Today was a strange day.',
      );

      expect(entry.wordCount, 5);

      final rows = await h.db.select(h.db.diaryEntries).get();
      expect(rows, hasLength(1));
      expect(rows.single.syncStatus, AppConstants.syncStatusPending);

      expect(h.cloud.rowsOf('diary_entries'), isEmpty);
      expect(h.engine.state, SyncState.offline);
    });
  });

  test('offline update: recomputes word count and stays pending', () async {
    await withHarness(online: false, (h) async {
      final entry = await h.repository.create(
        entryDate: DateTime(2026, 8, 24),
        content: 'one two three',
      );
      final updated = await h.repository.update(
        entry.id,
        const DiaryEntryPatch(
            content: FieldPatch.set('one two three four five')),
      );

      expect(updated.wordCount, 5);

      final row = await h.db.select(h.db.diaryEntries).getSingle();
      expect(row.syncStatus, AppConstants.syncStatusPending);
      expect(h.cloud.rowsOf('diary_entries'), isEmpty);
    });
  });

  test('soft delete hides entry and stays pending until synced', () async {
    await withHarness(online: false, (h) async {
      final entry = await h.repository.create(entryDate: DateTime(2026, 8, 24));
      await h.repository.delete(entry.id);

      expect(await h.repository.getById(entry.id), isNull);
      // Row still exists locally (for future Trash/restore).
      final rows = await h.db.select(h.db.diaryEntries).get();
      expect(rows.single.deletedAt, isNotNull);
      expect(rows.single.syncStatus, AppConstants.syncStatusPending);
    });
  });

  test('getByDate returns multiple entries of one day (spec §11)', () async {
    await withHarness(online: false, (h) async {
      final date = DateTime(2026, 8, 24);
      await h.repository.create(entryDate: date, title: 'Morning');
      await h.repository.create(entryDate: date, title: 'Evening');
      await h.repository
          .create(entryDate: DateTime(2026, 8, 25), title: 'Next day');

      final sameDay = await h.repository.getByDate(date);
      expect(sameDay, hasLength(2));
    });
  });

  test('watchByDate emits after create', () async {
    await withHarness(online: false, (h) async {
      final date = DateTime(2026, 8, 24);
      final received = <List<dynamic>>[];
      final sub = h.repository.watchByDate(date).listen(received.add);
      await h.settle();

      await h.repository.create(entryDate: date, title: 'A');
      await h.settle();

      expect(received.last, hasLength(1));
      await sub.cancel();
    });
  });
}
