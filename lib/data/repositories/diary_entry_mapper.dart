import 'package:drift/drift.dart' show Value;

import '../../core/constants/app_constants.dart';
import '../../core/utils/app_uuid.dart';
import '../../core/utils/date_iso.dart';
import '../../domain/entities/diary_entry.dart';
import '../local/database/app_database.dart' as local;

/// Converts between the three representations of a diary entry:
///   Drift row (local.DiaryEntry) ↔ domain entity (DiaryEntry)
///   ↔ cloud JSON (snake_case, ISO-8601 UTC timestamps).
abstract final class DiaryEntryMapper {
  /// Drift row → domain entity.
  static DiaryEntry toDomain(local.DiaryEntry row) => DiaryEntry(
        id: row.id,
        userId: row.userId,
        entryDate: DateIso.parse(row.entryDate),
        title: row.title,
        categoryId: row.categoryId,
        moodId: row.moodId,
        content: row.content,
        wordCount: row.wordCount,
        createdAt: row.createdAt,
        updatedAt: row.updatedAt,
        deletedAt: row.deletedAt,
      );

  /// Drift row → cloud JSON.
  static Map<String, dynamic> toCloudJson(local.DiaryEntry row) {
    final validCategoryId =
        _isValidForeignKey(row.categoryId) ? row.categoryId : null;
    final validMoodId =
        _isValidForeignKey(row.moodId) ? row.moodId : null;

    return <String, dynamic>{
      'id': row.id,
      'user_id': row.userId,
      'entry_date': row.entryDate,
      'title': row.title,
      'category_id': validCategoryId,
      'mood_id': validMoodId,
      'content': row.content,
      'word_count': row.wordCount,
      'created_at': _iso(row.createdAt),
      'updated_at': _iso(row.updatedAt),
      'deleted_at': row.deletedAt == null ? null : _iso(row.deletedAt!),
    };
  }

  /// Cloud JSON → Drift companion (used by pull sync in Task 25).
  static local.DiaryEntriesCompanion fromCloudJson(
          Map<String, dynamic> json) =>
      local.DiaryEntriesCompanion(
        id: Value(json['id'] as String),
        userId: Value(json['user_id'] as String),
        entryDate: Value(json['entry_date'] as String),
        title: Value(json['title'] as String?),
        categoryId: Value(json['category_id'] as String?),
        moodId: Value(json['mood_id'] as String?),
        content: Value((json['content'] as String?) ?? ''),
        wordCount: Value((json['word_count'] as num?)?.toInt() ?? 0),
        createdAt: Value(DateTime.parse(json['created_at'] as String)),
        updatedAt: Value(DateTime.parse(json['updated_at'] as String)),
        deletedAt: Value(json['deleted_at'] == null
            ? null
            : DateTime.parse(json['deleted_at'] as String)),
        syncStatus: const Value(AppConstants.syncStatusSynced),
      );

  static String _iso(DateTime dt) => dt.toUtc().toIso8601String();

  static bool _isValidForeignKey(String? id) {
    if (id == null || id.isEmpty) return false;
    if (AppUuid.isValid(id)) return true;
    if (id.contains('-') && (id.startsWith('cat-') || id.startsWith('mood-') || id.startsWith('test-'))) {
      return true;
    }
    return false;
  }
}
