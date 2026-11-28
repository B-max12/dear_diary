/// A completed AI analysis of diary entries for one period (spec Task 20).
class DiaryAnalysis {
  const DiaryAnalysis({
    required this.id,
    required this.userId,
    required this.type,
    required this.periodStart,
    required this.periodEnd,
    required this.summary,
    required this.importantMemories,
    required this.recurringTopics,
    required this.goalsMentioned,
    required this.writingPatterns,
    required this.moodObservations,
    required this.highlights,
    required this.unfinishedThoughts,
    required this.questionsToThinkAbout,
    this.provider,
    this.model,
    this.sourceUpdatedAt,
    required this.createdAt,
  });

  final String id;
  final String userId;

  /// 'daily' | 'weekly' | 'monthly'
  final String type;

  final DateTime periodStart;
  final DateTime periodEnd;

  final String summary;
  final List<String> importantMemories;
  final List<String> recurringTopics;
  final List<String> goalsMentioned;
  final String writingPatterns;
  final String moodObservations;
  final List<String> highlights;
  final List<String> unfinishedThoughts;
  final List<String> questionsToThinkAbout;

  final String? provider;
  final String? model;

  /// The latest entry updated_at covered by this analysis (cache key).
  final DateTime? sourceUpdatedAt;

  final DateTime createdAt;

  /// Parses from the validated AI JSON response.
  factory DiaryAnalysis.fromAIJson({
    required String id,
    required String userId,
    required String type,
    required DateTime periodStart,
    required DateTime periodEnd,
    required Map<String, dynamic> json,
    String? provider,
    String? model,
    DateTime? sourceUpdatedAt,
    required DateTime createdAt,
  }) {
    return DiaryAnalysis(
      id: id,
      userId: userId,
      type: type,
      periodStart: periodStart,
      periodEnd: periodEnd,
      summary: _string(json['summary']),
      importantMemories: _stringList(json['importantMemories']),
      recurringTopics: _stringList(json['recurringTopics']),
      goalsMentioned: _stringList(json['goalsMentioned']),
      writingPatterns: _string(json['writingPatterns']),
      moodObservations: _string(json['moodObservations']),
      highlights: _stringList(json['highlights']),
      unfinishedThoughts: _stringList(json['unfinishedThoughts']),
      questionsToThinkAbout: _stringList(json['questionsToThinkAbout']),
      provider: provider,
      model: model,
      sourceUpdatedAt: sourceUpdatedAt,
      createdAt: createdAt,
    );
  }

  /// Metadata JSON stored in DB.
  Map<String, dynamic> toMetadataJson() => <String, dynamic>{
        'importantMemories': importantMemories,
        'recurringTopics': recurringTopics,
        'goalsMentioned': goalsMentioned,
        'writingPatterns': writingPatterns,
        'moodObservations': moodObservations,
        'highlights': highlights,
        'unfinishedThoughts': unfinishedThoughts,
        'questionsToThinkAbout': questionsToThinkAbout,
      };

  @override
  bool operator ==(Object other) =>
      other is DiaryAnalysis && other.id == id;

  @override
  int get hashCode => id.hashCode;

  static String _string(dynamic value) =>
      value is String ? value.trim() : '';

  static List<String> _stringList(dynamic value) {
    if (value is! List) return const [];
    return value
        .whereType<String>()
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
  }
}

/// One long-term insight extracted from an analysis (spec §42, §90).
class DiaryInsight {
  const DiaryInsight({
    required this.id,
    required this.userId,
    required this.topic,
    this.frequency,
    this.period,
    this.confidence,
    required this.createdAt,
  });

  final String id;
  final String userId;
  final String topic;
  final int? frequency;
  final String? period;
  final double? confidence;
  final DateTime createdAt;
}
