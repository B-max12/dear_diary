/// A diary entry — the domain representation.
///
/// Multiple entries per day are allowed (spec §11).
class DiaryEntry {
  const DiaryEntry({
    required this.id,
    required this.userId,
    required this.entryDate,
    required this.createdAt,
    required this.updatedAt,
    this.title,
    this.categoryId,
    this.moodId,
    this.content = '',
    this.wordCount = 0,
    this.deletedAt,
  });

  final String id;
  final String userId;

  /// Calendar day of the entry (date-only, no time component).
  final DateTime entryDate;

  final String? title;
  final String? categoryId;
  final String? moodId;
  final String content;
  final int wordCount;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  /// Plain text helper getter for AI and analysis services.
  String get plainTextContent => content;

  DiaryEntry copyWith({
    String? title,
    String? categoryId,
    String? moodId,
    String? content,
    int? wordCount,
    DateTime? updatedAt,
  }) {
    return DiaryEntry(
      id: id,
      userId: userId,
      entryDate: entryDate,
      title: title ?? this.title,
      categoryId: categoryId ?? this.categoryId,
      moodId: moodId ?? this.moodId,
      content: content ?? this.content,
      wordCount: wordCount ?? this.wordCount,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt,
    );
  }

  @override
  bool operator ==(Object other) => other is DiaryEntry && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'DiaryEntry($id, $entryDate)';
}
