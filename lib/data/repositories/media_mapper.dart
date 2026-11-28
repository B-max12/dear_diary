import 'package:drift/drift.dart' show Value;

import '../../core/constants/app_constants.dart';
import '../../domain/entities/diary_media.dart';
import '../local/database/app_database.dart' as local;

/// Drift row ↔ domain entity ↔ cloud JSON for media.
abstract final class MediaMapper {
  static DiaryMedia toDomain(local.MediaItem row) => DiaryMedia(
        id: row.id,
        userId: row.userId,
        entryId: row.entryId,
        type: row.type,
        storagePath: row.storagePath,
        thumbnailPath: row.thumbnailPath,
        mimeType: row.mimeType,
        sizeBytes: row.sizeBytes,
        durationSeconds: row.durationSeconds,
        caption: row.caption,
        createdAt: row.createdAt,
        updatedAt: row.updatedAt,
        deletedAt: row.deletedAt,
      );

  static Map<String, dynamic> toCloudJson(local.MediaItem row) =>
      <String, dynamic>{
        'id': row.id,
        'user_id': row.userId,
        'entry_id': row.entryId,
        'type': row.type,
        'storage_path': row.storagePath,
        'thumbnail_path': row.thumbnailPath,
        'mime_type': row.mimeType,
        'size_bytes': row.sizeBytes,
        'duration_seconds': row.durationSeconds,
        'caption': row.caption,
        'created_at': row.createdAt.toUtc().toIso8601String(),
        'updated_at': row.updatedAt.toUtc().toIso8601String(),
        'deleted_at': row.deletedAt?.toUtc().toIso8601String(),
      };

  static local.MediaCompanion fromCloudJson(Map<String, dynamic> json) =>
      local.MediaCompanion(
        id: Value(json['id'] as String),
        userId: Value(json['user_id'] as String),
        entryId: Value(json['entry_id'] as String?),
        type: Value(json['type'] as String),
        storagePath: Value(json['storage_path'] as String),
        thumbnailPath: Value(json['thumbnail_path'] as String?),
        mimeType: Value(json['mime_type'] as String?),
        sizeBytes: Value((json['size_bytes'] as num?)?.toInt() ?? 0),
        durationSeconds: Value((json['duration_seconds'] as num?)?.toInt()),
        caption: Value(json['caption'] as String?),
        createdAt: Value(DateTime.parse(json['created_at'] as String)),
        updatedAt: Value(DateTime.parse(json['updated_at'] as String)),
        deletedAt: Value(json['deleted_at'] == null
            ? null
            : DateTime.parse(json['deleted_at'] as String)),
        syncStatus: const Value(AppConstants.syncStatusSynced),
      );
}
