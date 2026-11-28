import '../../../domain/entities/diary_entry.dart';
import '../../../domain/entities/mood.dart';
import '../core/ai_service.dart';
import '../core/ai_types.dart';
import '../core/output_cleaner.dart';

/// Data point for the emotional arc trajectory.
class EmotionArcPoint {
  final DateTime date;
  final double valence; // -1.0 (deep sadness/grief) to +1.0 (bliss/joy)
  final String dominantMood;
  final String noteSnippet;

  const EmotionArcPoint({
    required this.date,
    required this.valence,
    required this.dominantMood,
    required this.noteSnippet,
  });
}

/// Trigger pattern identified across diary entries.
class EmotionalTriggerPattern {
  final String triggerKeyword;
  final double averageImpact; // Delta on valence
  final int occurrenceCount;
  final String insight;

  const EmotionalTriggerPattern({
    required this.triggerKeyword,
    required this.averageImpact,
    required this.occurrenceCount,
    required this.insight,
  });
}

/// Emotion Arc Result containing the trajectory and Safina's narrative wisdom.
class EmotionArcReport {
  final List<EmotionArcPoint> points;
  final double resilienceScore; // 0.0 to 100.0
  final List<EmotionalTriggerPattern> triggers;
  final String narrativeWisdom;
  final bool isAIGenerated;

  const EmotionArcReport({
    required this.points,
    required this.resilienceScore,
    required this.triggers,
    required this.narrativeWisdom,
    this.isAIGenerated = false,
  });
}

/// Service computing weekly and monthly emotional trajectory arcs,
/// psychological resilience scores, and real AI-driven narrative synthesis from Safina.
class EmotionArcService {
  final AIService? _aiService;

  const EmotionArcService([this._aiService]);

