import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/daily_reflection.dart';
import '../../domain/entities/streak_and_score.dart';
import '../../domain/services/life_score_calculator.dart';
import '../../domain/services/streak_calculator.dart';
import 'diary_screen_providers.dart';
import 'reflection_history_providers.dart';
import 'routine_providers.dart';

/// Live habit streak provider based on all active diary entries.
final streakStatusProvider = Provider.autoDispose<StreakStatus>((ref) {
  final entriesAsync = ref.watch(allEntriesProvider);
  final entries = entriesAsync.value ?? [];
  return StreakCalculator.calculateStreak(entries: entries);
});

/// Weekly composite Life Score (0-100) combining Journaling, Routines, Reflections & Mindfulness.
final lifeScoreProvider = Provider.autoDispose<LifeScoreBreakdown>((ref) {
  final entries = ref.watch(allEntriesProvider).value ?? [];
  final activeTasks = ref.watch(routineTasksProvider).value ?? [];
  final completions = ref.watch(routineCompletionsProvider).value ?? [];
  final resolvedReflections = ref.watch(reflectionHistoryProvider).value ?? [];
  final moods = ref.watch(displayMoodsProvider).value ?? [];

  final moodLookup = {for (final m in moods) m.id: m};

  // Convert resolved reflections to DailyReflection stub for score calculation
  final reflections = resolvedReflections.map((r) {
    return DailyReflection(
      id: r.contentId,
      userId: '',
      date: r.date,
      type: r.type,
      response: r.response,
      createdAt: r.date,
      updatedAt: r.date,
    );
  }).toList();

  return LifeScoreCalculator.calculate(
    entries: entries,
    activeTasks: activeTasks,
    completions: completions,
    reflections: reflections,
    moodLookup: moodLookup,
    now: DateTime.now(),
  );
});
