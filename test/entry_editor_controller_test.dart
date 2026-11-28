import 'package:dear_diary/presentation/controllers/entry_editor_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/diary_sync_harness.dart';

void main() {
  test('new entry autosaves after the debounce and stays local-first',
      () async {
    await withHarness(online: false, (h) async {
      final controller = EntryEditorController.newEntry(
        repository: h.repository,
        blockRepository: h.entryBlockRepository,
        entryDate: DateTime(2026, 8, 24),
        autosaveDelay: const Duration(milliseconds: 30),
      );

      controller.setTitle('Morning Thoughts');
      controller.setContent('one two three four');
      expect(controller.autosaveState, AutosaveState.unsaved);

      await Future<void>.delayed(const Duration(milliseconds: 250));

      expect(controller.autosaveState, AutosaveState.saved);
      expect(controller.entryId, isNotNull);

      final entry = await h.repository.getById(controller.entryId!);
      expect(entry!.title, 'Morning Thoughts');
      expect(entry.wordCount, 4);

      controller.dispose();
    });
  });

  test('new entry autosaves rich Delta ops and generates entry_blocks',
      () async {
    await withHarness(online: false, (h) async {
      final controller = EntryEditorController.newEntry(
        repository: h.repository,
        blockRepository: h.entryBlockRepository,
        entryDate: DateTime(2026, 8, 24),
        autosaveDelay: const Duration(milliseconds: 30),
      );

      controller.setTitle('Rich Thoughts');
      controller.setDeltaJson([
        {'insert': 'Heading'},
        {
          'insert': '\n',
          'attributes': {'header': 1},
        },
        {'insert': 'First paragraph with rich formatting.\n'},
      ]);
      expect(controller.content, 'Heading\nFirst paragraph with rich formatting.');

      await Future<void>.delayed(const Duration(milliseconds: 250));

      expect(controller.autosaveState, AutosaveState.saved);
      expect(controller.entryId, isNotNull);

      final entry = await h.repository.getById(controller.entryId!);
      expect(entry!.title, 'Rich Thoughts');
      expect(entry.content, 'Heading\nFirst paragraph with rich formatting.');

      final blocks = await h.entryBlockRepository.getByEntryId(controller.entryId!);
      expect(blocks.length, 2);
      expect(blocks[0].blockType, 'heading');
      expect(blocks[1].blockType, 'text');

      controller.dispose();
    });
  });

  test('dispose flushes unsaved changes (crash/exit safety)', () async {
    await withHarness(online: false, (h) async {
      final controller = EntryEditorController.newEntry(
        repository: h.repository,
        blockRepository: h.entryBlockRepository,
        entryDate: DateTime(2026, 8, 24),
        autosaveDelay: const Duration(seconds: 30),
      );

      controller.setTitle('Rapid exit');
      controller.dispose(); // before the debounce fires

      await Future<void>.delayed(const Duration(milliseconds: 200));

      final entries = await h.repository.getAll();
      expect(entries, hasLength(1));
      expect(entries.single.title, 'Rapid exit');
    });
  });

  test('editing an existing entry autosaves updates', () async {
    await withHarness(online: false, (h) async {
      final created = await h.repository.create(
        entryDate: DateTime(2026, 8, 24),
        content: 'original words',
      );

      final controller = EntryEditorController.existing(
        repository: h.repository,
        blockRepository: h.entryBlockRepository,
        entry: created,
        autosaveDelay: const Duration(milliseconds: 30),
      );

      controller.setContent('updated words are here');
      await Future<void>.delayed(const Duration(milliseconds: 250));

      final updated = await h.repository.getById(created.id);
      expect(updated!.content, 'updated words are here');
      expect(updated.wordCount, 4);

      controller.dispose();
    });
  });

  test('rapid changes coalesce into a single row', () async {
    await withHarness(online: false, (h) async {
      final controller = EntryEditorController.newEntry(
        repository: h.repository,
        blockRepository: h.entryBlockRepository,
        entryDate: DateTime(2026, 8, 24),
        autosaveDelay: const Duration(milliseconds: 60),
      );

      controller.setTitle('a');
      controller.setTitle('b');
      controller.setTitle('final title');
      await Future<void>.delayed(const Duration(milliseconds: 300));

      final entries = await h.repository.getAll();
      expect(entries, hasLength(1));
      expect(entries.single.title, 'final title');

      controller.dispose();
    });
  });

  test('delete soft-deletes the entry and blocks', () async {
    await withHarness(online: false, (h) async {
      final created = await h.repository.create(
        entryDate: DateTime(2026, 8, 24),
        title: 'Doomed',
      );
      final controller = EntryEditorController.existing(
        repository: h.repository,
        blockRepository: h.entryBlockRepository,
        entry: created,
      );

      await controller.delete();

      expect(await h.repository.getById(created.id), isNull);
      final rows = await h.db.select(h.db.diaryEntries).get();
      expect(rows.single.deletedAt, isNotNull); // kept for Trash/restore
    });
  });
}
