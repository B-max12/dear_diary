import 'package:drift/drift.dart' show Value;

import '../../core/constants/app_constants.dart';
import '../../core/errors/failures.dart';
import '../../core/utils/app_uuid.dart';
import '../../core/utils/date_iso.dart';
import '../../core/utils/session_reader.dart';
import '../../core/utils/text_metrics.dart';
import '../../domain/entities/calendar_day.dart';
import '../../domain/entities/diary_entry.dart';
import '../../domain/entities/diary_entry_patch.dart';
import '../../domain/entities/diary_search_query.dart';
import '../../domain/repositories/diary_repository.dart';
import '../local/database/app_database.dart' as local;
import '../local/datasources/diary_local_data_source.dart';
import '../remote/supabase/cloud_data_source.dart';
import '../sync/sync_engine.dart';
import 'diary_entry_mapper.dart';

/// Local-first implementation of [DiaryRepository].
///
/// Every write goes to local SQLite IMMEDIATELY (works offline), is marked
/// `pending`, and the [SyncEngine] uploads it later. Reads also come from
/// the local database.
class DiaryRepositoryImpl
    implements DiaryRepository, SyncPusher, TablePuller {
  DiaryRepositoryImpl({
    required DiaryLocalDataSource local,
    required CloudDataSource cloud,
    required SessionReader session,
    required SyncTrigger trigger,
    int batchSize = 50,
  })  : _local = local,
        _cloud = cloud,
        _session = session,
        _trigger = trigger,
        _batchSize = batchSize;

  final DiaryLocalDataSource _local;
  final CloudDataSource _cloud;
  final SessionReader _session;
  final SyncTrigger _trigger;
  final int _batchSize;

  void _log(String msg) => print('[DiaryRepository] $msg');

  // ── Create ────────────────────────────────────────────────────

  @override
  Future<DiaryEntry> create({
    required DateTime entryDate,
    String? title,
    String? categoryId,
    String? moodId,
    String content = '',
  }) async {
    final userId = _requireUserId();
    _log('CREATE: userId=$userId entryDate=$entryDate title=$title');

    final now = DateTime.now();
    final id = AppUuid.generate();

    await _local.insert(local.DiaryEntriesCompanion.insert(
      id: id,
      userId: userId,
      entryDate: DateIso.format(entryDate),
      title: Value(title),
      categoryId: Value(categoryId),
      moodId: Value(moodId),
      content: Value(content),
      wordCount: Value(TextMetrics.countWords(content)),
      createdAt: Value(now),
      updatedAt: Value(now),
      syncStatus: const Value(AppConstants.syncStatusPending),
    ));
    _log('CREATE: inserted id=$id syncStatus=pending');

    _trigger.scheduleSync();
    _log('CREATE: scheduleSync() called');

    final row = await _local.getById(id);
    _log('CREATE: verified row exists id=${row?.id} syncStatus=${row?.syncStatus}');
    return DiaryEntryMapper.toDomain(row!);
  }

  // ── Read ──────────────────────────────────────────────────────

  @override
  Future<DiaryEntry?> getById(String id) async {
    final row = await _local.getById(id);
    if (row == null || row.deletedAt != null) return null;
    return DiaryEntryMapper.toDomain(row);
  }

  @override
  Future<List<DiaryEntry>> getByDate(DateTime date) async {
    final userId = _session.currentUserId;
    if (userId == null) return const [];
    final rows = await _local.getByDate(userId, DateIso.format(date));
    return rows.map(DiaryEntryMapper.toDomain).toList();
  }

  @override
  Future<List<DiaryEntry>> getAll() async {
    final userId = _session.currentUserId;
    if (userId == null) return const [];
    final rows = await _local.getAll(userId);
    return rows.map(DiaryEntryMapper.toDomain).toList();
  }

  // ── Calendar (spec §12–§14, §103) ─────────────────────────────

  @override
  Stream<List<CalendarDay>> watchCalendarMonth(int year, int month) {
    final userId = _session.currentUserId;
    if (userId == null) return const Stream.empty();

    final first = DateTime(year, month, 1);
    final last = DateTime(year, month + 1, 0); // last day of the month

    return _local
        .watchMonthFacts(userId, DateIso.format(first), DateIso.format(last))
        .map(aggregateMonthFacts);
  }

  /// Groups month facts into per-day aggregates. Pure & unit-testable.
  static List<CalendarDay> aggregateMonthFacts(List<DayMonthFact> facts) {
    final byDate = <String, List<DayMonthFact>>{};
    for (final fact in facts) {
      byDate.putIfAbsent(fact.entryDate, () => []).add(fact);
    }

    final days = <CalendarDay>[];
    for (final entry in byDate.entries) {
      final list = entry.value
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
      final latest = list.last;
      days.add(CalendarDay(
        date: DateIso.parse(entry.key),
        entryCount: list.length,
        moodId: latest.moodId,
        hasMedia: list.any((f) => f.mediaCount > 0),
      ));
    }
    days.sort((a, b) => a.date.compareTo(b.date));
    return days;
  }

  // ── AI analysis retrieval (Task 20) ───────────────────────────

  @override
  Future<List<DiaryEntry>> getBetweenDates(DateTime from, DateTime to) async {
    final userId = _session.currentUserId;
    if (userId == null) return const [];
    final rows = await _local.getBetween(
        userId, DateIso.format(from), DateIso.format(to));
    return rows.map(DiaryEntryMapper.toDomain).toList();
  }

  // ── Search (spec §12, §65, §66) ────────────────────────────────

  @override
  Future<List<DiaryEntry>> search(DiarySearchQuery query) async {
    if (query.isEmpty) return const [];
    final userId = _session.currentUserId;
    if (userId == null) return const [];
    final rows = await _local.searchEntries(userId, query);
    return rows.map(DiaryEntryMapper.toDomain).toList();
  }

  // ── Update ────────────────────────────────────────────────────

  @override
  Future<DiaryEntry> update(String id, DiaryEntryPatch patch) async {
    final existing = await _local.getById(id);
    if (existing == null || existing.deletedAt != null) {
      throw const NotFoundFailure('Entry not found.');
    }

    _log('UPDATE: id=$id patch=$patch');

    // Nothing to change — do NOT touch updatedAt / syncStatus.
    if (patch.isEmpty) {
      _log('UPDATE: patch empty, skipping');
      return DiaryEntryMapper.toDomain(existing);
    }

    await _local.update(
      id,
      local.DiaryEntriesCompanion(
        entryDate: patch.entryDate.isSet
            ? Value(DateIso.format(patch.entryDate.value!))
            : const Value.absent(),
        title: _requiredPatch(patch.title),
        categoryId: _optionalPatch(patch.categoryId),
        moodId: _optionalPatch(patch.moodId),
        content: _requiredPatch(patch.content),
        wordCount: patch.content.isSet
            ? Value(TextMetrics.countWords(patch.content.value ?? ''))
            : const Value.absent(),
        updatedAt: Value(DateTime.now()),
        syncStatus: const Value(AppConstants.syncStatusPending),
      ),
    );
    _log('UPDATE: marked syncStatus=pending');

    _trigger.scheduleSync();
    _log('UPDATE: scheduleSync() called');

    final row = await _local.getById(id);
    _log('UPDATE: verified id=${row?.id} syncStatus=${row?.syncStatus}');
    return DiaryEntryMapper.toDomain(row!);
  }

  /// `FieldPatch<String>` → drift Value (value never null inside).
  static Value<String> _requiredPatch(FieldPatch<String> field) =>
      field.isSet ? Value(field.value ?? '') : const Value.absent();

  /// `FieldPatch<String?>` → drift Value (null means CLEAR the column).
  static Value<String?> _optionalPatch(FieldPatch<String?> field) =>
      field.isSet ? Value(field.value) : const Value.absent();

  // ── Delete (soft) ─────────────────────────────────────────────

  @override
  Future<void> delete(String id) async {
    final existing = await _local.getById(id);
    if (existing == null || existing.deletedAt != null) {
      throw const NotFoundFailure('Entry not found.');
    }

    _log('DELETE: id=$id');

    await _local.update(
      id,
      local.DiaryEntriesCompanion(
        deletedAt: Value(DateTime.now()),
        updatedAt: Value(DateTime.now()),
        syncStatus: const Value(AppConstants.syncStatusPending),
      ),
    );
    _log('DELETE: marked syncStatus=pending deletedAt=now');

    _trigger.scheduleSync();
    _log('DELETE: scheduleSync() called');
  }

  // ── Watch ─────────────────────────────────────────────────────

  @override
  Stream<List<DiaryEntry>> watchByDate(DateTime date) {
    final userId = _session.currentUserId;
    if (userId == null) return const Stream.empty();
    return _local
        .watchByDate(userId, DateIso.format(date))
        .map((rows) => rows.map(DiaryEntryMapper.toDomain).toList());
  }

  @override
  Stream<List<DiaryEntry>> watchAll() {
    final userId = _session.currentUserId;
    if (userId == null) return const Stream.empty();
    return _local
        .watchAll(userId)
        .map((rows) => rows.map(DiaryEntryMapper.toDomain).toList());
  }

  // ── Trash / permanent delete (Task 23, spec §50, §83) ─────────

  @override
  Future<void> restore(String id) async {
    final deleted = await _local.getDeletedById(id);
    if (deleted == null) {
      throw const NotFoundFailure('Deleted entry not found.');
    }
    await _local.restoreEntry(id);
    _trigger.scheduleSync();
  }

  @override
  Future<void> permanentlyDelete(String id) async {
    // HARD delete — entry + blocks + embeddings + media refs.
    // IRREVERSIBLE (spec §50: only after double confirmation).
    await _local.hardDeleteCascade(id);
  }

  @override
  Stream<List<DiaryEntry>> watchTrash() {
    final userId = _session.currentUserId;
    if (userId == null) return const Stream.empty();
    return _local.watchTrash(userId).map(
        (rows) => rows.map(DiaryEntryMapper.toDomain).toList());
  }

  @override
  Future<DiaryEntry?> getDeletedById(String id) async {
    final row = await _local.getDeletedById(id);
    if (row == null) return null;
    return DiaryEntryMapper.toDomain(row);
  }

  // ── Sync (SyncPusher) ─────────────────────────────────────────

  @override
  Future<void> sync() => _trigger.syncNow();

  @override
  Future<int> pull() async {
    final userId = _session.currentUserId;
    if (userId == null || !_cloud.canSync) return 0;
    try {
      final rows = await _cloud.fetchRows('diary_entries', userId: userId);
      for (final row in rows) {
        await _local.insertOrUpdate(DiaryEntryMapper.fromCloudJson(row));
      }
      return rows.length;
    } catch (_) {
      return 0;
    }
  }

  @override
  Future<int> pushPending() async {
    final userId = _session.currentUserId;
    if (userId == null) return 0;

    final pending = await _local.pending(userId);
    _log('PUSH: userId=$userId pendingCount=${pending.length}');

    if (pending.isEmpty) return 0;

    var pushed = 0;
    for (var i = 0; i < pending.length; i += _batchSize) {
      final batch = pending.skip(i).take(_batchSize).toList();
      _log('PUSH: batch ${(i / _batchSize).floor() + 1} size=${batch.length} ids=${batch.map((e) => e.id).toList()}');
      try {
        // Upsert by id → idempotent: duplicate uploads are impossible.
        await _cloud.upsert(
          'diary_entries',
          batch.map(DiaryEntryMapper.toCloudJson).toList(),
        );
        _log('PUSH: upsert succeeded');
        // Mark synced ONLY after a successful upload. If the app dies
        // before this line, the batch simply re-uploads next time.
        await _local.markSynced(batch.map((r) => r.id).toList());
        _log('PUSH: marked synced ids=${batch.map((r) => r.id).toList()}');
        pushed += batch.length;
      } catch (e) {
        if (batch.length > 1) {
          _log('PUSH: batch of ${batch.length} failed ($e). Falling back to row-level isolation.');
          for (final row in batch) {
            try {
              await _cloud.upsert(
                'diary_entries',
                [DiaryEntryMapper.toCloudJson(row)],
              );
              await _local.markSynced([row.id]);
              pushed += 1;
              _log('PUSH: single row ${row.id} synced');
            } catch (rowErr) {
              _log('PUSH: quarantined row ${row.id} failed: $rowErr');
            }
          }
        } else {
          _log('PUSH: single entry upload failed ($e). Rethrowing.');
          rethrow;
        }
      }
    }
    _log('PUSH: complete pushed=$pushed');
    return pushed;
  }

  // ── Helpers ───────────────────────────────────────────────────

  String _requireUserId() {
    final userId = _session.currentUserId;
    if (userId == null) {
      throw const AuthFailure('You must be signed in to write entries.');
    }
    return userId;
  }
}
