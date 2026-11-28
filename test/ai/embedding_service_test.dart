import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dear_diary/data/local/database/app_database.dart' hide DiaryEntry;
import 'package:dear_diary/data/local/datasources/embedding_local_data_source.dart';
import 'package:dear_diary/domain/entities/diary_entry.dart';
import 'package:dear_diary/services/ai/core/ai_service.dart';
import 'package:dear_diary/services/ai/providers/mock_provider.dart';
import 'package:dear_diary/services/ai/search/embedding_service.dart';

void main() {
  group('EmbeddingService Tests', () {
    late AppDatabase db;
    late EmbeddingLocalDataSource dataSource;
    late MockProvider mockProvider;
    late AIService aiService;
    late EmbeddingService service;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      dataSource = EmbeddingLocalDataSource(db);
      mockProvider = MockProvider();
      aiService = AIService(primary: mockProvider);

      service = EmbeddingService(
        aiService: aiService,
        local: dataSource,
        currentUserId: () => 'user_test',
      );
    });

    tearDown(() async {
      await db.close();
    });

    test('isReady reports true when configured and user logged in', () {
      expect(service.isReady, isTrue);
    });

    test('updateEntryEmbeddings stores vector embeddings in database', () async {
      await service.updateEntryEmbeddings(
        entryId: 'entry_1',
        content: 'This was a peaceful and quiet morning with sunshine and birds singing.',
      );

      final count = await service.count();
      expect(count, greaterThan(0));

      final rows = await dataSource.getAllForUser('user_test');
      expect(rows.length, equals(1));
      expect(rows.first.entryId, equals('entry_1'));
      expect(rows.first.vector.length, equals(128));
    });

    test('semanticSearch finds relevant entry by meaning', () async {
      await service.updateEntryEmbeddings(
        entryId: 'entry_nature',
        content: 'I spent the morning hiking in the forest surrounded by trees, mountains, and wildlife.',
      );

      await service.updateEntryEmbeddings(
        entryId: 'entry_code',
        content: 'Writing unit tests and debugging flutter database migrations all afternoon.',
      );

      final results = await service.semanticSearch('morning hiking in the forest trees', limit: 5, threshold: 0.1);
      expect(results, isNotEmpty);
      expect(results.first.entryId, equals('entry_nature'));
      expect(results.first.score, greaterThan(0.2));
    });

    test('deleteEntryEmbeddings cleans up stored vectors', () async {
      await service.updateEntryEmbeddings(
        entryId: 'entry_temp',
        content: 'Temporary thoughts',
      );
      expect(await service.count(), equals(1));

      await service.deleteEntryEmbeddings('entry_temp');
      expect(await service.count(), equals(0));
    });

    test('backfill indexes unindexed entries with progress callback', () async {
      final entries = [
        DiaryEntry(
          id: 'bf_1',
          userId: 'user_test',
          entryDate: DateTime(2026, 9, 1),
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
          content: 'Backfill entry one',
        ),
        DiaryEntry(
          id: 'bf_2',
          userId: 'user_test',
          entryDate: DateTime(2026, 9, 2),
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
          content: 'Backfill entry two',
        ),
      ];

      final processedList = <int>[];
      final total = await service.backfill(
        fetchAllEntries: () async => entries,
        onProgress: (cur, tot) => processedList.add(cur),
      );

      expect(total, equals(2));
      expect(processedList, equals([1, 2]));
      expect(await service.count(), equals(2));
    });
  });
}
