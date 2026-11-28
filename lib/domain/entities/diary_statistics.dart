import 'diary_entry.dart';

/// Computed diary analytics for one date range (spec §26, §29).
/// All values derive from LOCAL data only.
class DiaryStatistics {
  const DiaryStatistics({
    required this.totalEntries,
    required this.totalWords,
    required this.averageWords,
    this.longestEntry,
    this.shortestEntry,
    required this.currentStreak,
    required this.longestStreak,
    required this.totalPhotos,
    required this.totalAudios,
    this.dailyCounts = const {},
    this.monthlyCounts = const {},
    this.entriesByHour = const {},
    this.moodCounts = const {},
    this.categoryCounts = const {},
  });

  final int totalEntries;
  final int totalWords;

  /// totalWords / totalEntries (0 when empty).
  final double averageWords;

  /// By word count (ties → earliest occurrence). Null when no entries.
  final DiaryEntry? longestEntry;
  final DiaryEntry? shortestEntry;

  /// Consecutive writing days ending today OR yesterday (assumption 2).
  final int currentStreak;

  /// Best consecutive-day run in the dataset.
  final int longestStreak;

  final int totalPhotos;
  final int totalAudios;

  /// ISO 'yyyy-MM-dd' → entry count (entries over time, daily).
  final Map<String, int> dailyCounts;

  /// 'yyyy-MM' → entry count (monthly activity).
  final Map<String, int> monthlyCounts;

  /// Hour 0–23 → entry count (writing time of day). All 24 keys present.
  final Map<int, int> entriesByHour;

  /// moodId → count (entries without a mood are excluded).
  final Map<String, int> moodCounts;

  /// categoryId → count (entries without a category are excluded).
  final Map<String, int> categoryCounts;

  /// Entries with no mood recorded.
  int get entriesWithoutMood =>
      totalEntries - moodCounts.values.fold(0, (a, b) => a + b);

  /// Entries with no category.
  int get entriesWithoutCategory =>
      totalEntries - categoryCounts.values.fold(0, (a, b) => a + b);
}
