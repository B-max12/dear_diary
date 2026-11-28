/// A structured document block — the source of truth for rich formatting
/// (spec §59).
///
/// Block types: text | heading | quote | divider (+ image | audio in
/// Tasks 10/11).
class EntryBlock {
  const EntryBlock({
    required this.id,
    required this.userId,
    required this.entryId,
    required this.blockType,
    required this.position,
    this.content,
    this.metadata = const <String, dynamic>{},
  });

  final String id;
  final String userId;
  final String entryId;

  /// 'text' | 'heading' | 'quote' | 'divider' (+ 'image' | 'audio' later).
  final String blockType;

  /// Zero-based ordering within the parent entry.
  final int position;

  /// The text / Delta-ops JSON for this block.  Null for dividers.
  final String? content;

  /// Derived metadata: heading level, list type, alignment, colours, etc.
  final Map<String, dynamic> metadata;

  @override
  bool operator ==(Object other) => other is EntryBlock && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'EntryBlock($id, $blockType, pos=$position)';
}
