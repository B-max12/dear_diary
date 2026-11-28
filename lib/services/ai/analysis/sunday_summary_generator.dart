import 'package:flutter/foundation.dart';

import '../../../domain/entities/diary_entry.dart';
import '../../../domain/entities/mood.dart';
import '../core/ai_service.dart';
import '../core/ai_types.dart';

class SundaySummaryReport {
  const SundaySummaryReport({
    required this.headline,
    required this.periodLabel,
    required this.editorialOverview,
    required this.emotionalArc,
    required this.weeklyMilestones,
    required this.recurringThemes,
    required this.quoteOfTheWeek,
    required this.gratitudeHighlights,
    required this.totalEntriesWritten,
    required this.totalWordsWritten,
    this.isAIGenerated = false,
  });

  final String headline;
  final String periodLabel;
  final String editorialOverview;
  final String emotionalArc;
  final List<String> weeklyMilestones;
  final List<String> recurringThemes;
  final String quoteOfTheWeek;
  final List<String> gratitudeHighlights;
  final int totalEntriesWritten;
  final int totalWordsWritten;
  final bool isAIGenerated;

  Map<String, dynamic> toJson() => {
        'headline': headline,
        'periodLabel': periodLabel,
        'editorialOverview': editorialOverview,
        'emotionalArc': emotionalArc,
        'weeklyMilestones': weeklyMilestones,
        'recurringThemes': recurringThemes,
        'quoteOfTheWeek': quoteOfTheWeek,
        'gratitudeHighlights': gratitudeHighlights,
        'totalEntriesWritten': totalEntriesWritten,
        'totalWordsWritten': totalWordsWritten,
        'isAIGenerated': isAIGenerated,
      };

  factory SundaySummaryReport.fromJson(Map<String, dynamic> json) =>
      SundaySummaryReport(
        headline: json['headline'] as String? ?? 'The Weekly Digest',
        periodLabel: json['periodLabel'] as String? ?? 'Past 7 Days',
        editorialOverview: json['editorialOverview'] as String? ?? '',
        emotionalArc: json['emotionalArc'] as String? ?? '',
        weeklyMilestones: (json['weeklyMilestones'] as List<dynamic>?)
                ?.map((e) => e.toString())
                .toList() ??
            [],
        recurringThemes: (json['recurringThemes'] as List<dynamic>?)
                ?.map((e) => e.toString())
                .toList() ??
            [],
        quoteOfTheWeek: json['quoteOfTheWeek'] as String? ?? '',
        gratitudeHighlights: (json['gratitudeHighlights'] as List<dynamic>?)
                ?.map((e) => e.toString())
                .toList() ??
            [],
        totalEntriesWritten: json['totalEntriesWritten'] as int? ?? 0,
        totalWordsWritten: json['totalWordsWritten'] as int? ?? 0,
        isAIGenerated: json['isAIGenerated'] as bool? ?? false,
      );
}

class SundaySummaryGenerator {
  const SundaySummaryGenerator(this._aiService);

  final AIService? _aiService;

  Future<SundaySummaryReport> generateReport({
    required List<DiaryEntry> weekEntries,
    Map<String, Mood> moodLookup = const {},
  }) async {
    final now = DateTime.now();
    final sevenDaysAgo = now.subtract(const Duration(days: 7));
    final entries = weekEntries.where((e) {
      if (e.deletedAt != null) return false;
      return e.entryDate.isAfter(sevenDaysAgo) ||
          (e.entryDate.year == sevenDaysAgo.year &&
              e.entryDate.month == sevenDaysAgo.month &&
              e.entryDate.day == sevenDaysAgo.day);
    }).toList();

    final totalWords = entries.fold<int>(0, (sum, e) => sum + e.wordCount);
    final fallback = _generateHeuristicFallback(entries, totalWords);

    if (_aiService == null || !_aiService.isConfigured || entries.isEmpty) {
      return fallback;
    }

    try {
      final entriesText = entries.map((e) {
        final moodName =
            e.moodId != null ? moodLookup[e.moodId]?.name ?? 'Unknown' : 'Unspecified';
        return 'Date: ${e.entryDate.toString().split(' ').first} | Mood: $moodName\nTitle: ${e.title ?? 'Untitled'}\nContent: ${e.content}\n';
      }).join('\n---\n');

      final prompt = '''
Entries from the past 7 days:
$entriesText

Please craft "The Sunday Summary", a weekly editorial magazine digest for this user's personal journal.
Output strict JSON with this format:
{
  "headline": "A poetic, literary broadsheet headline summarizing this week's chapter",
  "editorialOverview": "2-3 elegant paragraphs synthesizing the emotional undercurrents, struggles, victories, and growth experienced this week.",
  "emotionalArc": "A vivid description of how their feelings evolved from Monday to the weekend.",
  "weeklyMilestones": ["Key milestone or accomplishment 1", "Milestone 2"],
  "recurringThemes": ["Theme 1", "Theme 2", "Theme 3"],
  "quoteOfTheWeek": "The most striking, vulnerable, or beautiful sentence from the entries above.",
  "gratitudeHighlights": ["Blessing 1", "Blessing 2"]
}
''';

      final jsonResult = await _aiService.generateJSON(AIJsonRequest(
        prompt: prompt,
        task: AITask.summarization,
        systemPrompt: '''
You are Safina, an insightful editorial archivist and empathetic biographer in Dear Diary.
You craft "The Sunday Summary" — a warm, beautifully written Sunday newspaper / literary magazine review of the author's week.
Write with dignity, compassion, literary prose, and genuine psychological insight.
Output ONLY strict JSON.
''',
        temperature: 0.4,
      ));

      return SundaySummaryReport(
        headline: jsonResult['headline'] as String? ?? fallback.headline,
        periodLabel: 'Past 7 Days',
        editorialOverview: jsonResult['editorialOverview'] as String? ??
            fallback.editorialOverview,
        emotionalArc:
            jsonResult['emotionalArc'] as String? ?? fallback.emotionalArc,
        weeklyMilestones: (jsonResult['weeklyMilestones'] as List<dynamic>?)
                ?.map((e) => e.toString())
                .toList() ??
            fallback.weeklyMilestones,
        recurringThemes: (jsonResult['recurringThemes'] as List<dynamic>?)
                ?.map((e) => e.toString())
                .toList() ??
            fallback.recurringThemes,
        quoteOfTheWeek:
            jsonResult['quoteOfTheWeek'] as String? ?? fallback.quoteOfTheWeek,
        gratitudeHighlights:
            (jsonResult['gratitudeHighlights'] as List<dynamic>?)
                    ?.map((e) => e.toString())
                    .toList() ??
                fallback.gratitudeHighlights,
        totalEntriesWritten: entries.length,
        totalWordsWritten: totalWords,
        isAIGenerated: true,
      );
    } catch (e) {
      debugPrint('AI Sunday Summary failed, using heuristic: $e');
      return fallback;
    }
  }

