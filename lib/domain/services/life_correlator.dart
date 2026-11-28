import '../entities/diary_entry.dart';
import '../entities/mood.dart';
import '../entities/routine_completion.dart';
import '../entities/routine_task.dart';
import '../../services/ai/core/ai_service.dart';
import '../../services/ai/core/ai_types.dart';
import '../../services/ai/core/output_cleaner.dart';

class HabitMoodCorrelation {
  const HabitMoodCorrelation({
    required this.taskId,
    required this.taskTitle,
    required this.taskIcon,
    required this.completedCount,
    required this.avgMoodWithHabit,
    required this.avgMoodWithoutHabit,
    required this.percentageBoost,
    required this.correlationStrength,
    required this.insight,
  });

  final String taskId;
  final String taskTitle;
  final String taskIcon;
  final int completedCount;
  final double avgMoodWithHabit;
  final double avgMoodWithoutHabit;
  final double percentageBoost;
  final String correlationStrength;
  final String insight;
}

class LifeBalanceScores {
  const LifeBalanceScores({
    required this.mental,
    required this.physical,
    required this.spiritual,
    required this.creative,
    required this.social,
  });

  final double mental;     // 0.0 - 1.0
  final double physical;   // 0.0 - 1.0
  final double spiritual;  // 0.0 - 1.0
  final double creative;   // 0.0 - 1.0
  final double social;     // 0.0 - 1.0
}

class LifeCorrelatorResult {
  const LifeCorrelatorResult({
    required this.correlations,
    required this.balanceScores,
    required this.headlineInsight,
    required this.totalDaysAnalyzed,
    this.isAIGenerated = false,
  });

  final List<HabitMoodCorrelation> correlations;
  final LifeBalanceScores balanceScores;
  final String headlineInsight;
  final int totalDaysAnalyzed;
  final bool isAIGenerated;
}

class LifeCorrelator {
  final AIService? _aiService;

  const LifeCorrelator([this._aiService]);

  static double scoreForMood(String? moodName) {
    if (moodName == null) return 3.0;
    final lower = moodName.toLowerCase();
    if (lower.contains('ecstatic') || lower.contains('great') || lower.contains('joyful') || lower.contains('blessed')) return 5.0;
    if (lower.contains('happy') || lower.contains('good') || lower.contains('excited') || lower.contains('grateful')) return 4.5;
    if (lower.contains('calm') || lower.contains('peaceful') || lower.contains('thoughtful') || lower.contains('content')) return 4.0;
    if (lower.contains('neutral') || lower.contains('okay') || lower.contains('busy')) return 3.0;
    if (lower.contains('tired') || lower.contains('sad') || lower.contains('bored')) return 2.0;
    if (lower.contains('anxious') || lower.contains('stressed') || lower.contains('frustrated') || lower.contains('angry')) return 1.5;
    return 3.0;
  }

