import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/streak_and_score.dart';

class HomeWidgetData {
  const HomeWidgetData({
    required this.streakDays,
    required this.flameTier,
    required this.lifeScore,
    required this.dailyPrompt,
    required this.lastEntryTitle,
  });

  final int streakDays;
  final String flameTier;
  final int lifeScore;
  final String dailyPrompt;
  final String lastEntryTitle;
}

/// Bridge service syncing real-time diary status, streak flames, and inspiration prompts
/// to Android and iOS home screen widgets.
class HomeWidgetBridge {
  static const String keyStreakCount = 'widget_streak_count';
  static const String keyFlameTier = 'widget_flame_tier';
  static const String keyLifeScore = 'widget_life_score';
  static const String keyDailyPrompt = 'widget_daily_prompt';
  static const String keyLastEntryTitle = 'widget_last_entry_title';
  static const String keyLastUpdated = 'widget_last_updated';

  /// Updates all home screen widget state snapshot values.
  static Future<void> updateWidgetData({
    required int streakDays,
    required StreakTier flameTier,
    required int lifeScore,
    required String dailyPrompt,
    String? lastEntryTitle,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();

      await prefs.setInt(keyStreakCount, streakDays);
      await prefs.setString(keyFlameTier, flameTier.name);
      await prefs.setInt(keyLifeScore, lifeScore);
      await prefs.setString(keyDailyPrompt, dailyPrompt);
      if (lastEntryTitle != null) {
        await prefs.setString(keyLastEntryTitle, lastEntryTitle);
      }
      await prefs.setString(keyLastUpdated, DateTime.now().toIso8601String());

      debugPrint('HomeWidgetBridge: synced streak ($streakDays), prompt and score ($lifeScore) to widget storage.');
    } catch (e) {
      debugPrint('HomeWidgetBridge: failed to sync widget data: $e');
    }
  }

  /// Reads current widget snapshot data.
  static Future<HomeWidgetData> getWidgetData() async {
    final prefs = await SharedPreferences.getInstance();
    return HomeWidgetData(
      streakDays: prefs.getInt(keyStreakCount) ?? 0,
      flameTier: prefs.getString(keyFlameTier) ?? 'spark',
      lifeScore: prefs.getInt(keyLifeScore) ?? 0,
      dailyPrompt: prefs.getString(keyDailyPrompt) ?? 'What are you grateful for today?',
      lastEntryTitle: prefs.getString(keyLastEntryTitle) ?? 'Dear Diary',
    );
  }
}
