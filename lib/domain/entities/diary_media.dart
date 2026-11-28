/// A media reference attached to diary entries (spec §22).
///
/// Actual files live in local storage (display) and the private
/// Supabase "media" bucket (backup) — never inside the document.
class DiaryMedia {
  const DiaryMedia({
    required this.id,
    required this.userId,
    required this.type,
    required this.storagePath,
    required this.createdAt,
    required this.updatedAt,
    this.entryId,
    this.thumbnailPath,
    this.mimeType,
    this.sizeBytes,
    this.durationSeconds,
    this.caption,
    this.deletedAt,
  });

  final String id;
  final String userId;
  final String? entryId;

  /// 'photo' | 'audio'
  final String type;

  /// Cloud path: `{userId}/{mediaId}.jpg` or `{userId}/{mediaId}.m4a`.
  final String storagePath;
  final String? thumbnailPath;
  final String? mimeType;
  final int? sizeBytes;
  final int? durationSeconds;
  final String? caption;

  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  bool get isPhoto => type == 'photo';
  bool get isAudio => type == 'audio';
  bool get isVideo => type == 'video';
  bool get isDocument => type == 'document';

  @override
  bool operator ==(Object other) => other is DiaryMedia && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'DiaryMedia($type, $id)';
}