  /// Synchronous heuristic calculation for baseline results.
  LifeCorrelatorResult analyze({
    required List<DiaryEntry> entries,
    required Map<String, Mood> moodLookup,
    required List<RoutineTask> tasks,
    required List<RoutineCompletion> completions,
  }) {
    if (tasks.isEmpty && entries.isEmpty) {
      return const LifeCorrelatorResult(
        correlations: [],
        balanceScores: LifeBalanceScores(
          mental: 0.0,
          physical: 0.0,
          spiritual: 0.0,
          creative: 0.0,
          social: 0.0,
        ),
        headlineInsight: 'Log your routines and moods consistently to discover deep life patterns.',
        totalDaysAnalyzed: 0,
        isAIGenerated: false,
      );
    }

    // Build day -> mood score map (date format YYYY-MM-DD)
    final Map<String, double> dayMoodScores = {};
    for (final entry in entries) {
      final key = '${entry.entryDate.year}-${entry.entryDate.month.toString().padLeft(2, '0')}-${entry.entryDate.day.toString().padLeft(2, '0')}';
      final mood = entry.moodId != null ? moodLookup[entry.moodId] : null;
      final score = scoreForMood(mood?.name);
      dayMoodScores[key] = score;
    }

    final totalDays = dayMoodScores.length;
    final overallAvgMood = dayMoodScores.isNotEmpty
        ? dayMoodScores.values.reduce((a, b) => a + b) / dayMoodScores.length
        : 3.0;

    final List<HabitMoodCorrelation> correlations = [];

    for (final task in tasks) {
      final taskCompletions = completions.where((c) => c.taskId == task.id && c.completed).toList();
      final Set<String> completedDateKeys = {};
      for (final c in taskCompletions) {
        final d = c.date;
        completedDateKeys.add('${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}');
      }

      final List<double> withScores = [];
      final List<double> withoutScores = [];

      dayMoodScores.forEach((dateKey, score) {
        if (completedDateKeys.contains(dateKey)) {
          withScores.add(score);
        } else {
          withoutScores.add(score);
        }
      });

      final avgWith = withScores.isNotEmpty
          ? withScores.reduce((a, b) => a + b) / withScores.length
          : overallAvgMood;
      final avgWithout = withoutScores.isNotEmpty
          ? withoutScores.reduce((a, b) => a + b) / withoutScores.length
          : overallAvgMood;

      final diff = avgWith - avgWithout;
      final boostPct = avgWithout > 0 ? (diff / avgWithout) * 100 : 0.0;

      String strength = 'Neutral';
      String insight = 'Completing "${task.title}" has a gentle, stabilizing effect on your days.';

      if (boostPct >= 15.0) {
        strength = 'Strong Positive';
        insight = 'Completing "${task.title}" strongly elevates your mood (+${boostPct.toStringAsFixed(0)}% boost).';
      } else if (boostPct >= 5.0) {
        strength = 'Moderate Positive';
        insight = 'Consistent "${task.title}" correlates with noticeably calmer, brighter days.';
      } else if (boostPct <= -15.0) {
        strength = 'Strong Inversion';
        insight = 'You tend to log "${task.title}" on demanding or stressful days.';
      } else if (boostPct <= -5.0) {
        strength = 'Slight Inversion';
        insight = 'Days with "${task.title}" show slightly higher emotional sensitivity.';
      }

      correlations.add(HabitMoodCorrelation(
        taskId: task.id,
        taskTitle: task.title,
        taskIcon: '🌱',
        completedCount: taskCompletions.length,
        avgMoodWithHabit: double.parse(avgWith.toStringAsFixed(1)),
        avgMoodWithoutHabit: double.parse(avgWithout.toStringAsFixed(1)),
        percentageBoost: double.parse(boostPct.toStringAsFixed(1)),
        correlationStrength: strength,
        insight: insight,
      ));
    }

    // Sort by strongest positive boost first
    correlations.sort((a, b) => b.percentageBoost.compareTo(a.percentageBoost));

    // Calculate Life Balance Wheel scores (0.0 to 1.0)
    double spiritualScore = 0.0;
    double mentalScore = 0.0;
    double physicalScore = 0.0;
    double creativeScore = 0.0;
    double socialScore = 0.0;

    // 1. Routine Tasks Contribution
    for (final task in tasks) {
      final t = task.title.toLowerCase();
      final completionCount = completions.where((c) => c.taskId == task.id && c.completed).length;
      final habitWeight = (completionCount / (totalDays > 0 ? totalDays : 1)).clamp(0.0, 1.0) * 0.45;

      if (_matchesSpiritual(t)) spiritualScore += habitWeight;
      if (_matchesMental(t)) mentalScore += habitWeight;
      if (_matchesPhysical(t)) physicalScore += habitWeight;
      if (_matchesCreative(t)) creativeScore += habitWeight;
      if (_matchesSocial(t)) socialScore += habitWeight;
    }

    // 2. Diary Entries & Writing Content Contribution
    for (final entry in entries) {
      final text = '${entry.title ?? ""} ${entry.content}'.toLowerCase();
      final lengthWeight = (entry.wordCount / 200).clamp(0.05, 0.25);

      if (_matchesSpiritual(text)) spiritualScore += lengthWeight * 0.4;
      if (_matchesMental(text)) mentalScore += lengthWeight * 0.4;
      if (_matchesPhysical(text)) physicalScore += lengthWeight * 0.4;
      if (_matchesCreative(text)) creativeScore += lengthWeight * 0.5;
      if (_matchesSocial(text)) socialScore += lengthWeight * 0.4;
    }

    final topPositive = correlations.isNotEmpty && correlations.first.percentageBoost > 5
        ? correlations.first
        : null;

    final headline = topPositive != null
        ? 'Your strongest mood catalyst is "${topPositive.taskTitle}" (+${topPositive.percentageBoost.toStringAsFixed(0)}% boost).'
        : 'Consistent daily routines bring steady emotional balance across your week.';

    return LifeCorrelatorResult(
      correlations: correlations,
      balanceScores: LifeBalanceScores(
        mental: double.parse(mentalScore.clamp(0.0, 0.98).toStringAsFixed(2)),
        physical: double.parse(physicalScore.clamp(0.0, 0.98).toStringAsFixed(2)),
        spiritual: double.parse(spiritualScore.clamp(0.0, 0.98).toStringAsFixed(2)),
        creative: double.parse(creativeScore.clamp(0.0, 0.98).toStringAsFixed(2)),
        social: double.parse(socialScore.clamp(0.0, 0.98).toStringAsFixed(2)),
      ),
      headlineInsight: headline,
      totalDaysAnalyzed: totalDays,
      isAIGenerated: false,
    );
  }

