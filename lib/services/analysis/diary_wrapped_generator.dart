import '../../domain/entities/diary_entry.dart';
import '../../domain/entities/mood.dart';
import '../ai/core/ai_service.dart';
import '../ai/core/ai_types.dart';
import '../ai/core/output_cleaner.dart';

class DiaryWrappedData {
  const DiaryWrappedData({
    required this.year,
    required this.totalWords,
    required this.totalEntries,
    required this.happiestMonth,
    required this.mostActiveDay,
    required this.dominantMoodName,
    required this.dominantMoodEmoji,
    required this.safinaLetter,
    required this.topThemes,
    this.isAIGenerated = false,
  });

  final int year;
  final int totalWords;
  final int totalEntries;
  final String happiestMonth;
  final String mostActiveDay;
  final String dominantMoodName;
  final String dominantMoodEmoji;
  final String safinaLetter;
  final List<String> topThemes;
  final bool isAIGenerated;
}

class DiaryWrappedGenerator {
  final AIService? _aiService;

  const DiaryWrappedGenerator([this._aiService]);

  static const List<String> _monthNames = [
    '', 'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December'
  ];

  static const List<String> _dayNames = [
    '', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'
  ];

  Future<DiaryWrappedData> generate({
    required int year,
    required List<DiaryEntry> allEntries,
    required Map<String, Mood> moodLookup,
  }) async {
    final yearEntries = allEntries.where((e) => e.entryDate.year == year).toList()
      ..sort((a, b) => a.entryDate.compareTo(b.entryDate));

    if (yearEntries.isEmpty) {
      return DiaryWrappedData(
        year: year,
        totalWords: 0,
        totalEntries: 0,
        happiestMonth: 'None',
        mostActiveDay: 'None',
        dominantMoodName: 'None',
        dominantMoodEmoji: '📝',
        safinaLetter: 'No diary entries were recorded for $year. Begin writing reflections to compile your annual Wrapped summary.',
        topThemes: const ['Journaling'],
        isAIGenerated: false,
      );
    }

    int totalWords = 0;
    final Map<int, int> monthEntriesCount = {};
    final Map<int, int> dayOfWeekCount = {};
    final Map<String, int> moodCount = {};

    for (final e in yearEntries) {
      totalWords += e.wordCount > 0 ? e.wordCount : (e.content.split(RegExp(r'\s+')).where((s) => s.isNotEmpty).length);
      monthEntriesCount[e.entryDate.month] = (monthEntriesCount[e.entryDate.month] ?? 0) + 1;
      dayOfWeekCount[e.entryDate.weekday] = (dayOfWeekCount[e.entryDate.weekday] ?? 0) + 1;

      if (e.moodId != null) {
        final mood = moodLookup[e.moodId];
        if (mood != null) {
          moodCount[mood.name] = (moodCount[mood.name] ?? 0) + 1;
        }
      }
    }

    int happiestMonthNum = 1;
    int maxMonthCount = -1;
    monthEntriesCount.forEach((month, count) {
      if (count > maxMonthCount) {
        maxMonthCount = count;
        happiestMonthNum = month;
      }
    });

    int activeDayNum = 1;
    int maxDayCount = -1;
    dayOfWeekCount.forEach((day, count) {
      if (count > maxDayCount) {
        maxDayCount = count;
        activeDayNum = day;
      }
    });

    String dominantMood = 'Thoughtful';
    int maxMoodCount = -1;
    moodCount.forEach((mood, count) {
      if (count > maxMoodCount) {
        maxMoodCount = count;
        dominantMood = mood;
      }
    });

    Mood? matchedMood;
    for (final m in moodLookup.values) {
      if (m.name.toLowerCase() == dominantMood.toLowerCase()) {
        matchedMood = m;
        break;
      }
    }

    final fallbackLetter = 'Annual Journaling Retrospective ($year)\n\n'
        'Over the course of $year, you recorded $totalWords words across ${yearEntries.length} ${yearEntries.length == 1 ? 'reflection' : 'reflections'}. '
        'Your most active month was ${_monthNames[happiestMonthNum]}, and ${_dayNames[activeDayNum]} was your most consistent day for journaling. '
        'Your most frequently logged mood was "$dominantMood".\n\n'
        'This summary was computed statistically from your diary metrics.';

    final entryThemes = <String>[];
    for (final e in yearEntries) {
      if (e.title != null && e.title!.trim().isNotEmpty && !entryThemes.contains(e.title!.trim())) {
        entryThemes.add(e.title!.trim());
      }
    }
    final fallbackThemes = entryThemes.isNotEmpty
        ? entryThemes.take(4).toList()
        : <String>[
            '$totalWords Words Logged',
            '${yearEntries.length} Reflections',
            'Most Active: ${_monthNames[happiestMonthNum]}',
            'Peak Day: ${_dayNames[activeDayNum]}',
          ];

    if (_aiService == null || !_aiService.isConfigured) {
      return DiaryWrappedData(
        year: year,
        totalWords: totalWords,
        totalEntries: yearEntries.length,
        happiestMonth: _monthNames[happiestMonthNum],
        mostActiveDay: _dayNames[activeDayNum],
        dominantMoodName: dominantMood,
        dominantMoodEmoji: matchedMood?.icon ?? '🌟',
        safinaLetter: fallbackLetter,
        topThemes: fallbackThemes,
        isAIGenerated: false,
      );
    }

    try {
      // Sample representative entries across the year
      final sampleEntries = <DiaryEntry>[];
      final step = (yearEntries.length / 15).ceil().clamp(1, 100);
      for (int i = 0; i < yearEntries.length; i += step) {
        sampleEntries.add(yearEntries[i]);
      }

      final entriesSummary = sampleEntries.map((e) {
        final d = '${e.entryDate.year}-${e.entryDate.month.toString().padLeft(2, '0')}-${e.entryDate.day.toString().padLeft(2, '0')}';
        final mood = e.moodId != null ? moodLookup[e.moodId]?.name : 'Unspecified';
        final text = e.plainTextContent.trim();
        final snippet = text.length > 140 ? '${text.substring(0, 140)}...' : text;
        return '• $d [$mood]: $snippet';
      }).join('\n');

      final prompt = '''
Year: $year
Total Words Written: $totalWords
Total Entries: ${yearEntries.length}
Most Active Month: ${_monthNames[happiestMonthNum]}
Dominant Mood: $dominantMood

Representative Journal Entries Sample from $year:
$entriesSummary

You are Safina, authoring the official "Diary Wrapped" for this year.
Write a deeply moving, beautifully written year-end letter celebrating the writer's authentic experiences, triumphs, vulnerabilities, and emotional growth. Mention specific thoughts and themes from their writing.
Also identify 4-5 genuine psychological/thematic pillars that defined their writing this year.

Output strict JSON:
{
  "safinaLetter": "3-4 heartfelt, literary paragraphs addressed to the writer reflecting on their year of journaling with deep compassion.",
  "topThemes": [
    "Theme 1 (e.g. Embracing Career Uncertainty)",
    "Theme 2 (e.g. Quiet Solitude & Recovery)",
    "Theme 3",
    "Theme 4"
  ]
}
''';

      final jsonResult = await _aiService.generateJSON(AIJsonRequest(
        prompt: prompt,
        task: AITask.summarization,
        systemPrompt: '''
You are Safina, the poetic and devoted diary companion in Dear Diary.
Craft a personal, moving year-in-review that honors the author's real words.
Never output placeholders or generic templates.
Output ONLY strict JSON.
''',
        temperature: 0.7,
      ));

      final aiLetter = jsonResult['safinaLetter'] as String?;
      final rawThemes = jsonResult['topThemes'] as List<dynamic>?;
      final parsedThemes = rawThemes?.map((t) => t.toString()).toList();

      return DiaryWrappedData(
        year: year,
        totalWords: totalWords,
        totalEntries: yearEntries.length,
        happiestMonth: _monthNames[happiestMonthNum],
        mostActiveDay: _dayNames[activeDayNum],
        dominantMoodName: dominantMood,
        dominantMoodEmoji: matchedMood?.icon ?? '🌟',
        safinaLetter: OutputCleaner.clean(aiLetter ?? fallbackLetter),
        topThemes: (parsedThemes != null && parsedThemes.isNotEmpty) ? parsedThemes : fallbackThemes,
        isAIGenerated: true,
      );
    } catch (_) {
      return DiaryWrappedData(
        year: year,
        totalWords: totalWords,
        totalEntries: yearEntries.length,
        happiestMonth: _monthNames[happiestMonthNum],
        mostActiveDay: _dayNames[activeDayNum],
        dominantMoodName: dominantMood,
        dominantMoodEmoji: matchedMood?.icon ?? '🌟',
        safinaLetter: fallbackLetter,
        topThemes: fallbackThemes,
        isAIGenerated: false,
      );
    }
  }
}
