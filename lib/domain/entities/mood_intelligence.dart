import 'package:flutter/material.dart';

import 'mood.dart';

/// Represents a single day in the mood heatmap.
class MoodHeatmapDay {
  const MoodHeatmapDay({
    required this.date,
    required this.entryCount,
    this.primaryMood,
    this.valence = 0.0,
    this.dominantColor = const Color(0xFFD6C7B2), // Default empty/neutral vintage paper
  });

  final DateTime date;
  final int entryCount;
  final Mood? primaryMood;

  /// Valence score from -1.0 (very negative/distressed) to +1.0 (very joyful/peaceful).
  final double valence;

  /// Display color corresponding to the emotional valence.
  final Color dominantColor;

  bool get hasEntries => entryCount > 0;
}

/// Identifies correlations between specific tags, categories, or routines and mood swings.
class MoodTriggerInsight {
  const MoodTriggerInsight({
    required this.label,
    required this.isPositive,
    required this.impactScore,
    required this.occurrenceCount,
    required this.sampleMoodEmoji,
    required this.description,
  });

  final String label;
  final bool isPositive;

  /// Normalized impact percentage (e.g. 0.85 = +85% positive correlation).
  final double impactScore;
  final int occurrenceCount;
  final String sampleMoodEmoji;
  final String description;
}

/// Safina's AI emotional weather report.
class EmotionalWeatherReport {
  const EmotionalWeatherReport({
    required this.weatherCondition,
    required this.icon,
    required this.headline,
    required this.summary,
    required this.encouragement,
    required this.startDate,
    required this.endDate,
    required this.generatedAt,
    this.isAIGenerated = false,
  });

  /// E.g. 'Golden Sunshine', 'Gentle Rain', 'Partly Cloudy with Hope', 'Starlit Calm'.
  final String weatherCondition;
  final String icon;
  final String headline;
  final String summary;
  final String encouragement;
  final DateTime startDate;
  final DateTime endDate;
  final DateTime generatedAt;
  final bool isAIGenerated;
}
