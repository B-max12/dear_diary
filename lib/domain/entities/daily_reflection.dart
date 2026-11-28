/// User daily reflections (philosopher quotes and puzzles — spec §35, §37).
class DailyReflection {
  const DailyReflection({
    required this.id,
    required this.userId,
    required this.date,
    required this.type,
    this.contentId,
    this.response,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final String userId;

  /// Reflection date.
  final DateTime date;

  /// 'philosopher' | 'puzzle'
  final String type;

  /// References PhilosopherQuotes or DailyPuzzles.
  final String? contentId;

  /// User's response text.
  final String? response;

  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  bool get isDeleted => deletedAt != null;
}

/// User reflection on a Quran verse (spec §38).
class QuranReflection {
  const QuranReflection({
    required this.id,
    required this.userId,
    required this.date,
    this.verseId,
    this.response,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final String userId;

  /// Reflection date.
  final DateTime date;

  /// References QuranVerses.
  final String? verseId;

  /// User's response text.
  final String? response;

  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  bool get isDeleted => deletedAt != null;
}
