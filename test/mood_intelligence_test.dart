import 'package:dear_diary/domain/entities/diary_entry.dart';
import 'package:dear_diary/domain/entities/mood.dart';
import 'package:dear_diary/domain/entities/streak_and_score.dart';
import 'package:dear_diary/domain/services/life_score_calculator.dart';
import 'package:dear_diary/domain/services/mood_intelligence_calculator.dart';
import 'package:dear_diary/domain/services/streak_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('MoodIntelligenceCalculator', () {
    test('computes correct valence for moods', () {
      const happy = Mood(id: '1', userId: 'u', name: 'Happy', icon: '😊');
      const sad = Mood(id: '2', userId: 'u', name: 'Sad', icon: '😔');
      const calm = Mood(id: '3', userId: 'u', name: 'Peaceful', icon: '🌱');

      expect(MoodIntelligenceCalculator.getValence(happy), greaterThan(0.5));
      expect(MoodIntelligenceCalculator.getValence(sad), lessThan(-0.5));
      expect(MoodIntelligenceCalculator.getValence(calm), greaterThan(0.5));
    });

    test('generates expected count of heatmap days', () {
      final now = DateTime(2026, 9, 24);
      final days = MoodIntelligenceCalculator.generateHeatmapDays(
        entries: [],
        moodLookup: {},
        endDate: now,
        daysCount: 35,
      );

      expect(days.length, 35);
      expect(days.first.hasEntries, isFalse);
    });
  });

  group('StreakCalculator', () {
    test('calculates consecutive streak correctly', () {
      final now = DateTime(2026, 9, 24);
      final entries = [
        DiaryEntry(
          id: '1',
          userId: 'u',
          entryDate: DateTime(2026, 9, 24),
          createdAt: DateTime(2026, 9, 24),
          updatedAt: DateTime(2026, 9, 24),
        ),
        DiaryEntry(
          id: '2',
          userId: 'u',
          entryDate: DateTime(2026, 9, 23),
          createdAt: DateTime(2026, 9, 23),
          updatedAt: DateTime(2026, 9, 23),
        ),
        DiaryEntry(
          id: '3',
          userId: 'u',
          entryDate: DateTime(2026, 9, 22),
          createdAt: DateTime(2026, 9, 22),
          updatedAt: DateTime(2026, 9, 22),
        ),
      ];

      final status = StreakCalculator.calculateStreak(
        entries: entries,
        now: now,
      );

      expect(status.currentStreak, 3);
      expect(status.completedToday, isTrue);
      expect(status.tier, StreakTier.spark);
    });
  });

  group('LifeScoreCalculator', () {
    test('computes within 0 to 100 range', () {
      final breakdown = LifeScoreCalculator.calculate(
        entries: [],
        activeTasks: [],
        completions: [],
        reflections: [],
        moodLookup: {},
        now: DateTime(2026, 9, 24),
      );

      expect(breakdown.totalScore, greaterThanOrEqualTo(0));
      expect(breakdown.totalScore, lessThanOrEqualTo(100));
      expect(breakdown.statusLabel, isNotEmpty);
    });
  });
}
