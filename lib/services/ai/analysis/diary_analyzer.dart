import '../../../core/utils/app_uuid.dart';
import '../../../domain/entities/diary_analysis.dart';
import '../../../domain/entities/diary_entry.dart';
import '../../../domain/repositories/analysis_repository.dart';
import '../../../domain/repositories/diary_repository.dart';
import '../core/ai_errors.dart';
import '../core/ai_sanitizer.dart';
import '../core/ai_service.dart';
import '../core/ai_types.dart';
import 'analysis_schemas.dart';

/// The period category for diary analysis.
enum AnalysisPeriod { daily, weekly, monthly }

/// Request specification for generating or retrieving an analysis.
class AnalysisRequest {
  const AnalysisRequest({
    required this.type,
    required this.periodStart,
    required this.periodEnd,
    this.forceRegenerate = false,
  });

  final AnalysisPeriod type;
  final DateTime periodStart;
  final DateTime periodEnd;
  final bool forceRegenerate;

  String get typeName => switch (type) {
        AnalysisPeriod.daily => 'daily',
        AnalysisPeriod.weekly => 'weekly',
        AnalysisPeriod.monthly => 'monthly',
      };
}

/// Sealed result hierarchy returned by [DiaryAnalyzerService.analyze].
sealed class AnalysisResult {
  const AnalysisResult();
}

final class AnalysisNotConfigured extends AnalysisResult {
  const AnalysisNotConfigured([
    this.message = 'AI provider not configured. Please configure in Settings → AI.',
  ]);
  final String message;
}

final class AnalysisNoEntries extends AnalysisResult {
  const AnalysisNoEntries([
    this.message = 'No diary entries found for this period. Write an entry to see reflections.',
  ]);
  final String message;
}

final class AnalysisFailed extends AnalysisResult {
  const AnalysisFailed(this.message);
  final String message;
}

final class AnalysisCached extends AnalysisResult {
  const AnalysisCached(this.analysis);
  final DiaryAnalysis analysis;
}

final class AnalysisGenerated extends AnalysisResult {
  const AnalysisGenerated(this.analysis);
  final DiaryAnalysis analysis;
}

/// Service for generating reflective, structured AI summaries and pattern analysis (Task 20).
class DiaryAnalyzerService {
  DiaryAnalyzerService({
    required AIService aiService,
    required DiaryRepository diaryRepository,
    required AnalysisRepository analysisRepository,
    String? Function()? currentUserId,
  })  : _aiService = aiService,
        _diaryRepo = diaryRepository,
        _analysisRepo = analysisRepository,
        _currentUserId = currentUserId;

  final AIService _aiService;
  final DiaryRepository _diaryRepo;
  final AnalysisRepository _analysisRepo;
  final String? Function()? _currentUserId;

  static const int _maxTotalWords = 12000;

  /// Runs analysis for the given [request] and returns a typed [AnalysisResult].
  Future<AnalysisResult> analyze(AnalysisRequest request) async {
    if (!_aiService.primaryProvider.isConfigured) {
      return const AnalysisNotConfigured();
    }

    final entries = await _diaryRepo.getBetweenDates(
      request.periodStart,
      request.periodEnd,
    );

    if (entries.isEmpty) {
      return const AnalysisNoEntries();
    }

    // Determine latest updated timestamp among entries in this period
    DateTime latestUpdatedAt = entries.first.updatedAt;
    for (final e in entries) {
      if (e.updatedAt.isAfter(latestUpdatedAt)) {
        latestUpdatedAt = e.updatedAt;
      }
    }

    // Check cache if not forcing regeneration
    if (!request.forceRegenerate) {
      final cached = await _analysisRepo.get(
        type: request.typeName,
        periodStart: request.periodStart,
        periodEnd: request.periodEnd,
      );

      if (cached != null && cached.sourceUpdatedAt == latestUpdatedAt) {
        return AnalysisCached(cached);
      }
    }

    try {
      final analysis = await _generateAnalysis(
        type: request.typeName,
        periodStart: request.periodStart,
        periodEnd: request.periodEnd,
        entries: entries,
        latestUpdatedAt: latestUpdatedAt,
      );
      return AnalysisGenerated(analysis);
    } on AIError catch (e) {
      return AnalysisFailed(e.message);
    } catch (e) {
      return AnalysisFailed('Failed to generate analysis: $e');
    }
  }