  /// Asynchronous calculation with real Safina AI psychological analysis.
  Future<LifeCorrelatorResult> analyzeAsync({
    required List<DiaryEntry> entries,
    required Map<String, Mood> moodLookup,
    required List<RoutineTask> tasks,
    required List<RoutineCompletion> completions,
  }) async {
    final baseResult = analyze(
      entries: entries,
      moodLookup: moodLookup,
      tasks: tasks,
      completions: completions,
    );

    if (_aiService == null || !_aiService.isConfigured || (entries.isEmpty && tasks.isEmpty)) {
      return baseResult;
    }

    try {
      final scores = baseResult.balanceScores;
      final corrSummary = baseResult.correlations.take(5).map((c) =>
        '• "${c.taskTitle}": ${c.completedCount} completions, boost: ${c.percentageBoost.toStringAsFixed(1)}% (${c.correlationStrength})'
      ).join('\n');

      final prompt = '''
User's Life Balance Wheel Metrics:
- Mental Score: ${(scores.mental * 100).toStringAsFixed(0)}%
- Physical Score: ${(scores.physical * 100).toStringAsFixed(0)}%
- Spiritual Score: ${(scores.spiritual * 100).toStringAsFixed(0)}%
- Creative Score: ${(scores.creative * 100).toStringAsFixed(0)}%
- Social Score: ${(scores.social * 100).toStringAsFixed(0)}%
- Days Analyzed: ${baseResult.totalDaysAnalyzed}

Routine Habit Correlations:
${corrSummary.isNotEmpty ? corrSummary : 'No routine correlations logged yet.'}

You are Safina, the intelligent life-balance companion in Dear Diary.
Analyze how the writer's routines, creative energy, and daily practices balance together.
Output strict JSON:
{
  "headlineInsight": "A sharp, deeply perceptive 1-2 sentence realization summarizing their balance dynamics and standout habits.",
  "correlationInsights": [
    {
      "taskTitle": "exact title of routine",
      "insight": "1 warm sentence explaining why this habit affects their emotional equilibrium."
    }
  ]
}
''';

      final jsonResult = await _aiService.generateJSON(AIJsonRequest(
        prompt: prompt,
        task: AITask.reasoning,
        systemPrompt: '''
You are Safina, analyzing personal life balance with psychological insight and compassion.
Provide truthful, resonant observations. Output ONLY strict JSON.
''',
        temperature: 0.6,
      ));

      final aiHeadline = jsonResult['headlineInsight'] as String?;
      final rawCorrInsights = jsonResult['correlationInsights'] as List<dynamic>?;

      List<HabitMoodCorrelation> updatedCorrelations = baseResult.correlations;
      if (rawCorrInsights != null && rawCorrInsights.isNotEmpty) {
        final insightMap = <String, String>{};
        for (final item in rawCorrInsights) {
          final m = item as Map<String, dynamic>;
          final t = m['taskTitle'] as String?;
          final ins = m['insight'] as String?;
          if (t != null && ins != null) {
            insightMap[t.toLowerCase()] = ins;
          }
        }

        updatedCorrelations = baseResult.correlations.map((c) {
          final customInsight = insightMap[c.taskTitle.toLowerCase()];
          if (customInsight != null && customInsight.isNotEmpty) {
            return HabitMoodCorrelation(
              taskId: c.taskId,
              taskTitle: c.taskTitle,
              taskIcon: c.taskIcon,
              completedCount: c.completedCount,
              avgMoodWithHabit: c.avgMoodWithHabit,
              avgMoodWithoutHabit: c.avgMoodWithoutHabit,
              percentageBoost: c.percentageBoost,
              correlationStrength: c.correlationStrength,
              insight: OutputCleaner.clean(customInsight),
            );
          }
          return c;
        }).toList();
      }

      return LifeCorrelatorResult(
        correlations: updatedCorrelations,
        balanceScores: baseResult.balanceScores,
        headlineInsight: OutputCleaner.clean(aiHeadline ?? baseResult.headlineInsight),
        totalDaysAnalyzed: baseResult.totalDaysAnalyzed,
        isAIGenerated: true,
      );
    } catch (_) {
      return baseResult;
    }
  }

