import 'package:flutter_test/flutter_test.dart';
import 'package:dear_diary/core/utils/vector_math.dart';
import 'package:dear_diary/services/ai/core/ai_types.dart';
import 'package:dear_diary/services/ai/providers/mock_provider.dart';

void main() {
  group('MockProvider Tests', () {
    test('produces deterministic 128-d embeddings', () async {
      final mock = MockProvider();
      final res1 = await mock.embed(const AIEmbedRequest(text: 'peaceful morning walking in the park'));
      final res2 = await mock.embed(const AIEmbedRequest(text: 'peaceful morning walking in the park'));
      final res3 = await mock.embed(const AIEmbedRequest(text: 'quantum physics particle accelerator'));

      expect(res1.embedding.length, equals(128));
      expect(res1.dimensions, equals(128));

      // Same text must have identical cosine similarity 1.0
      final simIdentical = VectorMath.cosineSimilarity(res1.embedding, res2.embedding);
      expect(simIdentical, closeTo(1.0, 0.0001));

      // Unrelated text should have lower similarity
      final simDifferent = VectorMath.cosineSimilarity(res1.embedding, res3.embedding);
      expect(simDifferent, lessThan(0.8));
    });

    test('generates realistic analysis structured JSON', () async {
      final mock = MockProvider();
      final json = await mock.generateJSON(const AIJsonRequest(
        prompt: 'Please provide an analysis of my journal entries',
        task: AITask.summarization,
      ));

      expect(json['summary'], isNotNull);
      expect(json['importantMemories'], isA<List>());
      expect(json['recurringTopics'], isA<List>());
    });

    test('tracks call history', () async {
      final mock = MockProvider();
      await mock.generateText(const AIGenerateRequest(prompt: 't1', task: AITask.reasoning));
      await mock.testConnection();

      expect(mock.recordedGenerateRequests.length, equals(1));
      expect(mock.testConnectionCallCount, equals(1));

      mock.resetHistory();
      expect(mock.recordedGenerateRequests.isEmpty, isTrue);
      expect(mock.testConnectionCallCount, equals(0));
    });
  });
}
