/// A private letter to God (spec §67, §68).
///
/// ISOLATED from diary entries: separate table, never in search,
/// statistics, calendar, or AI context. Content is encrypted at rest.
class PrivateLetter {
  const PrivateLetter({
    required this.id,
    required this.userId,
    required this.date,
    required this.createdAt,
    required this.updatedAt,
    this.title,
    this.content,
    this.deletedAt,
  });

  final String id;
  final String userId;

  /// Date-only (when the letter was written — fixed at creation).
  final DateTime date;

  final String? title;

  /// DECRYPTED content (the domain layer never sees ciphertext).
  final String? content;

  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  bool get isDeleted => deletedAt != null;

  /// Preview for list tiles (first ~80 chars of content, or title).
  String get preview {
    final text = (content ?? '').trim();
    if (text.isEmpty) return '(empty letter)';
    return text.length > 80 ? '${text.substring(0, 80)}…' : text;
  }

  @override
  bool operator ==(Object other) =>
      other is PrivateLetter && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
