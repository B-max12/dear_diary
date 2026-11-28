import 'package:flutter_test/flutter_test.dart';
import 'package:dear_diary/domain/entities/diary_analysis.dart';
import 'package:dear_diary/domain/entities/diary_entry.dart';
import 'package:dear_diary/domain/repositories/analysis_repository.dart';
import 'package:dear_diary/services/ai/analysis/diary_analyzer.dart';
import 'package:dear_diary/services/ai/core/ai_service.dart';
import 'package:dear_diary/services/ai/providers/mock_provider.dart';
import 'fake_diary_repository.dart';

class FakeAnalysisRepository implements AnalysisRepository {
  final Map<String, DiaryAnalysis> stored = {};
  final List<DiaryInsight> insights = [];

  String _key(String type, DateTime start, DateTime end) =>
      '$type:${start.toIso8601String()}:${end.toIso8601String()}';

  @override
  Future<void> save(DiaryAnalysis analysis) async {
    stored[_key(analysis.type, analysis.periodStart, analysis.periodEnd)] = analysis;
  }

  @override
  Future<DiaryAnalysis?> get({
    required String type,
    required DateTime periodStart,
    required DateTime periodEnd,
  }) async {
    return stored[_key(type, periodStart, periodEnd)];
  }

  @override
  Future<void> saveInsights(List<DiaryInsight> newInsights) async {
    insights.addAll(newInsights);
  }

  @override
  Stream<List<DiaryAnalysis>> watchAll() => Stream.value(stored.values.toList());

  @override
  Stream<List<DiaryInsight>> watchInsights() => Stream.value(insights);

  @override
  Future<void> sync() async {}
}

void main() {
  group('DiaryAnalyzerService Tests', () {
    late FakeDiaryRepository diaryRepo;
    late FakeAnalysisRepository analysisRepo;
    late MockProvider mockProvider;
    late AIService aiService;
    late DiaryAnalyzerService analyzer;

    setUp(() {
      diaryRepo = FakeDiaryRepository();
      analysisRepo = FakeAnalysisRepository();
      mockProvider = MockProvider();
      aiService = AIService(primary: mockProvider);
      analyzer = DiaryAnalyzerService(
        aiService: aiService,
        diaryRepository: diaryRepo,
        analysisRepository: analysisRepo,
        currentUserId: () => 'user_123',
      );
    });

    test('returns AnalysisNoEntries when no entries exist in period', () async {
      final res = await analyzer.analyze(AnalysisRequest(
        type: AnalysisPeriod.daily,
        periodStart: DateTime(2026, 9, 1),
        periodEnd: DateTime(2026, 9, 1),
      ));

      expect(res, isA<AnalysisNoEntries>());
    });

    test('generates and caches analysis when entries exist', () async {
      final entry = DiaryEntry(
        id: 'e1',
        userId: 'user_123',
        entryDate: DateTime(2026, 9, 1),
        createdAt: DateTime.now(),
        updatedAt: DateTime(2026, 9, 1, 10, 0),
        title: 'Productive Day',
        content: 'I worked on coding and enjoyed the sunny weather.',
      );
      diaryRepo.seed([entry]);

      final req = AnalysisRequest(
        type: AnalysisPeriod.daily,
        periodStart: DateTime(2026, 9, 1),
        periodEnd: DateTime(2026, 9, 1),
      );

      final res = await analyzer.analyze(req);
      expect(res, isA<AnalysisGenerated>());
      final analysis = (res as AnalysisGenerated).analysis;
      expect(analysis.summary, isNotEmpty);
      expect(analysis.recurringTopics, isNotEmpty);

      // Second run without forceRegenerate should hit the cache!
      final cachedRes = await analyzer.analyze(req);
      expect(cachedRes, isA<AnalysisCached>());
    });
  });
}
