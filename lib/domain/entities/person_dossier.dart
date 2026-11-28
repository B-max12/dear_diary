/// A relationship dossier mapping an individual mentioned (@Name) across diary entries.
class PersonDossier {
  const PersonDossier({
    required this.name,
    required this.mentionCount,
    required this.firstSeen,
    required this.lastSeen,
    required this.entryIds,
    this.sentimentScore = 0.75, // 0.0 (challenging) to 1.0 (uplifting)
    this.category = 'Inner Circle',
    this.notes = '',
    this.keyQuotes = const [],
  });

  final String name;
  final int mentionCount;
  final DateTime firstSeen;
  final DateTime lastSeen;
  final List<String> entryIds;
  final double sentimentScore;
  final String category;
  final String notes;
  final List<String> keyQuotes;

  String get sentimentLabel {
    if (sentimentScore >= 0.75) return 'Deeply Uplifting';
    if (sentimentScore >= 0.55) return 'Warm & Supportive';
    if (sentimentScore >= 0.40) return 'Steady & Neutral';
    return 'Complex / Intense';
  }

  String get sentimentEmoji {
    if (sentimentScore >= 0.75) return '✨';
    if (sentimentScore >= 0.55) return '💛';
    if (sentimentScore >= 0.40) return '🌱';
    return '🌧️';
  }

  PersonDossier copyWith({
    String? category,
    String? notes,
    List<String>? keyQuotes,
    double? sentimentScore,
    int? mentionCount,
    DateTime? firstSeen,
    DateTime? lastSeen,
    List<String>? entryIds,
  }) {
    return PersonDossier(
      name: name,
      mentionCount: mentionCount ?? this.mentionCount,
      firstSeen: firstSeen ?? this.firstSeen,
      lastSeen: lastSeen ?? this.lastSeen,
      entryIds: entryIds ?? this.entryIds,
      sentimentScore: sentimentScore ?? this.sentimentScore,
      category: category ?? this.category,
      notes: notes ?? this.notes,
      keyQuotes: keyQuotes ?? this.keyQuotes,
    );
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'mentionCount': mentionCount,
        'firstSeen': firstSeen.toIso8601String(),
        'lastSeen': lastSeen.toIso8601String(),
        'entryIds': entryIds,
        'sentimentScore': sentimentScore,
        'category': category,
        'notes': notes,
        'keyQuotes': keyQuotes,
      };

  factory PersonDossier.fromJson(Map<String, dynamic> json) => PersonDossier(
        name: json['name'] as String,
        mentionCount: json['mentionCount'] as int? ?? 1,
        firstSeen: DateTime.tryParse(json['firstSeen'] as String? ?? '') ?? DateTime.now(),
        lastSeen: DateTime.tryParse(json['lastSeen'] as String? ?? '') ?? DateTime.now(),
        entryIds: (json['entryIds'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [],
        sentimentScore: (json['sentimentScore'] as num?)?.toDouble() ?? 0.75,
        category: json['category'] as String? ?? 'Inner Circle',
        notes: json['notes'] as String? ?? '',
        keyQuotes: (json['keyQuotes'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [],
      );
}
