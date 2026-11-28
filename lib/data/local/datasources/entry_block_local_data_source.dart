import 'package:drift/drift.dart';

import '../../../core/constants/app_constants.dart';
import '../database/app_database.dart';

/// Drift data source for entry_blocks (spec §59).
class EntryBlockLocalDataSource {
  EntryBlockLocalDataSource(this._db);

  final AppDatabase _db;

  /// All blocks for one entry, ordered by position.
  Future<List<EntryBlock>> getByEntryId(String entryId) =>
      (_db.select(_db.entryBlocks)
            ..where((t) => t.entryId.equals(entryId) & t.deletedAt.isNull())
            ..orderBy([(t) => OrderingTerm.asc(t.position)]))
          .get();

  /// Batch insert.
  Future<void> insertAll(List<EntryBlocksCompanion> rows) async {
    await _db.batch((batch) {
      batch.insertAll(_db.entryBlocks, rows);
    });
  }

  /// Single insert or update (used by pull-sync).
  Future<void> insertOrUpdate(EntryBlocksCompanion row) =>
      _db.into(_db.entryBlocks).insertOnConflictUpdate(row);

  /// Hard-deletes all blocks for an entry (they'll be re-inserted by
  /// replaceAll — no soft-delete needed for the replace path).
  Future<void> hardDeleteByEntryId(String entryId) =>
      (_db.delete(_db.entryBlocks)
            ..where((t) => t.entryId.equals(entryId)))
          .go();

  /// Soft-deletes all blocks for an entry (when the diary entry itself
  /// is deleted — the blocks need to sync their deleted_at to the cloud).
  Future<void> softDeleteByEntryId(String entryId) =>
      (_db.update(_db.entryBlocks)
            ..where(
                (t) => t.entryId.equals(entryId) & t.deletedAt.isNull()))
          .write(EntryBlocksCompanion(
        deletedAt: Value(DateTime.now()),
        updatedAt: Value(DateTime.now()),
        syncStatus: const Value(AppConstants.syncStatusPending),
      ));

  /// Rows needing upload.
  Future<List<EntryBlock>> pending(String userId) =>
      (_db.select(_db.entryBlocks)
            ..where((t) =>
                t.userId.equals(userId) &
                t.syncStatus.isIn(const [
                  AppConstants.syncStatusLocal,
                  AppConstants.syncStatusPending,
                ]))
            ..orderBy([(t) => OrderingTerm.asc(t.updatedAt)]))
          .get();

  /// Marks rows as successfully uploaded.
  Future<void> markSynced(List<String> ids) =>
      (_db.update(_db.entryBlocks)..where((t) => t.id.isIn(ids))).write(
        const EntryBlocksCompanion(
          syncStatus: Value(AppConstants.syncStatusSynced),
        ),
      );
}
