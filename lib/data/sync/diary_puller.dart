import 'package:drift/drift.dart' show Value;

import '../../core/constants/app_constants.dart';
import '../../domain/entities/sync_conflict.dart';
import '../local/database/app_database.dart' as local;
import '../local/datasources/diary_local_data_source.dart';
import '../remote/supabase/cloud_data_source.dart';
import 'conflict_store.dart';
import 'sync_engine.dart';

/// Pulls diary entries from the cloud, reconciling them into local SQLite
/// and detecting conflicts when local pending changes overlap with newer cloud edits (spec §75).
class DiaryPuller implements SyncPuller {
  DiaryPuller({
    required CloudDataSource cloud,
    required DiaryLocalDataSource local,
    required String? Function() currentUserId,
    required ConflictStore conflictStore,
  })  : _cloud = cloud,
        _local = local,
        _currentUserId = currentUserId,
        _conflictStore = conflictStore;

  final CloudDataSource _cloud;
  final DiaryLocalDataSource _local;
  final String? Function() _currentUserId;
  final ConflictStore _conflictStore;

  ConflictStore get conflictStore => _conflictStore;

  @override
  Future<({int inserted, int updated, int conflicts})> pull(DateTime since) async {
    final userId = _currentUserId();
    if (userId == null) {
      return (inserted: 0, updated: 0, conflicts: 0);
    }

    var inserted = 0;
    var updated = 0;
    var conflicts = 0;

    final cloudRows = await _cloud.fetchUpdated('diary_entries', userId, since);

    for (final cloudRow in cloudRows) {
      final id = cloudRow['id'] as String?;
      if (id == null) continue;

      final localRow = await _local.getById(id);

      if (localRow == null) {
        // Cloud row is not present locally -> INSERT
        await _insertFromCloud(cloudRow);
        inserted++;
      } else {
        final cloudUpdated = _parseDate(cloudRow['updated_at']);
        if (cloudUpdated == null || !cloudUpdated.isAfter(localRow.updatedAt)) {
          // Cloud is not newer -> skip
          continue;
        }

        final isLocalPending = localRow.syncStatus == AppConstants.syncStatusLocal ||
            localRow.syncStatus == AppConstants.syncStatusPending;

        if (isLocalPending) {
          // Both devices edited independently -> CONFLICT
          _conflictStore.add(
            SyncConflict(
              tableName: 'diary_entries',
              recordId: id,
              localVersion: _toCloudJson(localRow),
              cloudVersion: cloudRow,
            ),
          );
          conflicts++;
        } else {
          // Local is already synced, cloud is newer -> UPDATE (cloud wins)
          await _updateFromCloud(id, cloudRow);
          updated++;
        }
      }
    }

    return (inserted: inserted, updated: updated, conflicts: conflicts);
  }

  Future<void> _insertFromCloud(Map<String, dynamic> row) async {
    await _local.insert(local.DiaryEntriesCompanion(
      id: Value(row['id'] as String),
      userId: Value(row['user_id'] as String),
      entryDate: Value(row['entry_date'] as String),
      title: Value(row['title'] as String?),
      categoryId: Value(row['category_id'] as String?),
      moodId: Value(row['mood_id'] as String?),
      content: Value(row['content'] as String? ?? ''),
      wordCount: Value((row['word_count'] as num?)?.toInt() ?? 0),
      createdAt: Value(_parseDate(row['created_at']) ?? DateTime.now()),
      updatedAt: Value(_parseDate(row['updated_at']) ?? DateTime.now()),
      deletedAt: Value(_parseDate(row['deleted_at'])),
      syncStatus: const Value(AppConstants.syncStatusSynced),
    ));
  }

  Future<void> _updateFromCloud(String id, Map<String, dynamic> row) async {
    await _local.update(
      id,
      local.DiaryEntriesCompanion(
        title: Value(row['title'] as String?),
        categoryId: Value(row['category_id'] as String?),
        moodId: Value(row['mood_id'] as String?),
        content: Value(row['content'] as String? ?? ''),
        wordCount: Value((row['word_count'] as num?)?.toInt() ?? 0),
        updatedAt: Value(_parseDate(row['updated_at']) ?? DateTime.now()),
        deletedAt: Value(_parseDate(row['deleted_at'])),
        syncStatus: const Value(AppConstants.syncStatusSynced),
      ),
    );
  }

  static DateTime? _parseDate(dynamic value) {
    if (value is String) {
      try {
        return DateTime.parse(value);
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  static Map<String, dynamic> _toCloudJson(local.DiaryEntry row) {
    return <String, dynamic>{
      'id': row.id,
      'user_id': row.userId,
      'entry_date': row.entryDate,
      'title': row.title,
      'category_id': row.categoryId,
      'mood_id': row.moodId,
      'content': row.content,
      'word_count': row.wordCount,
      'created_at': row.createdAt.toIso8601String(),
      'updated_at': row.updatedAt.toIso8601String(),
      'deleted_at': row.deletedAt?.toIso8601String(),
    };
  }
}
