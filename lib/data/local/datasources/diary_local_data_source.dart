import 'package:drift/drift.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/utils/date_iso.dart';
import '../../../domain/entities/diary_search_query.dart';
import '../database/app_database.dart';

/// Lightweight per-entry facts for one month (spec §103: the calendar
/// must never load the entire diary — only these facts, one month at a
/// time).
class DayMonthFact {
  const DayMonthFact({
    required this.entryDate,
    required this.createdAt,
    this.moodId,
    this.mediaCount = 0,
  });

  /// ISO 'yyyy-MM-dd'.
  final String entryDate;
  final DateTime createdAt;
  final String? moodId;
  final int mediaCount;
}

/// Drift data source for diary entries.
class DiaryLocalDataSource {
  DiaryLocalDataSource(this._db);

  final AppDatabase _db;

  Future<void> insert(DiaryEntriesCompanion entry) =>
      _db.into(_db.diaryEntries).insert(entry);

  Future<void> insertOrUpdate(DiaryEntriesCompanion entry) =>
      _db.into(_db.diaryEntries).insertOnConflictUpdate(entry);

  Future<DiaryEntry?> getById(String id) =>
      (_db.select(_db.diaryEntries)..where((t) => t.id.equals(id)))
          .getSingleOrNull();

  /// All entries of one day (not deleted), oldest first.
  Future<List<DiaryEntry>> getByDate(String userId, String isoDate) =>
      _entriesQuery(userId: userId, date: isoDate).get();

  Stream<List<DiaryEntry>> watchByDate(String userId, String isoDate) =>
      _entriesQuery(userId: userId, date: isoDate).watch();

  Future<List<DiaryEntry>> getAll(String userId) => _allQuery(userId).get();

  Stream<List<DiaryEntry>> watchAll(String userId) =>
      _allQuery(userId).watch();

