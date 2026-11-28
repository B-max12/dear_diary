import '../../../domain/entities/diary_entry.dart';
import '../../../domain/entities/mood.dart';
import '../../../domain/entities/mood_intelligence.dart';
import '../../../domain/services/mood_intelligence_calculator.dart';
import '../core/ai_service.dart';
import '../core/ai_types.dart';

/// Generates a poetic, compassionate emotional weather report
/// using Safina AI, with deterministic heuristic fallback when offline.
class EmotionalWeatherGenerator {
  const EmotionalWeatherGenerator(this._aiService);

  final AIService? _aiService;

  Future<EmotionalWeatherReport> generate({
    required List<DiaryEntry> last7DaysEntries,
    required Map<String, Mood> moodLookup,
    required DateTime now,
  }) async {
    final startDate = now.subtract(const Duration(days: 6));
    final endDate = now;

    // Filter to last 7 days first
    var entries = last7DaysEntries.where((e) {
      if (e.deletedAt != null) return false;
      return !e.entryDate.isBefore(DateTime(startDate.year, startDate.month, startDate.day)) &&
          !e.entryDate.isAfter(DateTime(endDate.year, endDate.month, endDate.day));
    }).toList();

    // If 7-day window has few/no entries, expand to the most recent active entries
    if (entries.length < 3) {
      final activeEntries = last7DaysEntries.where((e) => e.deletedAt == null).toList();
      if (activeEntries.isNotEmpty) {
        entries = activeEntries.take(10).toList();
      }
    }

    // Calculate valence metrics
    var totalValence = 0.0;
    var moodCount = 0;
    final moodFrequency = <String, int>{};

    for (final e in entries) {
      if (e.moodId != null && moodLookup.containsKey(e.moodId)) {
        final m = moodLookup[e.moodId]!;
        totalValence += MoodIntelligenceCalculator.getValence(m);
        moodCount++;
        moodFrequency[m.name] = (moodFrequency[m.name] ?? 0) + 1;
      }
    }

    final avgValence = moodCount > 0 ? (totalValence / moodCount) : 0.2;

    // Deterministic fallback report (personalized with actual data)
    final fallbackReport = _buildFallbackReport(
      avgValence: avgValence,
      moodFrequency: moodFrequency,
      entries: entries,
      startDate: startDate,
      endDate: endDate,
      now: now,
    );

    // If AI service is unavailable or unconfigured, return compassionate fallback
    if (_aiService == null || !_aiService.isConfigured) {
      return fallbackReport;
    }

    try {
      final entriesSummary = entries.take(12).map((e) {
        final dateStr = '${e.entryDate.year}-${e.entryDate.month.toString().padLeft(2, '0')}-${e.entryDate.day.toString().padLeft(2, '0')}';
        final moodName = e.moodId != null ? moodLookup[e.moodId]?.name : 'Unspecified';
        final title = (e.title != null && e.title!.isNotEmpty) ? '"${e.title}"' : 'Untitled Entry';
        final snippet = e.content.trim().isNotEmpty
            ? (e.content.length > 200 ? '${e.content.substring(0, 200)}...' : e.content)
            : 'Brief reflection';
        return '• $dateStr [$moodName] $title: $snippet';
      }).join('\n');

      final topMoods = moodFrequency.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      final topMoodNames = topMoods.take(3).map((e) => '${e.key} (${e.value}x)').join(', ');

      final prompt = '''
User's recent journal entries:
$entriesSummary

Emotional Metrics:
- Total recent entries analyzed: ${entries.length}
- Average emotional valence: ${avgValence.toStringAsFixed(2)} (-1.0 to +1.0 scale)
- Prominent moods: ${topMoodNames.isNotEmpty ? topMoodNames : 'Quiet contemplation'}

Read the user's authentic thoughts and experiences from their entries above.
Craft an imaginative, poetic, real-time "Emotional Weather Report" reflecting their actual journey.
Output strict JSON with this exact format:
{
  "weatherCondition": "A vivid 2-4 word weather metaphor (e.g. Amber Sunbreak After Morning Mist, Crisp Autumn Winds, Luminous Starfield)",
  "icon": "A weather/sky emoji that visually fits (e.g. 🌤️, ☀️, 🌧️, 🌈, 🌙, ⛅, 🌊, 🍂)",
  "headline": "A poetic, deeply resonant 1-line quote summarizing their current emotional season",
  "summary": "2-3 empathetic sentences describing the emotional arc and themes seen in their actual entries, acknowledging what they've felt and lived through.",
  "encouragement": "A warm, grounded, uplifting takeaway to carry into tomorrow."
}
''';

      final jsonResult = await _aiService.generateJSON(AIJsonRequest(
        prompt: prompt,
        task: AITask.summarization,
        systemPrompt: '''
You are Safina, the empathetic and insightful diary companion in Dear Diary.
You speak with the warmth, intimacy, and poetic elegance of a handwritten letter.
You read the author's real entries carefully and reflect their genuine feelings back to them.
Never sound generic, clinical, or repetitive. Be specific to the thoughts they shared.
Output ONLY strict JSON.
''',
        temperature: 0.7,
      ));

      final condition = jsonResult['weatherCondition'] as String? ?? fallbackReport.weatherCondition;
      final icon = jsonResult['icon'] as String? ?? fallbackReport.icon;
      final headline = jsonResult['headline'] as String? ?? fallbackReport.headline;
      final summary = jsonResult['summary'] as String? ?? fallbackReport.summary;
      final encouragement = jsonResult['encouragement'] as String? ?? fallbackReport.encouragement;

      return EmotionalWeatherReport(
        weatherCondition: condition,
        icon: icon,
        headline: headline,
        summary: summary,
        encouragement: encouragement,
        startDate: startDate,
        endDate: endDate,
        generatedAt: now,
        isAIGenerated: true,
      );
    } catch (_) {
      return fallbackReport;
    }
  }

