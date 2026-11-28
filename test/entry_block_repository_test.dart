import 'package:dear_diary/core/utils/app_uuid.dart';
import 'package:dear_diary/domain/entities/entry_block.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/diary_sync_harness.dart';

void main() {
  group('EntryBlockRepositoryImpl', () {
    test('replaceAll inserts blocks with correct positions', () async {
      await withHarness((h) async {
        // Create a diary entry first.
        final entry = await h.repository.create(
          entryDate: DateTime(2025, 6, 1),
          content: 'test',
        );

        final blocks = [
          EntryBlock(
            id: AppUuid.generate(),
            userId: 'user-1',
            entryId: entry.id,
            blockType: 'heading',
            position: 0,
            content: '[{"insert":"Title"},{"insert":"\\n","attributes":{"header":1}}]',
          ),
          EntryBlock(
            id: AppUuid.generate(),
            userId: 'user-1',
            entryId: entry.id,
            blockType: 'text',
            position: 1,
            content: '[{"insert":"Body text\\n"}]',
          ),
        ];

        await h.entryBlockRepository.replaceAll(entry.id, blocks);

        final fetched = await h.entryBlockRepository.getByEntryId(entry.id);
        expect(fetched.length, 2);
        expect(fetched[0].blockType, 'heading');
        expect(fetched[0].position, 0);
        expect(fetched[1].blockType, 'text');
        expect(fetched[1].position, 1);
      });
    });

    test('replaceAll replaces existing blocks atomically', () async {
      await withHarness((h) async {
        final entry = await h.repository.create(
          entryDate: DateTime(2025, 6, 1),
          content: 'test',
        );

        // Insert initial blocks.
        await h.entryBlockRepository.replaceAll(entry.id, [
          EntryBlock(
            id: AppUuid.generate(),
            userId: 'user-1',
            entryId: entry.id,
            blockType: 'text',
            position: 0,
            content: '[{"insert":"Old\\n"}]',
          ),
        ]);
        expect((await h.entryBlockRepository.getByEntryId(entry.id)).length, 1);

        // Replace with two new blocks.
        await h.entryBlockRepository.replaceAll(entry.id, [
          EntryBlock(
            id: AppUuid.generate(),
            userId: 'user-1',
            entryId: entry.id,
            blockType: 'heading',
            position: 0,
            content: '[{"insert":"New Title"},{"insert":"\\n","attributes":{"header":1}}]',
          ),
          EntryBlock(
            id: AppUuid.generate(),
            userId: 'user-1',
            entryId: entry.id,
            blockType: 'text',
            position: 1,
            content: '[{"insert":"New body\\n"}]',
          ),
        ]);

        final fetched = await h.entryBlockRepository.getByEntryId(entry.id);
        expect(fetched.length, 2);
        expect(fetched[0].blockType, 'heading');
      });
    });

    test('pushPending uploads blocks to cloud', () async {
      await withHarness(online: false, (h) async {
        final entry = await h.repository.create(
          entryDate: DateTime(2025, 6, 1),
          content: 'test',
        );

        await h.entryBlockRepository.replaceAll(entry.id, [
          EntryBlock(
            id: AppUuid.generate(),
            userId: 'user-1',
            entryId: entry.id,
            blockType: 'text',
            position: 0,
            content: '[{"insert":"Synced text\\n"}]',
          ),
        ]);

        // Push diary first (FK order), then blocks.
        await h.repository.pushPending();
        final pushed = await h.entryBlockRepository.pushPending();
        expect(pushed, 1);
        final cloudRows = h.cloud.rowsOf('entry_blocks');
        expect(cloudRows, hasLength(1));
      });
    });

    test('deleteByEntryId soft-deletes all blocks', () async {
      await withHarness((h) async {
        final entry = await h.repository.create(
          entryDate: DateTime(2025, 6, 1),
          content: 'test',
        );

        await h.entryBlockRepository.replaceAll(entry.id, [
          EntryBlock(
            id: AppUuid.generate(),
            userId: 'user-1',
            entryId: entry.id,
            blockType: 'text',
            position: 0,
            content: '[{"insert":"Will be deleted\\n"}]',
          ),
        ]);

        await h.entryBlockRepository.deleteByEntryId(entry.id);

        // getByEntryId filters by deletedAt.isNull — should be empty.
        final fetched = await h.entryBlockRepository.getByEntryId(entry.id);
        expect(fetched, isEmpty);
      });
    });

    test('getByEntryId returns blocks ordered by position', () async {
      await withHarness((h) async {
        final entry = await h.repository.create(
          entryDate: DateTime(2025, 6, 1),
          content: 'test',
        );

        // Insert blocks with non-sequential ids but sequential positions.
        await h.entryBlockRepository.replaceAll(entry.id, [
          EntryBlock(
            id: 'zzz-block',
            userId: 'user-1',
            entryId: entry.id,
            blockType: 'text',
            position: 0,
            content: '[{"insert":"First\\n"}]',
          ),
          EntryBlock(
            id: 'aaa-block',
            userId: 'user-1',
            entryId: entry.id,
            blockType: 'text',
            position: 1,
            content: '[{"insert":"Second\\n"}]',
          ),
        ]);

        final fetched = await h.entryBlockRepository.getByEntryId(entry.id);
        expect(fetched[0].id, 'zzz-block');
        expect(fetched[1].id, 'aaa-block');
      });
    });
  });
}
