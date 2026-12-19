import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/local/datasources/analysis_local_data_source.dart';
import '../../data/repositories/analysis_repository_impl.dart';
import '../../domain/entities/diary_analysis.dart';
import '../../domain/repositories/analysis_repository.dart';
import '../../services/ai/analysis/diary_analyzer.dart';
import '../../services/ai/core/ai_service.dart';
import 'ai_providers.dart';
import 'app_providers.dart';
import 'diary_providers.dart';
import 'letter_providers.dart';
import 'session_provider.dart';
import 'sync_providers.dart';

final Provider<AnalysisRepository> analysisRepositoryProvider =
    Provider<AnalysisRepository>((ref) {
  final engine = ref.watch(syncEngineProvider);
  ref.watch(privateLetterRepositoryProvider); // ordering guarantee

  final repository = AnalysisRepositoryImpl(
    local: AnalysisLocalDataSource(ref.watch(appDatabaseProvider)),
    cloud: ref.watch(cloudDataSourceProvider),
    session: ref.watch(sessionReaderProvider),
    trigger: engine,
  );

  engine.register(repository);
  return repository;
});

/// The diary analyzer service.
final FutureProvider<DiaryAnalyzerService> diaryAnalyzerProvider =
    FutureProvider<DiaryAnalyzerService>((ref) async {
  final aiService = await ref.watch(aiServiceProvider.future);
  return DiaryAnalyzerService(
    aiService: aiService,
    diaryRepository: ref.watch(diaryRepositoryProvider),
    analysisRepository: ref.watch(analysisRepositoryProvider),
  );
});

/// Selected analysis period.
enum AnalysisPeriodSelection { daily, weekly, monthly }

final analysisPeriodSelectionProvider =
    NotifierProvider.autoDispose<AnalysisPeriodSelectionController,
        AnalysisPeriodSelection>(AnalysisPeriodSelectionController.new);

class AnalysisPeriodSelectionController
    extends Notifier<AnalysisPeriodSelection> {
  @override
  AnalysisPeriodSelection build() => AnalysisPeriodSelection.monthly;

  void setSelection(AnalysisPeriodSelection selection) => state = selection;
}

AnalysisRequest _requestFor(
  AnalysisPeriodSelection selection,
  DateTime now,
  bool forceRegenerate,
) {
  switch (selection) {
    case AnalysisPeriodSelection.daily:
      final day = DateTime(now.year, now.month, now.day);
      return AnalysisRequest(
        type: AnalysisPeriod.daily,
        periodStart: day,
        periodEnd: day,
        forceRegenerate: forceRegenerate,
      );
    case AnalysisPeriodSelection.weekly:
      final monday = DateTime(now.year, now.month, now.day)
          .subtract(Duration(days: now.weekday - 1));
      return AnalysisRequest(
        type: AnalysisPeriod.weekly,
        periodStart: monday,
        periodEnd: monday.add(const Duration(days: 6)),
        forceRegenerate: forceRegenerate,
      );
    case AnalysisPeriodSelection.monthly:
      return AnalysisRequest(
        type: AnalysisPeriod.monthly,
        periodStart: DateTime(now.year, now.month),
        periodEnd: DateTime(now.year, now.month + 1, 0),
        forceRegenerate: forceRegenerate,
      );
  }
}

/// Analysis result for the selected period.
final analysisResultProvider =
    FutureProvider.autoDispose<AnalysisResult>((ref) async {
  ref.watch(sessionProvider);
  final selection = ref.watch(analysisPeriodSelectionProvider);
  final analyzerAsync = ref.watch(diaryAnalyzerProvider);
  final analyzer = analyzerAsync.value;
  if (analyzer == null) throw StateError('Analyzer not ready');
  final request = _requestFor(selection, DateTime.now(), false);
  return analyzer.analyze(request);
});

/// All stored analyses (for browsing history).
final allAnalysesProvider =
    StreamProvider.autoDispose<List<DiaryAnalysis>>((ref) {
  ref.watch(sessionProvider);
  return ref.watch(analysisRepositoryProvider).watchAll();
});

// ── Safina AI Analysis Providers ─────────────────────────────────────

/// Safely resolves the active AIService or returns null if unconfigured/failed.
final safinaAIServiceProvider = FutureProvider<AIService?>((ref) async {
  try {
    final service = await ref.watch(aiServiceProvider.future);
    if (service.isConfigured) return service;
    return null;
  } catch (_) {
    return null;
  }
});