  Future<DiaryAnalysis> _generateAnalysis({
    required String type,
    required DateTime periodStart,
    required DateTime periodEnd,
    required List<DiaryEntry> entries,
    required DateTime latestUpdatedAt,
  }) async {
    final uid = _currentUserId?.call() ?? entries.first.userId;
    final formattedEntries = _formatEntries(entries);
    final task = type == 'monthly' ? AITask.longContext : AITask.summarization;

    const systemPrompt = '''
You are a warm, empathetic, and conservative diary companion.
Analyze the provided diary entries thoughtfully.
Guidelines:
1. Use reflective, gentle language.
2. NEVER diagnose medical or mental health conditions or prescribe psychological treatment.
3. Ground all observations strictly in what the user explicitly wrote.
4. Output valid JSON according to the required schema.
''';

    final prompt = '''
Entries to analyze for this $type period (${periodStart.toIso8601String().substring(0, 10)} to ${periodEnd.toIso8601String().substring(0, 10)}):

$formattedEntries
''';

    final rawJson = await _aiService.generateJSON(AIJsonRequest(
      prompt: prompt,
      task: task,
      systemPrompt: systemPrompt,
      schemaHint: AnalysisSchemas.analysisSchemaHint,
      temperature: 0.3,
    ));

    final validatedJson = AnalysisSchemas.validateAnalysisJson(rawJson);

    final analysis = DiaryAnalysis.fromAIJson(
      id: AppUuid.generate(),
      userId: uid,
      type: type,
      periodStart: periodStart,
      periodEnd: periodEnd,
      json: validatedJson,
      provider: _aiService.primaryProvider.name,
      model: _aiService.primaryProvider.name,
      sourceUpdatedAt: latestUpdatedAt,
      createdAt: DateTime.now(),
    );

    await _analysisRepo.save(analysis);

    // Save recurring topics as DiaryInsight entities
    if (analysis.recurringTopics.isNotEmpty) {
      final insights = analysis.recurringTopics.map((topic) {
        return DiaryInsight(
          id: AppUuid.generate(),
          userId: uid,
          topic: topic,
          frequency: 1,
          period: type,
          confidence: 0.9,
          createdAt: DateTime.now(),
        );
      }).toList();

      await _analysisRepo.saveInsights(insights);
    }

    return analysis;
  }

  String _formatEntries(List<DiaryEntry> entries) {
    final buffer = StringBuffer();
    int currentWords = 0;

    for (final entry in entries) {
      final entryContent = entry.content;
      final wordsInEntry = entryContent.split(RegExp(r'\s+')).length;

      if (currentWords + wordsInEntry > _maxTotalWords) {
        final remainingWords = _maxTotalWords - currentWords;
        if (remainingWords > 20) {
          final words = entryContent.split(RegExp(r'\s+'));
          final truncated = words.take(remainingWords).join(' ');
          buffer.writeln(AISanitizer.wrapEntry(
            id: entry.id,
            title: entry.title ?? 'Untitled',
            date: entry.entryDate.toIso8601String().substring(0, 10),
            content: '$truncated... [truncated for length]',
            category: entry.categoryId,
            mood: entry.moodId,
          ));
        }
        break;
      }

      buffer.writeln(AISanitizer.wrapEntry(
        id: entry.id,
        title: entry.title ?? 'Untitled',
        date: entry.entryDate.toIso8601String().substring(0, 10),
        content: entryContent,
        category: entry.categoryId,
        mood: entry.moodId,
      ));

      currentWords += wordsInEntry;
    }

    return buffer.toString();
  }
}
