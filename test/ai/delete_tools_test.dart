import 'package:flutter_test/flutter_test.dart';
import 'package:dear_diary/domain/entities/diary_entry.dart';
import 'package:dear_diary/services/ai/tools/delete_tools_service.dart';
import 'fake_diary_repository.dart';

void main() {
  group('DeleteToolsService Tests', () {
    late FakeDiaryRepository repo;
    late DeleteToolsService service;

    setUp(() {
      repo = FakeDiaryRepository();
      service = DeleteToolsService(diaryRepository: repo);
    });

    test('detects delete request intent', () {
      expect(service.isDeleteRequest('Please delete this entry'), isTrue);
      expect(service.isDeleteRequest('Trash my entry from yesterday'), isTrue);
      expect(service.isDeleteRequest('What a lovely day in the garden'), isFalse);
    });

    test('proposes deletion without deleting directly', () async {
      final entry = DiaryEntry(
        id: 'entry_1',
        userId: 'user_1',
        entryDate: DateTime(2026, 9, 10),
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
        title: 'Draft Notes',
        content: 'Some random draft notes to be discarded',
      );
      repo.seed([entry]);

      final proposal = await service.proposeDelete('Delete my entry with draft notes');

      expect(proposal, isNotNull);
      expect(proposal!.entryId, equals('entry_1'));
      expect(proposal.entryTitle, equals('Draft Notes'));

      // Ensure entry was NOT deleted yet!
      expect(repo.trashedIds.contains('entry_1'), isFalse);
      expect(repo.entries.containsKey('entry_1'), isTrue);
    });

    test('moveToTrash moves entry to trash (soft delete)', () async {
      final entry = DiaryEntry(
        id: 'entry_2',
        userId: 'user_1',
        entryDate: DateTime(2026, 9, 10),
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
        title: 'To Trash',
        content: 'Content',
      );
      repo.seed([entry]);

      final success = await service.moveToTrash('entry_2');
      expect(success, isTrue);
      expect(repo.trashedIds.contains('entry_2'), isTrue);

      // Restore
      final restored = await service.restoreFromTrash('entry_2');
      expect(restored, isTrue);
      expect(repo.trashedIds.contains('entry_2'), isFalse);
    });

    test('permanentlyDelete hard deletes entry from repo', () async {
      final entry = DiaryEntry(
        id: 'entry_3',
        userId: 'user_1',
        entryDate: DateTime(2026, 9, 10),
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
        title: 'Hard Delete',
        content: 'Content',
      );
      repo.seed([entry]);

      final success = await service.permanentlyDelete('entry_3');
      expect(success, isTrue);
      expect(repo.entries.containsKey('entry_3'), isFalse);
    });
  });
}
