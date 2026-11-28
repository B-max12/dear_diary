import 'package:dear_diary/domain/entities/diary_entry_patch.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/diary_sync_harness.dart';

void main() {
  test('clearing category and mood sets them to null', () async {
    await withHarness(online: false, (h) async {
      await h.lookupRepository.ensureDefaultsFor('user-1');
      final moods = await h.lookupRepository.getMoods();

      final entry = await h.repository.create(
        entryDate: DateTime(2026, 8, 24),
        categoryId: 'cat-x',
        moodId: moods.first.id,
      );

      final updated = await h.repository.update(
        entry.id,
        const DiaryEntryPatch(
          categoryId: FieldPatch.clear(),
          moodId: FieldPatch.clear(),
        ),
      );

      expect(updated.categoryId, isNull);
      expect(updated.moodId, isNull);
    });
  });

  test('absent fields remain unchanged', () async {
    await withHarness(online: false, (h) async {
      final entry = await h.repository.create(
        entryDate: DateTime(2026, 8, 24),
        title: 'Stable',
        categoryId: 'cat-x',
      );

      final updated = await h.repository.update(
        entry.id,
        const DiaryEntryPatch(content: FieldPatch.set('new content')),
      );

      expect(updated.title, 'Stable');
      expect(updated.categoryId, 'cat-x');
      expect(updated.content, 'new content');
    });
  });

  test('entryDate patch moves the entry to another day (Task 05 bug fix)',
      () async {
    await withHarness(online: false, (h) async {
      final entry = await h.repository.create(entryDate: DateTime(2026, 8, 24));

      final updated = await h.repository.update(
        entry.id,
        DiaryEntryPatch(
            entryDate: FieldPatch.set(DateTime(2026, 9, 1))),
      );

      expect(updated.entryDate, DateTime(2026, 9, 1));
      expect(await h.repository.getByDate(DateTime(2026, 9, 1)), hasLength(1));
      expect(await h.repository.getByDate(DateTime(2026, 8, 24)), isEmpty);
    });
  });

  test('empty patch is a no-op — the row is not re-marked pending',
      () async {
    await withHarness((h) async {
      final entry =
          await h.repository.create(entryDate: DateTime(2026, 8, 24));
      await h.engine.syncNow();

      final before =
          (await h.db.select(h.db.diaryEntries).getSingle()).syncStatus;
      expect(before, 'synced');

      await h.repository.update(entry.id, const DiaryEntryPatch());

      final after =
          (await h.db.select(h.db.diaryEntries).getSingle()).syncStatus;
      expect(after, 'synced');
    });
  });

  test('content patch recomputes the word count', () async {
    await withHarness(online: false, (h) async {
      final entry = await h.repository.create(
        entryDate: DateTime(2026, 8, 24),
        content: 'one two three',
      );

      final updated = await h.repository.update(
        entry.id,
        const DiaryEntryPatch(content: FieldPatch.set('one two three four')),
      );

      expect(updated.wordCount, 4);
    });
  });
}
