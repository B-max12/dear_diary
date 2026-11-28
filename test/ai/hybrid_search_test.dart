import 'package:flutter_test/flutter_test.dart';
import 'package:dear_diary/domain/entities/diary_entry.dart';
import 'package:dear_diary/domain/entities/diary_search_query.dart';
import 'package:dear_diary/domain/entities/semantic_search.dart';
import 'package:dear_diary/services/ai/core/ai_service.dart';
import 'package:dear_diary/services/ai/providers/mock_provider.dart';
import 'package:dear_diary/services/ai/search/embedding_service.dart';
import 'package:dear_diary/services/ai/search/hybrid_search.dart';
import 'fake_diary_repository.dart';

class StubEmbeddingService extends EmbeddingService {
  StubEmbeddingService()
      : super(
          aiService: AIService(primary: MockProvider()),
          local: null,
          currentUserId: () => 'test_user',
        );

  List<SemanticSearchResult> cannedResults = [];

  @override
  bool get isReady => true;

  @override
  Future<List<SemanticSearchResult>> semanticSearch(
    String query, {
    int limit = 10,
    double threshold = 0.25,
  }) async {
    return cannedResults;
  }
}

void main() {
  group('HybridSearch Tests', () {
    late FakeDiaryRepository repo;
    late StubEmbeddingService embeddingService;
    late HybridSearch hybrid;

    setUp(() {
      repo = FakeDiaryRepository();
      embeddingService = StubEmbeddingService();
      hybrid = HybridSearch(diaryRepository: repo, embeddingService: embeddingService);
    });

    test('combines keyword and semantic search with Reciprocal Rank Fusion', () async {
      final entry1 = DiaryEntry(
        id: 'entry_a',
        userId: 'test_user',
        entryDate: DateTime(2026, 9, 1),
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
        title: 'Morning coffee meditation',
        content: 'I had coffee and read a book about mindfulness.',
      );
      final entry2 = DiaryEntry(
        id: 'entry_b',
        userId: 'test_user',
        entryDate: DateTime(2026, 9, 2),
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
        title: 'Evening walk',
        content: 'Went walking near the calm lake.',
      );
      repo.seed([entry1, entry2]);

      // Semantic search ranks entry_b #1, entry_a #2
      embeddingService.cannedResults = [
        const SemanticSearchResult(
          entryId: 'entry_b',
          score: 0.92,
          matchedChunk: 'Went walking near the calm lake',
        ),
        const SemanticSearchResult(
          entryId: 'entry_a',
          score: 0.85,
          matchedChunk: 'I had coffee and read a book',
        ),
      ];

      // Keyword search for "coffee" only returns entry_a as #1
      final results = await hybrid.search(const DiarySearchQuery(term: 'coffee'));

      expect(results, isNotEmpty);
      // entry_a appears in both keyword (#1) and semantic (#2) -> highest fused score
      expect(results.first.entryId, equals('entry_a'));
      expect(results.first.searchType, equals(SearchType.hybrid));
      expect(results.first.score, greaterThan(0.5));
    });
  });
}
