import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dear_diary/core/constants/app_constants.dart';
import 'package:dear_diary/data/local/database/app_database.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
  });
  tearDown(() async => db.close());

  test('fresh database creates all 19 tables', () async {
    final rows = await db.customSelect(
      "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%'",
    ).get();
    final names = rows.map((r) => r.read<String>('name')).toSet();

    expect(
      names,
      containsAll([
        'profiles',
        'categories',
        'moods',
        'diary_entries',
        'entry_blocks',
        'media',
        'routine_tasks',
        'routine_completions',
        'daily_reflections',
        'quran_reflections',
        'philosopher_quotes',
        'daily_puzzles',
        'quran_verses',
        'ai_conversations',
        'ai_messages',
        'ai_summaries',
        'ai_insights',
        'embeddings',
        'private_letters',
      ]),
    );
  });

  test('journal columns have correct defaults', () async {
    await db.into(db.categories).insert(
          CategoriesCompanion.insert(id: 'cat-1', userId: 'u1', name: 'Personal'),
        );

    final cat = await db.select(db.categories).getSingle();

    expect(cat.isDefault, isFalse);
    expect(cat.sortOrder, 0);
    expect(cat.deletedAt, isNull);
    expect(cat.syncStatus, AppConstants.syncStatusLocal);
    expect(cat.createdAt, isNotNull);
    expect(cat.updatedAt, isNotNull);
  });

  test('entries, blocks and media relate by ids', () async {
    const userId = 'u1';

    await db.into(db.categories).insert(
        CategoriesCompanion.insert(id: 'cat-1', userId: userId, name: 'Personal'));
    await db.into(db.moods).insert(MoodsCompanion.insert(
        id: 'mood-1', userId: userId, name: 'Happy', icon: '😊'));
    await db.into(db.diaryEntries).insert(DiaryEntriesCompanion.insert(
          id: 'entry-1',
          userId: userId,
          entryDate: '2026-08-24',
          title: const Value('A strange day'),
          categoryId: const Value('cat-1'),
          moodId: const Value('mood-1'),
          content: const Value('Today was a strange day.'),
        ));
    await db.into(db.entryBlocks).insert(EntryBlocksCompanion.insert(
          id: 'block-1',
          userId: userId,
          entryId: 'entry-1',
          blockType: 'text',
          position: const Value(0),
          content: const Value('Today was a strange day.'),
        ));
    await db.into(db.media).insert(MediaCompanion.insert(
          id: 'media-1',
          userId: userId,
          type: 'photo',
          storagePath: 'u1/photos/a.jpg',
          entryId: const Value('entry-1'),
        ));

    final entry = await (db.select(db.diaryEntries)
          ..where((e) => e.id.equals('entry-1')))
        .getSingle();
    expect(entry.title, 'A strange day');
    expect(entry.categoryId, 'cat-1');
    expect(entry.moodId, 'mood-1');
    expect(entry.wordCount, 0); // computed by Task 05 business logic

    final blocks = await (db.select(db.entryBlocks)
          ..where((b) => b.entryId.equals('entry-1'))
          ..orderBy([(b) => OrderingTerm.asc(b.position)]))
        .get();
    expect(blocks, hasLength(1));
    expect(blocks.first.blockType, 'text');

    final photos = await (db.select(db.media)
          ..where((m) => m.entryId.equals('entry-1') & m.type.equals('photo')))
        .get();
    expect(photos, hasLength(1));
  });

  test('date-only text columns support range queries', () async {
    for (final date in [
      '2026-07-31',
      '2026-08-01',
      '2026-08-15',
      '2026-08-24',
      '2026-09-01',
    ]) {
      await db.into(db.diaryEntries).insert(
          DiaryEntriesCompanion.insert(id: 'e-$date', userId: 'u1', entryDate: date));
    }

    final august = await (db.select(db.diaryEntries)
          ..where((e) => e.entryDate.isBetweenValues('2026-08-01', '2026-08-31')))
        .get();
    expect(august, hasLength(3));
  });

  test('multiple entries per day are allowed (spec §11)', () async {
    for (var i = 0; i < 3; i++) {
      await db.into(db.diaryEntries).insert(DiaryEntriesCompanion.insert(
          id: 'entry-$i', userId: 'u1', entryDate: '2026-08-24'));
    }

    final sameDay = await (db.select(db.diaryEntries)
          ..where((e) => e.entryDate.equals('2026-08-24')))
        .get();
    expect(sameDay, hasLength(3));
  });
}
