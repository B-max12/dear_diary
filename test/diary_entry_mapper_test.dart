import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dear_diary/data/local/database/app_database.dart';
import 'package:dear_diary/data/repositories/diary_entry_mapper.dart';

void main() {
  test('cloud JSON round-trip preserves all fields', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    final created = DateTime.utc(2026, 8, 24, 10, 30);
    final updated = DateTime.utc(2026, 8, 24, 22, 0);
    final deleted = DateTime.utc(2026, 8, 25, 8, 0);

    await db.into(db.diaryEntries).insert(DiaryEntriesCompanion.insert(
          id: 'e1',
          userId: 'u1',
          entryDate: '2026-08-24',
          title: const Value('A strange day'),
          categoryId: const Value('cat-1'),
          moodId: const Value('mood-1'),
          content: const Value('Today was a strange day.'),
          wordCount: const Value(5),
          createdAt: Value(created),
          updatedAt: Value(updated),
          deletedAt: Value(deleted),
        ));

    final row = await db.select(db.diaryEntries).getSingle();

    final json = DiaryEntryMapper.toCloudJson(row);
    final restored = DiaryEntryMapper.fromCloudJson(json);

    expect(restored.id.value, 'e1');
    expect(restored.userId.value, 'u1');
    expect(restored.entryDate.value, '2026-08-24');
    expect(restored.title.value, 'A strange day');
    expect(restored.categoryId.value, 'cat-1');
    expect(restored.moodId.value, 'mood-1');
    expect(restored.content.value, 'Today was a strange day.');
    expect(restored.wordCount.value, 5);
    expect(restored.createdAt.value.isAtSameMomentAs(created), isTrue);
    expect(restored.updatedAt.value.isAtSameMomentAs(updated), isTrue);
    expect(restored.deletedAt.value!.isAtSameMomentAs(deleted), isTrue);
  });
}