  /// Analyzes entries asynchronously with Safina AI narrative synthesis,
  /// falling back gracefully to heuristic computation if offline or unconfigured.
  Future<EmotionArcReport> analyzeEntries(
    List<DiaryEntry> entries, {
    Map<String, Mood> moodLookup = const {},
  }) async {
    if (entries.isEmpty) {
      return const EmotionArcReport(
        points: [],
        resilienceScore: 50.0,
        triggers: [],
        narrativeWisdom: 'No diary entries recorded for this timeframe yet.',
        isAIGenerated: false,
      );
    }

    final sorted = List<DiaryEntry>.from(entries)
      ..sort((a, b) => a.entryDate.compareTo(b.entryDate));

    final points = <EmotionArcPoint>[];

    for (final entry in sorted) {
      final moodObj = entry.moodId != null ? moodLookup[entry.moodId] : null;
      final moodName = moodObj?.name ?? entry.moodId;
      final valence = _mapMoodToValence(moodName);
      final snippet = entry.plainTextContent.length > 60
          ? '${entry.plainTextContent.substring(0, 60)}...'
          : entry.plainTextContent;

      points.add(
        EmotionArcPoint(
          date: entry.entryDate,
          valence: valence,
          dominantMood: moodObj != null ? '${moodObj.icon} ${moodObj.name}' : (entry.moodId != null ? 'Reflective' : 'Reflective'),
          noteSnippet: snippet,
        ),
      );
    }

    // Dynamic Resilience Calculation:
    // 1. Rebounds from negative dips back toward positive/calm baseline
    // 2. Proportion of healthy positive/calm states
    double reboundCount = 0;
    double positiveCount = 0;
    for (int i = 0; i < points.length; i++) {
      if (points[i].valence >= 0.2) positiveCount++;
      if (i > 0) {
        if (points[i - 1].valence < 0.1 && points[i].valence > points[i - 1].valence) {
          reboundCount++;
        }
      }
    }

    final reboundRatio = points.length > 1 ? reboundCount / (points.length - 1) : 0.5;
    final positiveRatio = points.isNotEmpty ? positiveCount / points.length : 0.5;

    // Weighted index: 55% recovery agility + 45% positive baseline
    final rawResilience = 45.0 + (reboundRatio * 35.0) + (positiveRatio * 20.0);
    final resilienceScore = double.parse(rawResilience.clamp(25.0, 96.0).toStringAsFixed(1));

    // Heuristic triggers as baseline fallback
    final fallbackTriggers = _extractTriggersHeuristic(sorted);
    final fallbackWisdom = OutputCleaner.clean(_generateNarrativeHeuristic(points, resilienceScore, fallbackTriggers));

    // If AI service is not available or not configured, return heuristic baseline
    if (_aiService == null || !_aiService.isConfigured) {
      return EmotionArcReport(
        points: points,
        resilienceScore: resilienceScore,
        triggers: fallbackTriggers,
        narrativeWisdom: fallbackWisdom,
        isAIGenerated: false,
      );
    }

    try {
      // Build summary of journal entries for Safina
      final entriesSummary = sorted.take(15).map((e) {
        final d = '${e.entryDate.year}-${e.entryDate.month.toString().padLeft(2, '0')}-${e.entryDate.day.toString().padLeft(2, '0')}';
        final mood = e.moodId ?? 'Unspecified';
        final text = e.plainTextContent.trim();
        final preview = text.length > 160 ? '${text.substring(0, 160)}...' : text;
        return '• $d [$mood]: $preview';
      }).join('\n');

      final prompt = '''
User's Chronological Journal Trajectory:
$entriesSummary

Psychological Metrics:
- Total Entries Analyzed: ${sorted.length}
- Calculated Resilience Score: ${resilienceScore.toStringAsFixed(1)}% (Ability to rebound from emotional dips)
- Net Emotional Valence Arc: ${points.map((p) => p.valence.toStringAsFixed(1)).join(' → ')}

You are Safina, the compassionate AI confidante.
Analyze the user's authentic personal journey reflected in their entries above.
Provide a personalized psychological synthesis and identify 2-4 real life triggers or themes evident in what they wrote.

Return ONLY strict JSON in this exact structure:
{
  "narrativeWisdom": "2-3 empathetic paragraphs analyzing their emotional trajectory, acknowledging the specific struggles or joys mentioned in their entries, highlighting how their resilience played out, and offering grounding wisdom.",
  "triggers": [
    {
      "triggerKeyword": "theme or catalyst keyword (e.g. Work Deadlines, Quiet Evenings, Family Conversations)",
      "insight": "1-2 perceptive sentences explaining how this catalyst impacted their feelings based on their actual entries.",
      "averageImpact": 0.4
    }
  ]
}
''';

      final jsonResult = await _aiService.generateJSON(AIJsonRequest(
        prompt: prompt,
        task: AITask.reasoning,
        systemPrompt: '''
You are Safina, the wise, warm, and deeply intuitive companion in Dear Diary.
You never write generic templates. You carefully read what the user actually lived through and quote or directly reflect their authentic thoughts with dignity and empathy.
Output ONLY strict JSON.
''',
        temperature: 0.65,
      ));

      final aiWisdom = jsonResult['narrativeWisdom'] as String?;
      final rawTriggers = jsonResult['triggers'] as List<dynamic>?;

      List<EmotionalTriggerPattern> parsedTriggers = fallbackTriggers;
      if (rawTriggers != null && rawTriggers.isNotEmpty) {
        parsedTriggers = rawTriggers.map((t) {
          final map = t as Map<String, dynamic>;
          return EmotionalTriggerPattern(
            triggerKeyword: map['triggerKeyword'] as String? ?? 'Reflection',
            averageImpact: (map['averageImpact'] as num?)?.toDouble() ?? 0.3,
            occurrenceCount: 1,
            insight: map['insight'] as String? ?? 'Noticeable emotional correlation in your writing.',
          );
        }).toList();
      }

      if (aiWisdom != null && aiWisdom.trim().isNotEmpty) {
        return EmotionArcReport(
          points: points,
          resilienceScore: resilienceScore,
          triggers: parsedTriggers,
          narrativeWisdom: OutputCleaner.clean(aiWisdom),
          isAIGenerated: true,
        );
      }

      return EmotionArcReport(
        points: points,
        resilienceScore: resilienceScore,
        triggers: fallbackTriggers,
        narrativeWisdom: fallbackWisdom,
        isAIGenerated: false,
      );
    } catch (_) {
      return EmotionArcReport(
        points: points,
        resilienceScore: resilienceScore,
        triggers: fallbackTriggers,
        narrativeWisdom: fallbackWisdom,
        isAIGenerated: false,
      );
    }
  }