  static bool _matchesSpiritual(String s) {
    return s.contains('مغرب') ||
        s.contains('تہجد') ||
        s.contains('ظہر') ||
        s.contains('فجر') ||
        s.contains('عصر') ||
        s.contains('عشاء') ||
        s.contains('نماز') ||
        s.contains('قرآن') ||
        s.contains('تلاوت') ||
        s.contains('دعا') ||
        s.contains('ذکر') ||
        s.contains('شکر') ||
        s.contains('عبادت') ||
        s.contains('prayer') ||
        s.contains('quran') ||
        s.contains('namaz') ||
        s.contains('reflect') ||
        s.contains('gratitude') ||
        s.contains('spiritual') ||
        s.contains('faith');
  }

  static bool _matchesMental(String s) {
    return s.contains('مطالعہ') ||
        s.contains('کتاب') ||
        s.contains('سبق') ||
        s.contains('علم') ||
        s.contains('فکر') ||
        s.contains('سوچ') ||
        s.contains('read') ||
        s.contains('study') ||
        s.contains('learn') ||
        s.contains('focus') ||
        s.contains('meditat') ||
        s.contains('knowledge') ||
        s.contains('book');
  }

  static bool _matchesPhysical(String s) {
    return s.contains('ورزش') ||
        s.contains('سیر') ||
        s.contains('پانی') ||
        s.contains('نیند') ||
        s.contains('صحت') ||
        s.contains('دوڑ') ||
        s.contains('جم') ||
        s.contains('walk') ||
        s.contains('run') ||
        s.contains('gym') ||
        s.contains('workout') ||
        s.contains('water') ||
        s.contains('sleep') ||
        s.contains('health') ||
        s.contains('exercise');
  }

  static bool _matchesCreative(String s) {
    return s.contains('شاعری') ||
        s.contains('تحریر') ||
        s.contains('تخلیق') ||
        s.contains('رنگ') ||
        s.contains('فن') ||
        s.contains('ناول') ||
        s.contains('کہانی') ||
        s.contains('کافکا') ||
        s.contains('افسانہ') ||
        s.contains('write') ||
        s.contains('draw') ||
        s.contains('art') ||
        s.contains('code') ||
        s.contains('diary') ||
        s.contains('story') ||
        s.contains('poetry');
  }

  static bool _matchesSocial(String s) {
    return s.contains('خاندان') ||
        s.contains('دوست') ||
        s.contains('ملاقات') ||
        s.contains('گفتگو') ||
        s.contains('امی') ||
        s.contains('ابو') ||
        s.contains('احباب') ||
        s.contains('call') ||
        s.contains('family') ||
        s.contains('friend') ||
        s.contains('meet') ||
        s.contains('social') ||
        s.contains('talk');
  }
}