  SundaySummaryReport _generateHeuristicFallback(
      List<DiaryEntry> entries, int totalWords) {
    if (entries.isEmpty) {
      return const SundaySummaryReport(
        headline: 'A Quiet Page: No Entries Recorded This Week',
        periodLabel: 'Past 7 Days',
        editorialOverview:
            'No diary entries were logged over the past seven days. When you begin recording your thoughts and daily reflections, a full weekly statistical summary will be generated here.',
        emotionalArc: 'No mood entries recorded for this period.',
        weeklyMilestones: ['Start writing entries to track your weekly milestones.'],
        recurringThemes: ['Journaling'],
        quoteOfTheWeek: 'Your diary is ready whenever you want to begin.',
        gratitudeHighlights: ['Add reflections with gratitude to highlight them here.'],
        totalEntriesWritten: 0,
        totalWordsWritten: 0,
        isAIGenerated: false,
      );
    }

    // Identify longest entry
    DiaryEntry longestEntry = entries.first;
    for (final e in entries) {
      if (e.wordCount > longestEntry.wordCount) {
        longestEntry = e;
      }
    }

    // Extract real quote from user's actual entries
    String quote = '';
    for (final e in entries) {
      final sentences = e.plainTextContent
          .split(RegExp(r'[.!?\n]'))
          .map((s) => s.trim())
          .where((s) => s.length > 20 && s.length < 140)
          .toList();
      if (sentences.isNotEmpty) {
        quote = '"${sentences.first}."';
        break;
      }
    }
    if (quote.isEmpty) {
      final text = entries.first.plainTextContent.trim();
      quote = text.isNotEmpty
          ? '"${text.length > 100 ? '${text.substring(0, 100)}...' : text}"'
          : '"Reflections captured during the week."';
    }

    // Extract actual themes from entry titles
    final themes = <String>[];
    for (final e in entries) {
      if (e.title != null && e.title!.trim().isNotEmpty && !themes.contains(e.title!.trim())) {
        themes.add(e.title!.trim());
      }
    }
    if (themes.isEmpty) {
      themes.addAll(['Daily Reflections', 'Personal Notes']);
    }

    // Milestones grounded in actual counts
    final avgWords = (totalWords / entries.length).round();
    final milestones = <String>[
      'Recorded $totalWords words across ${entries.length} reflections.',
      if (longestEntry.title != null && longestEntry.title!.trim().isNotEmpty)
        'Most detailed reflection: "${longestEntry.title}" (${longestEntry.wordCount} words).'
      else
        'Average entry length: $avgWords words per reflection.',
    ];

    // Gratitude extraction from actual text
    final gratitudes = <String>[];
    for (final e in entries) {
      final lower = e.plainTextContent.toLowerCase();
      if (lower.contains('grateful') || lower.contains('gratitude') || lower.contains('thank') || lower.contains('bless')) {
        final sentences = e.plainTextContent
            .split(RegExp(r'[.!?\n]'))
            .where((s) => s.toLowerCase().contains('thank') || s.toLowerCase().contains('grate') || s.toLowerCase().contains('bless'))
            .map((s) => s.trim())
            .where((s) => s.length > 10 && s.length < 150)
            .toList();
        if (sentences.isNotEmpty && !gratitudes.contains(sentences.first)) {
          gratitudes.add(sentences.first);
        }
      }
    }
    if (gratitudes.isEmpty) {
      gratitudes.add('Maintained continuous personal journaling across ${entries.length} ${entries.length == 1 ? 'day' : 'days'}.');
    }

    return SundaySummaryReport(
      headline: 'Weekly Chronicle: ${entries.length} ${entries.length == 1 ? 'Entry' : 'Entries'} • $totalWords Words',
      periodLabel: 'Past 7 Days',
      editorialOverview:
          'Over the past week, you recorded ${entries.length} ${entries.length == 1 ? 'reflection' : 'reflections'} totaling $totalWords words, '
          'with an average length of $avgWords words per entry. Your journaling touched on themes including ${themes.take(2).join(' and ')}.',
      emotionalArc:
          'Logged journal entries across the week with an average pace of $avgWords words per session.',
      weeklyMilestones: milestones,
      recurringThemes: themes.take(4).toList(),
      quoteOfTheWeek: quote,
      gratitudeHighlights: gratitudes.take(3).toList(),
      totalEntriesWritten: entries.length,
      totalWordsWritten: totalWords,
      isAIGenerated: false,
    );
  }
}
