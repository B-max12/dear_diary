import 'package:flutter_test/flutter_test.dart';
import 'package:dear_diary/domain/entities/diary_entry.dart';
import 'package:dear_diary/domain/entities/proposed_edit.dart';
import 'package:dear_diary/services/ai/core/ai_service.dart';
import 'package:dear_diary/services/ai/providers/mock_provider.dart';
import 'package:dear_diary/services/ai/tools/edit_tools_service.dart';
import 'fake_diary_repository.dart';

void main() {
  group('EditToolsService Tests', () {
    late FakeDiaryRepository repo;
    late MockProvider mockProvider;
    late AIService aiService;
    late EditToolsService service;

    setUp(() {
      repo = FakeDiaryRepository();
      mockProvider = MockProvider();
      aiService = AIService(primary: mockProvider);
      service = EditToolsService(aiService: aiService, diaryRepository: repo);
    });

    test('detects edit request intent', () {
      expect(service.isEditRequest('Change the title of my entry to Sunshine'), isTrue);
      expect(service.isEditRequest('Append a paragraph to my entry'), isTrue);
      expect(service.isEditRequest('Just reading my diary'), isFalse);
    });

    test('applies title change edit to repository', () async {
      final entry = DiaryEntry(
        id: 'entry_10',
        userId: 'user_1',
        entryDate: DateTime(2026, 9, 10),
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
        title: 'Old Title',
        content: 'Diary body text',
      );
      repo.seed([entry]);

      const edit = ProposedEdit(
        action: EditAction.changeTitle,
        entryId: 'entry_10',
        entryDate: '2026-09-10',
        newValue: 'New Amazing Title',
      );

      final success = await service.applyEdit(edit);
      expect(success, isTrue);

      final updated = await repo.getById('entry_10');
      expect(updated!.title, equals('New Amazing Title'));
      expect(updated.content, equals('Diary body text'));
    });

    test('applies append edit to repository', () async {
      final entry = DiaryEntry(
        id: 'entry_11',
        userId: 'user_1',
        entryDate: DateTime(2026, 9, 10),
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
        title: 'Title',
        content: 'Initial thoughts.',
      );
      repo.seed([entry]);

      const edit = ProposedEdit(
        action: EditAction.append,
        entryId: 'entry_11',
        entryDate: '2026-09-10',
        newValue: 'Added evening reflections.',
      );

      final success = await service.applyEdit(edit);
      expect(success, isTrue);

      final updated = await repo.getById('entry_11');
      expect(updated!.content, equals('Initial thoughts.\n\nAdded evening reflections.'));
    });
  });
}
