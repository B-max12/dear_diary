import 'package:flutter/material.dart';

/// Flame progression tier based on streak length.
enum StreakTier {
  none(0, 'Inactive', '🌱', Color(0xFF9E9E9E)),
  spark(1, 'Spark', '🔥', Color(0xFFF59E0B)),
  flame(4, 'Flame', '⚡', Color(0xFFEA580C)),
  blaze(8, 'Blaze', '🌟', Color(0xFFD97706)),
  eternalTorch(31, 'Eternal Torch', '👑', Color(0xFF7C3AED));

  const StreakTier(this.minDays, this.title, this.icon, this.accentColor);
  final int minDays;
  final String title;
  final String icon;
  final Color accentColor;

  static StreakTier fromDays(int days) {
    if (days >= 31) return StreakTier.eternalTorch;
    if (days >= 8) return StreakTier.blaze;
    if (days >= 4) return StreakTier.flame;
    if (days >= 1) return StreakTier.spark;
    return StreakTier.none;
  }
}

/// Comprehensive streak status for user habits.
class StreakStatus {
  const StreakStatus({
    required this.currentStreak,
    required this.longestStreak,
    required this.tier,
    required this.completedToday,
    required this.isAtRisk,
    required this.streakDates,
  });

  final int currentStreak;
  final int longestStreak;
  final StreakTier tier;
  final bool completedToday;
  final bool isAtRisk;
  final Set<String> streakDates;

  static const empty = StreakStatus(
    currentStreak: 0,
    longestStreak: 0,
    tier: StreakTier.none,
    completedToday: false,
    isAtRisk: false,
    streakDates: {},
  );
}

/// Weekly composite Life Score (0-100) measuring holistically how consistently
/// the user journals, tracks routines, completes reflections, and engages in mindfulness.
class LifeScoreBreakdown {
  const LifeScoreBreakdown({
    required this.totalScore,
    required this.journalingScore, // max 40
    required this.routinesScore, // max 30
    required this.reflectionsScore, // max 20
    required this.mindfulnessScore, // max 10
    required this.statusLabel,
    required this.adviceMessage,
  });

  final int totalScore;
  final int journalingScore;
  final int routinesScore;
  final int reflectionsScore;
  final int mindfulnessScore;
  final String statusLabel;
  final String adviceMessage;

  static const empty = LifeScoreBreakdown(
    totalScore: 0,
    journalingScore: 0,
    routinesScore: 0,
    reflectionsScore: 0,
    mindfulnessScore: 0,
    statusLabel: 'Gentle Beginning',
    adviceMessage: 'Start your journey with a quick entry today.',
  );
}
