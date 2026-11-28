/// Represents a journal entry recorded in Dream Journal Mode.
class DreamEntry {
  const DreamEntry({
    required this.id,
    required this.userId,
    required this.date,
    required this.title,
    required this.content,
    this.isLucid = false,
    this.sleepQuality = 3, // 1 to 5
    this.clarityRating = 3, // 1 to 5
    this.symbols = const [],
    this.aiInterpretation,
    required this.createdAt,
  });

  final String id;
  final String userId;
  final DateTime date;
  final String title;
  final String content;
  final bool isLucid;
  final int sleepQuality;
  final int clarityRating;
  final List<String> symbols;
  final String? aiInterpretation;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'userId': userId,
        'date': date.toIso8601String(),
        'title': title,
        'content': content,
        'isLucid': isLucid,
        'sleepQuality': sleepQuality,
        'clarityRating': clarityRating,
        'symbols': symbols,
        'aiInterpretation': aiInterpretation,
        'createdAt': createdAt.toIso8601String(),
      };

  factory DreamEntry.fromJson(Map<String, dynamic> json) {
    return DreamEntry(
      id: json['id'] as String,
      userId: json['userId'] as String? ?? '',
      date: DateTime.parse(json['date'] as String),
      title: json['title'] as String,
      content: json['content'] as String,
      isLucid: json['isLucid'] as bool? ?? false,
      sleepQuality: json['sleepQuality'] as int? ?? 3,
      clarityRating: json['clarityRating'] as int? ?? 3,
      symbols: (json['symbols'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      aiInterpretation: json['aiInterpretation'] as String?,
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }

  DreamEntry copyWith({
    String? title,
    String? content,
    bool? isLucid,
    int? sleepQuality,
    int? clarityRating,
    List<String>? symbols,
    String? aiInterpretation,
  }) {
    return DreamEntry(
      id: id,
      userId: userId,
      date: date,
      title: title ?? this.title,
      content: content ?? this.content,
      isLucid: isLucid ?? this.isLucid,
      sleepQuality: sleepQuality ?? this.sleepQuality,
      clarityRating: clarityRating ?? this.clarityRating,
      symbols: symbols ?? this.symbols,
      aiInterpretation: aiInterpretation ?? this.aiInterpretation,
      createdAt: createdAt,
    );
  }
}
