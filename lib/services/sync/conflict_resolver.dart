import 'package:drift/drift.dart' show Value;

import '../../core/constants/app_constants.dart';
import '../../data/local/database/app_database.dart' as local;
import '../../data/local/datasources/diary_local_data_source.dart';
import '../../data/sync/conflict_store.dart';
import '../../data/sync/sync_engine.dart';
import '../../domain/entities/sync_conflict.dart';

/// Resolves sync conflicts by applying the user's choice (spec §75).
/// Never called automatically — only from explicit user action in the UI.
class ConflictResolver {
  ConflictResolver({
    required ConflictStore conflictStore,
    required SyncEngine engine,
    required DiaryLocalDataSource local,
    required String? Function() currentUserId,
  })  : _conflictStore = conflictStore,
        _engine = engine,
        _local = local,
        _currentUserId = currentUserId;

  final ConflictStore _conflictStore;
  final SyncEngine _engine;
  final DiaryLocalDataSource _local;
  final String? Function() _currentUserId;

  /// Resolves a conflict by applying the winning version.
  /// [keepLocal] = true → local version wins (marked pending, pushes on next sync).
  /// [keepLocal] = false → cloud version wins (local overwritten with cloud, marked synced).
  Future<void> resolve(
    SyncConflict conflict, {
    required bool keepLocal,
  }) async {
    final userId = _currentUserId();
    if (userId == null) return;

    if (conflict.tableName != 'diary_entries') return;

    if (keepLocal) {
      // Local wins → mark as pending so the next push updates the cloud.
      await _local.update(
        conflict.recordId,
        local.DiaryEntriesCompanion(
          syncStatus: const Value(AppConstants.syncStatusPending),
          updatedAt: Value(DateTime.now()),
        ),
      );
    } else {
      // Cloud wins → apply cloud version locally, mark as synced.
      final cloud = conflict.cloudVersion;
      await _local.update(
        conflict.recordId,
        local.DiaryEntriesCompanion(
          title: Value(cloud['title'] as String?),
          categoryId: Value(cloud['category_id'] as String?),
          moodId: Value(cloud['mood_id'] as String?),
          content: Value(cloud['content'] as String? ?? ''),
          wordCount: Value((cloud['word_count'] as num?)?.toInt() ?? 0),
          updatedAt: Value(DateTime.now()),
          deletedAt: Value(
            cloud['deleted_at'] != null ? DateTime.tryParse(cloud['deleted_at'] as String) : null,
          ),
          syncStatus: const Value(AppConstants.syncStatusSynced),
        ),
      );
    }

    // Remove from the conflict store.
    _conflictStore.resolve(conflict.tableName, conflict.recordId);

    // Trigger a sync to push the resolution if local won.
    _engine.scheduleSync();
  }
}
