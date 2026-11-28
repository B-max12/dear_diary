import '../entities/daily_reflection.dart';
import '../entities/diary_entry.dart';
import '../entities/mood.dart';
import '../entities/routine_completion.dart';
import '../entities/routine_task.dart';
import '../entities/streak_and_score.dart';
import 'mood_intelligence_calculator.dart';

/// Pure computation engine for the weekly composite Life Score (0-100).
abstract final class LifeScoreCalculator {
  static LifeScoreBreakdown calculate({
    required List<DiaryEntry> entries,
    required List<RoutineTask> activeTasks,
    required List<RoutineCompletion> completions,
    required List<DailyReflection> reflections,
    required Map<String, Mood> moodLookup,
    DateTime? now,
  }) {
    now ??= DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final weekStart = today.subtract(const Duration(days: 6));

    // 1. Journaling Score (Max 40)
    // - Days active in last 7 days: max 30 pts (4.3 pts per day)
    // - Word depth: max 10 pts
    final weekEntries = entries.where((e) {
      if (e.deletedAt != null) return false;
      return !e.entryDate.isBefore(weekStart) && !e.entryDate.isAfter(today);
    }).toList();

    final uniqueJournalDays = weekEntries.map((e) => e.entryDate.day).toSet().length;
    final journalDaysScore = (uniqueJournalDays * (30 / 7)).round().clamp(0, 30);

    final totalWords = weekEntries.fold<int>(0, (sum, e) => sum + e.wordCount);
    final avgWords = weekEntries.isNotEmpty ? totalWords / weekEntries.length : 0;
    final wordDepthScore = avgWords >= 150
        ? 10
        : avgWords >= 75
            ? 7
            : avgWords >= 20
                ? 4
                : 0;

    final journalingScore = (journalDaysScore + wordDepthScore).clamp(0, 40);

    // 2. Routine Task Completion Score (Max 30)
    // If no routine tasks exist, grant a baseline 15 pts so users aren't penalised
    int routinesScore;
    if (activeTasks.isEmpty) {
      routinesScore = 15;
    } else {
      final weekCompletions = completions.where((c) {
        if (!c.completed) return false;
        return !c.date.isBefore(weekStart) && !c.date.isAfter(today);
      }).length;

      final expectedCompletions = activeTasks.length * 7;
      final completionRatio = expectedCompletions > 0
          ? (weekCompletions / expectedCompletions).clamp(0.0, 1.0)
          : 0.0;
      routinesScore = (completionRatio * 30).round().clamp(0, 30);
    }

    // 3. Daily Reflections (Max 20)
    final weekReflections = reflections.where((r) {
      return !r.date.isBefore(weekStart) && !r.date.isAfter(today);
    }).length;

    final reflectionsScore = (weekReflections * (20 / 7)).round().clamp(0, 20);

    // 4. Mindfulness & Mood Valence (Max 10)
    var positiveMoodCount = 0;
    var totalMoodCount = 0;
    for (final e in weekEntries) {
      if (e.moodId != null && moodLookup.containsKey(e.moodId)) {
        totalMoodCount++;
        final val = MoodIntelligenceCalculator.getValence(moodLookup[e.moodId]!);
        if (val >= 0.3) {
          positiveMoodCount++;
        }
      }
    }

    final mindfulnessScore = totalMoodCount > 0
        ? ((positiveMoodCount / totalMoodCount) * 10).round().clamp(0, 10)
        : (weekEntries.isNotEmpty ? 5 : 0);

    final totalScore = (journalingScore + routinesScore + reflectionsScore + mindfulnessScore)
        .clamp(0, 100);

    final String label;
    final String advice;

    if (totalScore >= 80) {
      label = 'Flourishing';
      advice = 'Incredible alignment! Your habits, thoughts, and reflections are in steady harmony.';
    } else if (totalScore >= 60) {
      label = 'Balanced';
      advice = 'You have a healthy rhythm going. Consistency across all areas is growing stronger.';
    } else if (totalScore >= 35) {
      label = 'Building Momentum';
      advice = 'Good progress! Try adding a short evening reflection to elevate your daily score.';
    } else {
      label = 'Gentle Beginning';
      advice = 'Take it one day at a time. A single 2-minute entry today can spark your momentum.';
    }

    return LifeScoreBreakdown(
      totalScore: totalScore,
      journalingScore: journalingScore,
      routinesScore: routinesScore,
      reflectionsScore: reflectionsScore,
      mindfulnessScore: mindfulnessScore,
      statusLabel: label,
      adviceMessage: advice,
    );
  }
}
