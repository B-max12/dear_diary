import 'package:drift/drift.dart' show Value;

import '../../core/constants/app_constants.dart';
import '../../core/errors/failures.dart';
import '../../core/utils/app_uuid.dart';
import '../../core/utils/date_iso.dart';
import '../../core/utils/letter_cipher.dart';
import '../../core/utils/session_reader.dart';
import '../../domain/entities/private_letter.dart';
import '../../domain/repositories/private_letter_repository.dart';
import '../local/database/app_database.dart' as local;
import '../local/datasources/private_letter_local_data_source.dart';
import '../remote/supabase/cloud_data_source.dart';
import '../sync/sync_engine.dart';
import 'private_letter_mapper.dart';

/// Private letter vault — encrypted at rest, isolated from all diary
/// features (spec §67, §68, Task 17).
class PrivateLetterRepositoryImpl
    implements PrivateLetterRepository, SyncPusher {
  PrivateLetterRepositoryImpl({
    required PrivateLetterLocalDataSource local,
    required CloudDataSource cloud,
    required SessionReader session,
    required SyncTrigger trigger,
    int batchSize = 50,
  })  : _local = local,
        _cloud = cloud,
        _session = session,
        _trigger = trigger,
        _batchSize = batchSize;

  final PrivateLetterLocalDataSource _local;
  final CloudDataSource _cloud;
  final SessionReader _session;
  final SyncTrigger _trigger;
  final int _batchSize;

  // ── Create ────────────────────────────────────────────────────

  @override
  Future<PrivateLetter> create({
    String? title,
    required String content,
  }) async {
    final userId = _requireUserId();
    final id = AppUuid.generate();
    final now = DateTime.now();

    // Encrypt BEFORE storing — plaintext never touches the DB.
    final encrypted = LetterCipher.encrypt(content, userId);

    await _local.insert(local.PrivateLettersCompanion.insert(
      id: id,
      userId: userId,
      letterDate: DateIso.format(now),
      title: Value(title?.trim()),
      content: Value(encrypted),
      isEncrypted: const Value(true),
      createdAt: Value(now),
      updatedAt: Value(now),
      syncStatus: const Value(AppConstants.syncStatusPending),
    ));

    _trigger.scheduleSync();

    return PrivateLetter(
      id: id,
      userId: userId,
      date: DateTime(now.year, now.month, now.day),
      title: title?.trim(),
      content: content, // decrypted (we just encrypted it — we have it)
      createdAt: now,
      updatedAt: now,
    );
  }

  // ── Read (decrypt at the boundary) ─────────────────────────────

  @override
  Future<PrivateLetter?> getById(String id) async {
    final userId = _session.currentUserId;
    if (userId == null) return null;
    final row = await _local.getActiveById(id);
    if (row == null) return null;
    return _decrypt(row, userId);
  }

  @override
  Future<List<PrivateLetter>> getAll() async {
    final userId = _session.currentUserId;
    if (userId == null) return const [];
    final rows = await _local.watchAll(userId).first;
    return rows.map((row) => _decrypt(row, userId)).toList();
  }

  @override
  Stream<List<PrivateLetter>> watchAll() {
    final userId = _session.currentUserId;
    if (userId == null) return const Stream.empty();
    return _local.watchAll(userId).map(
        (rows) => rows.map((row) => _decrypt(row, userId)).toList());
  }

  // ── Update ────────────────────────────────────────────────────

  @override
  Future<PrivateLetter> update(
    String id, {
    String? title,
    required String content,
  }) async {
    final existing = await _local.getById(id);
    if (existing == null || existing.deletedAt != null) {
      throw const NotFoundFailure('Letter not found.');
    }

    final encrypted = LetterCipher.encrypt(content, existing.userId);

    await _local.update(
      id,
      local.PrivateLettersCompanion(
        title: Value(title?.trim()),
        content: Value(encrypted),
        updatedAt: Value(DateTime.now()),
        syncStatus: const Value(AppConstants.syncStatusPending),
      ),
    );

    _trigger.scheduleSync();

    final row = await _local.getById(id);
    return _decrypt(row!, row.userId);
  }

  // ── Delete ────────────────────────────────────────────────────

  @override
  Future<void> delete(String id) async {
    final existing = await _local.getById(id);
    if (existing == null || existing.deletedAt != null) {
      throw const NotFoundFailure('Letter not found.');
    }
    await _local.update(
      id,
      local.PrivateLettersCompanion(
        deletedAt: Value(DateTime.now()),
        updatedAt: Value(DateTime.now()),
        syncStatus: const Value(AppConstants.syncStatusPending),
      ),
    );
    _trigger.scheduleSync();
  }

  @override
  Future<void> permanentlyDelete(String id) async {
    // HARD delete — no tombstone, no recovery. The row is GONE.
    await _local.hardDelete(id);
  }

  // ── Sync (SyncPusher) ─────────────────────────────────────────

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
      // Content is already encrypted in the DB — pushed as-is.
      await _cloud.upsert(
        'private_letters',
        batch.map(PrivateLetterMapper.toCloudJson).toList(),
      );
      await _local.markSynced(batch.map((r) => r.id).toList());
      pushed += batch.length;
    }
    return pushed;
  }

  // ── Helpers ───────────────────────────────────────────────────

  PrivateLetter _decrypt(local.PrivateLetter row, String userId) {
    return PrivateLetter(
      id: row.id,
      userId: row.userId,
      date: DateIso.parse(row.letterDate),
      title: row.title,
      content: row.isEncrypted
          ? LetterCipher.decrypt(row.content, userId)
          : row.content,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      deletedAt: row.deletedAt,
    );
  }

  String _requireUserId() {
    final userId = _session.currentUserId;
    if (userId == null) {
      throw const AuthFailure('You must be signed in first.');
    }
    return userId;
  }
}
