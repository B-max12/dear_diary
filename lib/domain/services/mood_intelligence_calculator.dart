import 'package:flutter/material.dart';

import '../../core/utils/date_iso.dart';
import '../entities/category.dart';
import '../entities/diary_entry.dart';
import '../entities/mood.dart';
import '../entities/mood_intelligence.dart';

/// Pure computation engine for mood intelligence, heatmap derivation,
/// and emotional trigger analysis.
abstract final class MoodIntelligenceCalculator {
  /// Color palette for mood heatmap cells.
  static const Color emptyCellColor = Color(0xFFE7DEC8); // Vintage paper tint
  static const Color emptyCellDark = Color(0xFF332B25);

  /// Computes valence between -1.0 and +1.0 for a given mood.
  static double getValence(Mood mood) {
    final lowerName = mood.name.toLowerCase();
    final emoji = mood.icon;

    if (lowerName.contains('happy') ||
        lowerName.contains('joy') ||
        emoji == '😊' ||
        emoji == '😄' ||
        emoji == '🥳') {
      return 0.8;
    }
    if (lowerName.contains('excited') || emoji == '🔥' || emoji == '✨') {
      return 0.9;
    }
    if (lowerName.contains('grateful') ||
        lowerName.contains('love') ||
        emoji == '❤️' ||
        emoji == '🙏') {
      return 0.85;
    }
    if (lowerName.contains('peaceful') ||
        lowerName.contains('calm') ||
        emoji == '🌱' ||
        emoji == '🌙' ||
        emoji == '☀️') {
      return 0.75;
    }
    if (lowerName.contains('normal') ||
        lowerName.contains('neutral') ||
        emoji == '😐' ||
        emoji == '🤔') {
      return 0.0;
    }
    if (lowerName.contains('numb') ||
        lowerName.contains('nothing') ||
        emoji == '😶') {
      return -0.2;
    }
    if (lowerName.contains('anxious') ||
        lowerName.contains('nervous') ||
        emoji == '😰' ||
        emoji == '😱' ||
        emoji == '🥺') {
      return -0.6;
    }
    if (lowerName.contains('sad') || emoji == '😔' || emoji == '😭') {
      return -0.7;
    }
    if (lowerName.contains('very sad') || emoji == '😞') {
      return -0.85;
    }
    if (lowerName.contains('angry') || emoji == '😡' || emoji == '😤') {
      return -0.8;
    }

    // Default neutral
    return 0.0;
  }

  /// Maps valence score to a rich vintage aesthetic color.
  static Color getColorForValence(double valence) {
    if (valence >= 0.7) {
      return const Color(0xFFE5A93C); // Warm amber gold
    } else if (valence >= 0.4) {
      return const Color(0xFF6A8E7F); // Sage eucalyptus green
    } else if (valence >= -0.1) {
      return const Color(0xFFBFB096); // Antique parchment sand
    } else if (valence >= -0.5) {
      return const Color(0xFF5B708A); // Slate twilight blue
    } else {
      return const Color(0xFFA44A3F); // Muted vintage terracotta crimson
    }
  }

  /// Builds a continuous heatmap dataset covering [daysCount] up to [endDate].
  static List<MoodHeatmapDay> generateHeatmapDays({
    required List<DiaryEntry> entries,
    required Map<String, Mood> moodLookup,
    required DateTime endDate,
    int daysCount = 35, // 5 full weeks by default
  }) {
    // Group active entries by ISO date
    final entriesByDate = <String, List<DiaryEntry>>{};
    for (final entry in entries) {
      if (entry.deletedAt != null) continue;
      final key = DateIso.format(entry.entryDate);
      entriesByDate.putIfAbsent(key, () => []).add(entry);
    }

    final result = <MoodHeatmapDay>[];
    final start = DateTime(endDate.year, endDate.month, endDate.day)
        .subtract(Duration(days: daysCount - 1));

    for (var i = 0; i < daysCount; i++) {
      final currentDay = start.add(Duration(days: i));
      final dateKey = DateIso.format(currentDay);
      final dayEntries = entriesByDate[dateKey] ?? [];

      if (dayEntries.isEmpty) {
        result.add(MoodHeatmapDay(
          date: currentDay,
          entryCount: 0,
          valence: 0.0,
          dominantColor: emptyCellColor,
        ));
      } else {
        // Collect moods for this day
        final dayMoods = dayEntries
            .map((e) => e.moodId != null ? moodLookup[e.moodId] : null)
            .whereType<Mood>()
            .toList();

        if (dayMoods.isEmpty) {
          result.add(MoodHeatmapDay(
            date: currentDay,
            entryCount: dayEntries.length,
            valence: 0.2,
            dominantColor: const Color(0xFFC7BDA7),
          ));
        } else {
          // Average valence
          final avgValence = dayMoods.map(getValence).reduce((a, b) => a + b) /
              dayMoods.length;
          final primaryMood = dayMoods.first;

          result.add(MoodHeatmapDay(
            date: currentDay,
            entryCount: dayEntries.length,
            primaryMood: primaryMood,
            valence: avgValence,
            dominantColor: getColorForValence(avgValence),
          ));
        }
      }
    }

    return result;
  }

  /// Calculates statistical correlation between categories/tags and mood valence.
  static List<MoodTriggerInsight> analyzeTriggers({
    required List<DiaryEntry> entries,
    required Map<String, Category> categoryLookup,
    required Map<String, Mood> moodLookup,
  }) {
    if (entries.isEmpty) return [];

    final categoryValences = <String, List<double>>{};
    final categoryMoodCounts = <String, Map<String, int>>{};

    for (final entry in entries) {
      if (entry.deletedAt != null) continue;
      final catId = entry.categoryId;
      final moodId = entry.moodId;
      if (catId == null || moodId == null) continue;

      final mood = moodLookup[moodId];
      if (mood == null) continue;

      final valence = getValence(mood);
      categoryValences.putIfAbsent(catId, () => []).add(valence);

      final moodMap = categoryMoodCounts.putIfAbsent(catId, () => {});
      moodMap[mood.icon] = (moodMap[mood.icon] ?? 0) + 1;
    }

    final insights = <MoodTriggerInsight>[];

    categoryValences.forEach((catId, valences) {
      if (valences.length < 2) return; // Need at least 2 entries for pattern
      final avg = valences.reduce((a, b) => a + b) / valences.length;
      final catName = categoryLookup[catId]?.name ?? 'Category';

      final topEmoji = categoryMoodCounts[catId]?.entries.toList()
        ?..sort((a, b) => b.value.compareTo(a.value));
      final emoji = topEmoji?.isNotEmpty == true ? topEmoji!.first.key : '✨';

      if (avg >= 0.4) {
        insights.add(MoodTriggerInsight(
          label: catName,
          isPositive: true,
          impactScore: (avg * 100).clamp(10, 100),
          occurrenceCount: valences.length,
          sampleMoodEmoji: emoji,
          description:
              'Writing in "$catName" frequently elevates your sense of peace and joy.',
        ));
      } else if (avg <= -0.2) {
        insights.add(MoodTriggerInsight(
          label: catName,
          isPositive: false,
          impactScore: (avg.abs() * 100).clamp(10, 100),
          occurrenceCount: valences.length,
          sampleMoodEmoji: emoji,
          description:
              'Entries in "$catName" correlate with elevated stress or sadness.',
        ));
      }
    });

    // Sort: most impactful positive first, then most impactful dips
    insights.sort((a, b) => b.impactScore.compareTo(a.impactScore));
    return insights;
  }
}