  static double _mapMoodToValence(String? mood) {
    if (mood == null) return 0.25;
    final m = mood.toLowerCase();
    if (m.contains('joy') || m.contains('happy') || m.contains('grateful') || m.contains('bliss') || m.contains('ecstatic') || m.contains('great') || m.contains('excited') || m.contains('blessed')) {
      return 0.85;
    }
    if (m.contains('peace') || m.contains('calm') || m.contains('content') || m.contains('serene') || m.contains('thoughtful') || m.contains('good')) {
      return 0.50;
    }
    if (m.contains('neutral') || m.contains('okay') || m.contains('reflective') || m.contains('busy')) {
      return 0.10;
    }
    if (m.contains('tired') || m.contains('bored') || m.contains('exhaust')) {
      return -0.35;
    }
    if (m.contains('anxious') || m.contains('stress') || m.contains('fear') || m.contains('overwhelm') || m.contains('worry')) {
      return -0.60;
    }
    if (m.contains('angry') || m.contains('frustrat') || m.contains('rage') || m.contains('annoy')) {
      return -0.65;
    }
    if (m.contains('sad') || m.contains('grief') || m.contains('heartbreak') || m.contains('cry') || m.contains('down') || m.contains('depress')) {
      return -0.75;
    }
    return 0.25; // default mild positive/reflective
  }

  static List<EmotionalTriggerPattern> _extractTriggersHeuristic(List<DiaryEntry> entries) {
    final candidateWords = {
      'work': 'Demands at work correlate with heightened evening tension.',
      'sleep': 'Nights with disrupted rest consistently precede lower mood scores.',
      'family': 'Family conversations evoke deep, multifaceted emotional currents.',
      'nature': 'Time outdoors or walking creates noticeable psychological calm.',
      'project': 'Milestones achieved on personal projects spark substantial surges in optimism.',
      'rain': 'Rainy days induce quiet contemplation and gentle poetic yearning.',
    };

    final triggers = <EmotionalTriggerPattern>[];

    for (final entry in candidateWords.entries) {
      final matches = entries.where(
        (e) => e.plainTextContent.toLowerCase().contains(entry.key),
      ).toList();

      if (matches.length >= 2) {
        triggers.add(
          EmotionalTriggerPattern(
            triggerKeyword: entry.key,
            averageImpact: matches.length * 0.15,
            occurrenceCount: matches.length,
            insight: entry.value,
          ),
        );
      }
    }

    return triggers;
  }

  static String _generateNarrativeHeuristic(
    List<EmotionArcPoint> points,
    double resilience,
    List<EmotionalTriggerPattern> triggers,
  ) {
    if (points.isEmpty) {
      return 'No entry data recorded yet to compute emotional trajectory.';
    }

    final buffer = StringBuffer();
    buffer.writeln(
      'Based on ${points.length} recorded journal ${points.length == 1 ? 'entry' : 'entries'}, your calculated emotional resilience index is ${resilience.toStringAsFixed(0)}%. '
      'This metric measures how consistently your mood returns toward an emotional baseline following challenging days.',
    );

    if (triggers.isNotEmpty) {
      buffer.writeln();
      buffer.writeln('Identified pattern correlations:');
      for (final t in triggers) {
        buffer.writeln('• ${t.triggerKeyword.toUpperCase()} (${t.occurrenceCount}x): ${t.insight}');
      }
    }

    return buffer.toString();
  }
}