  SimpleSelectStatement<$DiaryEntriesTable, DiaryEntry> _entriesQuery({
    required String userId,
    required String date,
  }) {
    return _db.select(_db.diaryEntries)
      ..where((t) =>
          t.userId.equals(userId) &
          t.entryDate.equals(date) &
          t.deletedAt.isNull())
      ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]);
  }

  SimpleSelectStatement<$DiaryEntriesTable, DiaryEntry> _allQuery(
      String userId) {
    return _db.select(_db.diaryEntries)
      ..where((t) => t.userId.equals(userId) & t.deletedAt.isNull())
      ..orderBy([
        (t) => OrderingTerm.desc(t.entryDate),
        (t) => OrderingTerm.desc(t.createdAt),
      ]);
  }

  /// Applies a partial update patch to a row.
  Future<void> update(String id, DiaryEntriesCompanion patch) =>
      (_db.update(_db.diaryEntries)..where((t) => t.id.equals(id)))
          .write(patch);

  /// Rows needing upload (created/changed locally, not yet in the cloud).
  Future<List<DiaryEntry>> pending(String userId) =>
      (_db.select(_db.diaryEntries)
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
      (_db.update(_db.diaryEntries)..where((t) => t.id.isIn(ids))).write(
        const DiaryEntriesCompanion(
          syncStatus: Value(AppConstants.syncStatusSynced),
        ),
      );

  // ── Calendar (spec §103) ──────────────────────────────────────
  //
  // ONE query per month, returning only (entryDate, moodId, createdAt,
  // mediaCount) per entry — never entry content. Re-emits automatically
  // when diary_entries or media change (readsFrom).
  //
  // NOTE: raw column names are camelCase because drift's default column
  // name is the Dart getter name; table names are snake_case.
  static const String _monthFactsSql = '''
SELECT
  e.entry_date AS entry_date,
  e.mood_id AS mood_id,
  e.created_at AS created_at,
  (SELECT COUNT(*) FROM media md
     WHERE md.entry_id = e.id AND md.deleted_at IS NULL) AS media_count
FROM diary_entries e
WHERE e.user_id = ?
  AND e.deleted_at IS NULL
  AND e.entry_date BETWEEN ? AND ?
''';

  Stream<List<DayMonthFact>> watchMonthFacts(
    String userId,
    String isoStart,
    String isoEnd,
  ) {
    return _db
        .customSelect(
          _monthFactsSql,
          variables: [
            Variable.withString(userId),
            Variable.withString(isoStart),
            Variable.withString(isoEnd),
          ],
          readsFrom: {_db.diaryEntries, _db.media},
        )
        .watch()
        .map((rows) => [
              for (final row in rows)
                DayMonthFact(
                  entryDate: row.read<String>('entry_date'),
                  createdAt: row.read<DateTime>('created_at'),
                  moodId: row.readNullable<String>('mood_id'),
                  mediaCount: row.read<int>('media_count'),
                ),
            ]);
  }

  // ── Search (spec §12, §65, §66, §103) ──────────────────────────
  //
  // Two-step search:
  //  1. RAW SQL finds matching entry IDs (newest first) — LIKE ESCAPE
  //     for literal %/_ safety, EXISTS for media filters, ORDER BY
  //     date/created. Only IDs (and the term as a bound variable —
  //     never logged) cross this boundary.
  //  2. A chunked DSL fetch (500 ids/batch — SQLite variable limits)
  //     maps the IDs back to rows, preserving the SQL order.
  // Raw SQLite column names in Drift are snake_case.
  static const String _likeClause =
      r" AND (e.title LIKE ? ESCAPE '\' OR e.content LIKE ? ESCAPE '\')";
  static const String _hasPhotoClause =
      r" AND EXISTS (SELECT 1 FROM media m WHERE m.entry_id = e.id AND m.type = 'photo' AND m.deleted_at IS NULL)";
  static const String _noPhotoClause =
      r" AND NOT EXISTS (SELECT 1 FROM media m WHERE m.entry_id = e.id AND m.type = 'photo' AND m.deleted_at IS NULL)";
  static const String _hasAudioClause =
      r" AND EXISTS (SELECT 1 FROM media m WHERE m.entry_id = e.id AND m.type = 'audio' AND m.deleted_at IS NULL)";
  static const String _noAudioClause =
      r" AND NOT EXISTS (SELECT 1 FROM media m WHERE m.entry_id = e.id AND m.type = 'audio' AND m.deleted_at IS NULL)";

  Future<List<DiaryEntry>> searchEntries(
    String userId,
    DiarySearchQuery query,
  ) async {
    final where = StringBuffer('e.user_id = ? AND e.deleted_at IS NULL');
    final variables = <Variable<Object>>[Variable.withString(userId)];

    // Multi-word terms use AND semantics: every word must appear in the
    // title or the content. SQLite's LIKE is ASCII case-insensitive by
    // default (Urdu text is caseless — both scripts covered).
    for (final word in query.searchWords) {
      where.write(_likeClause);
      final pattern = '%$word%';
      variables.add(Variable.withString(pattern));
      variables.add(Variable.withString(pattern));
    }

    final categoryId = query.categoryId;
    if (categoryId != null) {
      where.write(' AND e.category_id = ?');
      variables.add(Variable.withString(categoryId));
    }
    final moodId = query.moodId;
    if (moodId != null) {
      where.write(' AND e.mood_id = ?');
      variables.add(Variable.withString(moodId));
    }
    final dateFrom = query.dateFrom;
    if (dateFrom != null) {
      where.write(' AND e.entry_date >= ?');
      variables.add(Variable.withString(DateIso.format(dateFrom)));
    }
    final dateTo = query.dateTo;
    if (dateTo != null) {
      where.write(' AND e.entry_date <= ?');
      variables.add(Variable.withString(DateIso.format(dateTo)));
    }
    if (query.hasPhoto == true) {
      where.write(_hasPhotoClause);
    } else if (query.hasPhoto == false) {
      where.write(_noPhotoClause);
    }
    if (query.hasAudio == true) {
      where.write(_hasAudioClause);
    } else if (query.hasAudio == false) {
      where.write(_noAudioClause);
    }
    final minWords = query.minWords;
    if (minWords != null) {
      where.write(' AND e.word_count >= ?');
      variables.add(Variable.withInt(minWords));
    }
    final maxWords = query.maxWords;
    if (maxWords != null) {
      where.write(' AND e.word_count <= ?');
      variables.add(Variable.withInt(maxWords));
    }

    final idRows = await _db
        .customSelect(
          'SELECT e.id AS id FROM diary_entries e WHERE $where '
          'ORDER BY e.entry_date DESC, e.created_at DESC',
          variables: variables,
          readsFrom: {_db.diaryEntries, _db.media},
        )
        .get();
    final ids = idRows.map((row) => row.read<String>('id')).toList();
    if (ids.isEmpty) return const [];

    final rows = <DiaryEntry>[];
    for (var i = 0; i < ids.length; i += 500) {
      final chunk = ids.skip(i).take(500).toList();
      rows.addAll(await (_db.select(_db.diaryEntries)
            ..where((t) => t.id.isIn(chunk)))
          .get());
    }
    final byId = {for (final row in rows) row.id: row};
    return [for (final id in ids) byId[id]!];
  }

  /// Entries with entry_date in [isoFrom]–[isoTo] (inclusive; null =
  /// unbounded), oldest first. Soft-deleted excluded (statistics + §103).
  Future<List<DiaryEntry>> getBetween(
    String userId,
    String? isoFrom,
    String? isoTo,
  ) =>
      (_db.select(_db.diaryEntries)
            ..where((t) {
              var condition =
                  t.userId.equals(userId) & t.deletedAt.isNull();
              if (isoFrom != null) {
                condition =
                    condition & t.entryDate.isBiggerOrEqualValue(isoFrom);
              }
              if (isoTo != null) {
                condition =
                    condition & t.entryDate.isSmallerOrEqualValue(isoTo);
              }
              return condition;
            })
            ..orderBy([
              (t) => OrderingTerm.asc(t.entryDate),
              (t) => OrderingTerm.asc(t.createdAt),
            ]))
          .get();

  // ── Trash / permanent delete (Task 23, spec §83) ─────────────

  /// All soft-deleted entries, newest deleted first.
  Stream<List<DiaryEntry>> watchTrash(String userId) =>
      (_db.select(_db.diaryEntries)
            ..where((t) =>
                t.userId.equals(userId) & t.deletedAt.isNotNull())
            ..orderBy([(t) => OrderingTerm.desc(t.deletedAt)]))
          .watch();

  /// A specific soft-deleted entry.
  Future<DiaryEntry?> getDeletedById(String id) =>
      (_db.select(_db.diaryEntries)
            ..where((t) => t.id.equals(id) & t.deletedAt.isNotNull()))
          .getSingleOrNull();

  /// Restores a soft-deleted entry (clears deletedAt).
  Future<void> restoreEntry(String id) =>
      (_db.update(_db.diaryEntries)..where((t) => t.id.equals(id)))
          .write(DiaryEntriesCompanion(
        deletedAt: const Value(null),
        updatedAt: Value(DateTime.now()),
        syncStatus: const Value(AppConstants.syncStatusPending),
      ));

  /// HARD delete: the entry row + all child rows (cascade — spec §83).
  /// IRREVERSIBLE. Only call after double confirmation.
  Future<void> hardDeleteCascade(String entryId) async {
    // Delete entry blocks.
    await (_db.delete(_db.entryBlocks)
          ..where((t) => t.entryId.equals(entryId)))
        .go();

    // Delete embeddings.
    await (_db.delete(_db.embeddings)
          ..where((t) => t.entryId.equals(entryId)))
        .go();

    // Delete media references (DB rows — files left in place).
    await (_db.delete(_db.media)
          ..where((t) => t.entryId.equals(entryId)))
        .go();

    // Delete the entry itself.
    await (_db.delete(_db.diaryEntries)
          ..where((t) => t.id.equals(entryId)))
        .go();
  }
}