  EmotionalWeatherReport _buildFallbackReport({
    required double avgValence,
    required Map<String, int> moodFrequency,
    required List<DiaryEntry> entries,
    required DateTime startDate,
    required DateTime endDate,
    required DateTime now,
  }) {
    if (entries.isEmpty) {
      return EmotionalWeatherReport(
        weatherCondition: 'No Entries Recorded',
        icon: '📝',
        headline: 'No diary entries logged for this period',
        summary:
            'No mood or journal entries have been recorded yet. As you record your daily thoughts and moods, an emotional weather trend will be calculated from your data.',
        encouragement:
            'Write an entry today with your mood to track your emotional weather pattern.',
        startDate: startDate,
        endDate: endDate,
        generatedAt: now,
        isAIGenerated: false,
      );
    }

    final sortedMoods = moodFrequency.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final topMoodName = sortedMoods.isNotEmpty ? sortedMoods.first.key : 'Neutral';
    final topMoodCount = sortedMoods.isNotEmpty ? sortedMoods.first.value : entries.length;

    if (avgValence >= 0.4) {
      return EmotionalWeatherReport(
        weatherCondition: 'Predominantly Sunny & Positive',
        icon: '☀️',
        headline: 'Positive mood trend led by $topMoodName',
        summary:
            'Across ${entries.length} ${entries.length == 1 ? 'reflection' : 'reflections'} analyzed, your emotional valence averaged +${avgValence.toStringAsFixed(1)} (on a -1.0 to +1.0 scale). The most frequent recorded mood was $topMoodName ($topMoodCount ${topMoodCount == 1 ? 'entry' : 'entries'}).',
        encouragement:
            'Your recorded entries indicate an uplifting and productive emotional period.',
        startDate: startDate,
        endDate: endDate,
        generatedAt: now,
        isAIGenerated: false,
      );
    } else if (avgValence >= 0.0) {
      return EmotionalWeatherReport(
        weatherCondition: 'Steady & Balanced Skies',
        icon: '🌤️',
        headline: 'Balanced emotional baseline centered on $topMoodName',
        summary:
            'Your emotional baseline remained centered with an average valence of +${avgValence.toStringAsFixed(1)} across ${entries.length} ${entries.length == 1 ? 'entry' : 'entries'}. Primary mood logged: $topMoodName ($topMoodCount ${topMoodCount == 1 ? 'time' : 'times'}).',
        encouragement:
            'Steady consistency provides strong mental clarity and grounded routines.',
        startDate: startDate,
        endDate: endDate,
        generatedAt: now,
        isAIGenerated: false,
      );
    } else if (avgValence >= -0.4) {
      return EmotionalWeatherReport(
        weatherCondition: 'Partly Overcast & Variable',
        icon: '⛅',
        headline: 'Mixed emotional range with periods of $topMoodName',
        summary:
            'Your ${entries.length} recent entries recorded varied emotions with an average valence of ${avgValence.toStringAsFixed(1)}. The most common mood was $topMoodName ($topMoodCount ${topMoodCount == 1 ? 'entry' : 'entries'}).',
        encouragement:
            'Fluctuations in mood are natural when balancing busy daily demands.',
        startDate: startDate,
        endDate: endDate,
        generatedAt: now,
        isAIGenerated: false,
      );
    } else {
      return EmotionalWeatherReport(
        weatherCondition: 'Stormy & Lower Energy',
        icon: '🌧️',
        headline: 'Challenging emotional period reflected in pages',
        summary:
            'Your reflections reflect lower-energy or difficult moments, with an average valence of ${avgValence.toStringAsFixed(1)} across ${entries.length} ${entries.length == 1 ? 'entry' : 'entries'}. Most logged state: $topMoodName ($topMoodCount ${topMoodCount == 1 ? 'entry' : 'entries'}).',
        encouragement:
            'Writing honestly through difficult seasons helps process and release mental tension.',
        startDate: startDate,
        endDate: endDate,
        generatedAt: now,
        isAIGenerated: false,
      );
    }
  }
}
