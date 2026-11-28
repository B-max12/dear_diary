import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/mood.dart';
import '../../services/ai/analysis/sunday_summary_generator.dart';
import '../../services/ai/core/ai_service.dart';
import 'ai_providers.dart';
import 'diary_screen_providers.dart';

import '../widgets/offline_feature_card.dart';

final sundaySummaryReportProvider =
    FutureProvider<SundaySummaryReport>((ref) async {
  final isOnline = await checkRealInternetConnection();
  if (!isOnline) {
    throw const OfflineFeatureException('The Sunday Summary');
  }

  final entries = await ref.watch(allEntriesProvider.future);
  final moods = await ref.watch(displayMoodsProvider.future);

  AIService? ai;
  try {
    ai = await ref.watch(aiServiceProvider.future);
  } catch (_) {
    ai = null;
  }

  final generator = SundaySummaryGenerator(ai);
  final Map<String, Mood> moodLookup = {for (final m in moods) m.id: m};

  return generator.generateReport(
    weekEntries: entries,
    moodLookup: moodLookup,
  ).timeout(
    const Duration(seconds: 15),
    onTimeout: () => throw const OfflineFeatureException('The Sunday Summary'),
  );
});
