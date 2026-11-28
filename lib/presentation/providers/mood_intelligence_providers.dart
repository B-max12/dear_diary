import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/mood_intelligence.dart';
import '../../domain/services/mood_intelligence_calculator.dart';
import '../../services/ai/analysis/emotional_weather_generator.dart';
import 'ai_providers.dart';
import 'diary_screen_providers.dart';

/// Range choice for the Mood Heatmap (35 days / 5 weeks, 90 days / quarter, 365 days / full year).
enum HeatmapRange {
  fiveWeeks(35, '5 Weeks'),
  quarter(90, '3 Months'),
  year(365, '1 Year');

  const HeatmapRange(this.days, this.label);
  final int days;
  final String label;
}

class HeatmapRangeNotifier extends Notifier<HeatmapRange> {
  @override
  HeatmapRange build() => HeatmapRange.fiveWeeks;

  void select(HeatmapRange range) => state = range;
}

final heatmapRangeProvider =
    NotifierProvider.autoDispose<HeatmapRangeNotifier, HeatmapRange>(
  HeatmapRangeNotifier.new,
);

/// Computed heatmap days for the user's entries over the selected time range.
final moodHeatmapDataProvider =
    Provider.autoDispose<AsyncValue<List<MoodHeatmapDay>>>((ref) {
  final entriesAsync = ref.watch(allEntriesProvider);
  final moodsAsync = ref.watch(displayMoodsProvider);
  final range = ref.watch(heatmapRangeProvider);

  if (entriesAsync.isLoading || moodsAsync.isLoading) {
    return const AsyncValue.loading();
  }

  if (entriesAsync.hasError) {
    return AsyncValue.error(entriesAsync.error!, entriesAsync.stackTrace!);
  }
  if (moodsAsync.hasError) {
    return AsyncValue.error(moodsAsync.error!, moodsAsync.stackTrace!);
  }

  final entries = entriesAsync.value ?? [];
  final moods = moodsAsync.value ?? [];
  final moodLookup = {for (final m in moods) m.id: m};

  final days = MoodIntelligenceCalculator.generateHeatmapDays(
    entries: entries,
    moodLookup: moodLookup,
    endDate: DateTime.now(),
    daysCount: range.days,
  );

  return AsyncValue.data(days);
});

/// Mood trigger insights (boosters and dips correlated with categories).
final moodTriggersProvider =
    Provider.autoDispose<AsyncValue<List<MoodTriggerInsight>>>((ref) {
  final entriesAsync = ref.watch(allEntriesProvider);
  final categoriesAsync = ref.watch(displayCategoriesProvider);
  final moodsAsync = ref.watch(displayMoodsProvider);

  if (entriesAsync.isLoading ||
      categoriesAsync.isLoading ||
      moodsAsync.isLoading) {
    return const AsyncValue.loading();
  }

  final entries = entriesAsync.value ?? [];
  final categories = categoriesAsync.value ?? [];
  final moods = moodsAsync.value ?? [];

  final categoryLookup = {for (final c in categories) c.id: c};
  final moodLookup = {for (final m in moods) m.id: m};

  final insights = MoodIntelligenceCalculator.analyzeTriggers(
    entries: entries,
    categoryLookup: categoryLookup,
    moodLookup: moodLookup,
  );

  return AsyncValue.data(insights);
});

/// Emotional weather report for the past 7 days.
final emotionalWeatherProvider =
    FutureProvider.autoDispose<EmotionalWeatherReport>((ref) async {
  final entries = await ref.watch(allEntriesProvider.future);
  final moods = await ref.watch(displayMoodsProvider.future);
  final moodLookup = {for (final m in moods) m.id: m};

  dynamic aiService;
  try {
    aiService = await ref.watch(aiServiceProvider.future);
  } catch (_) {
    aiService = null;
  }

  final generator = EmotionalWeatherGenerator(aiService);
  return generator.generate(
    last7DaysEntries: entries,
    moodLookup: moodLookup,
    now: DateTime.now(),
  );
});
