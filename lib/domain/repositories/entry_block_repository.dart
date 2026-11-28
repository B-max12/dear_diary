import '../entities/entry_block.dart';

/// Contract for entry-block storage (spec §59 — entry_blocks is the
/// source of truth for formatting).
///
/// Implementations are LOCAL-FIRST: every method reads/writes local
/// SQLite immediately and NEVER requires internet.
abstract interface class EntryBlockRepository {
  /// Returns all blocks for [entryId], ordered by [position].
  Future<List<EntryBlock>> getByEntryId(String entryId);

  /// Alias for [getByEntryId].
  Future<List<EntryBlock>> getByEntry(String entryId);

  /// Atomic replace: deletes existing blocks for [entryId], inserts
  /// [blocks] with correct positions.  All new rows marked `pending`.
  Future<void> replaceAll(String entryId, List<EntryBlock> blocks);

  /// Soft-deletes all blocks for [entryId] (called when the diary entry
  /// itself is deleted).
  Future<void> deleteByEntryId(String entryId);

  /// Pushes pending block rows to the cloud (SyncPusher contract).
  Future<void> sync();
}
