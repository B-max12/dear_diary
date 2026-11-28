import '../../core/constants/app_constants.dart';
import '../../core/errors/failures.dart';
import '../../core/utils/session_reader.dart';
import '../../domain/entities/entry_block.dart';
import '../../domain/repositories/entry_block_repository.dart';
import '../local/datasources/entry_block_local_data_source.dart';
import '../remote/supabase/cloud_data_source.dart';
import '../sync/sync_engine.dart';
import 'entry_block_mapper.dart';

/// Local-first implementation of [EntryBlockRepository] + sync pusher.
///
/// Registered AFTER [DiaryRepositoryImpl] in the sync engine so that
/// cloud foreign keys (entry_blocks.entry_id → diary_entries.id) are
/// satisfied: parent rows are always uploaded first.
class EntryBlockRepositoryImpl
    implements EntryBlockRepository, SyncPusher, TablePuller {
  EntryBlockRepositoryImpl({
    required EntryBlockLocalDataSource local,
    required CloudDataSource cloud,
    required SessionReader session,
    required SyncTrigger trigger,
    int batchSize = 50,
  })  : _local = local,
        _cloud = cloud,
        _session = session,
        _trigger = trigger,
        _batchSize = batchSize;

  final EntryBlockLocalDataSource _local;
  final CloudDataSource _cloud;
  final SessionReader _session;
  final SyncTrigger _trigger;
  final int _batchSize;

  // ── Read ──────────────────────────────────────────────────────

  @override
  Future<List<EntryBlock>> getByEntryId(String entryId) async {
    final rows = await _local.getByEntryId(entryId);
    return rows.map(EntryBlockMapper.toDomain).toList();
  }

  @override
  Future<List<EntryBlock>> getByEntry(String entryId) => getByEntryId(entryId);

  // ── Replace All (atomic) ──────────────────────────────────────

  @override
  Future<void> replaceAll(String entryId, List<EntryBlock> blocks) async {
    final userId = _requireUserId();

    // Hard-delete old blocks locally (they're being replaced in full).
    await _local.hardDeleteByEntryId(entryId);

    if (blocks.isNotEmpty) {
      await _local.insertAll([
        for (final block in blocks)
          EntryBlockMapper.toCompanion(
            block.userId.isEmpty
                ? EntryBlock(
                    id: block.id,
                    userId: userId,
                    entryId: block.entryId,
                    blockType: block.blockType,
                    position: block.position,
                    content: block.content,
                    metadata: block.metadata,
                  )
                : block,
            syncStatus: AppConstants.syncStatusPending,
          ),
      ]);
    }

    _trigger.scheduleSync();
  }

  // ── Delete by Entry ───────────────────────────────────────────

  @override
  Future<void> deleteByEntryId(String entryId) async {
    await _local.softDeleteByEntryId(entryId);
    _trigger.scheduleSync();
  }

  // ── Sync ──────────────────────────────────────────────────────

  @override
  Future<void> sync() => _trigger.syncNow();

  @override
  Future<int> pushPending() async {
    final userId = _session.currentUserId;
    if (userId == null) return 0;

    final pending = await _local.pending(userId);
    if (pending.isEmpty) return 0;

    var pushed = 0;
    for (var i = 0; i < pending.length; i += _batchSize) {
      final batch = pending.skip(i).take(_batchSize).toList();
      await _cloud.upsert(
        'entry_blocks',
        batch.map(EntryBlockMapper.toCloudJson).toList(),
      );
      await _local.markSynced(batch.map((r) => r.id).toList());
      pushed += batch.length;
    }
    return pushed;
  }

  @override
  Future<int> pull() async {
    final userId = _session.currentUserId;
    if (userId == null || !_cloud.canSync) return 0;
    try {
      final rows = await _cloud.fetchRows('entry_blocks', userId: userId);
      for (final row in rows) {
        await _local.insertOrUpdate(EntryBlockMapper.fromCloudJson(row));
      }
      return rows.length;
    } catch (_) {
      return 0;
    }
  }

  // ── Helpers ───────────────────────────────────────────────────

  String _requireUserId() {
    final userId = _session.currentUserId;
    if (userId == null) {
      throw const AuthFailure('You must be signed in to save blocks.');
    }
    return userId;
  }
}
