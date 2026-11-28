import 'package:drift/drift.dart';

import '../../../core/constants/app_constants.dart';
import '../database/app_database.dart' as local;

/// Drift data source for categories & moods.
class LookupLocalDataSource {
  LookupLocalDataSource(this._db);

  final local.AppDatabase _db;

  // ── Reads (active only — for pickers) ─────────────────────────

  Future<List<local.Category>> categories(String userId) =>
      _activeCategoriesQuery(userId).get();

  Stream<List<local.Category>> watchCategories(String userId) =>
      _activeCategoriesQuery(userId).watch();

  Future<List<local.Mood>> moods(String userId) =>
      _activeMoodsQuery(userId).get();

  Stream<List<local.Mood>> watchMoods(String userId) =>
      _activeMoodsQuery(userId).watch();

  // ── Reads (including soft-deleted — display resolution) ───────

  Future<List<local.Category>> allCategories(String userId) =>
      _allCategoriesQuery(userId).get();

  Stream<List<local.Category>> watchAllCategories(String userId) =>
      _allCategoriesQuery(userId).watch();

  Future<List<local.Mood>> allMoods(String userId) =>
      _allMoodsQuery(userId).get();

  Stream<List<local.Mood>> watchAllMoods(String userId) =>
      _allMoodsQuery(userId).watch();

  // ── Single-row reads ──────────────────────────────────────────

  Future<local.Category?> categoryById(String id) =>
      (_db.select(_db.categories)..where((t) => t.id.equals(id)))
          .getSingleOrNull();

  Future<local.Mood?> moodById(String id) =>
      (_db.select(_db.moods)..where((t) => t.id.equals(id)))
          .getSingleOrNull();

  /// Active category with this exact name (duplicate check).
  Future<local.Category?> activeCategoryByName(
          String userId, String name) =>
      (_db.select(_db.categories)
            ..where((t) =>
                t.userId.equals(userId) &
                t.name.equals(name) &
                t.deletedAt.isNull()))
          .getSingleOrNull();

  Future<local.Mood?> activeMoodByName(String userId, String name) =>
      (_db.select(_db.moods)
            ..where((t) =>
                t.userId.equals(userId) &
                t.name.equals(name) &
                t.deletedAt.isNull()))
          .getSingleOrNull();

  // ── Queries ───────────────────────────────────────────────────

  SimpleSelectStatement<local.$CategoriesTable, local.Category>
      _activeCategoriesQuery(String userId) {
    return _db.select(_db.categories)
      ..where((t) => t.userId.equals(userId) & t.deletedAt.isNull())
      ..orderBy([
        (t) => OrderingTerm.asc(t.sortOrder),
        (t) => OrderingTerm.asc(t.name),
      ]);
  }

  SimpleSelectStatement<local.$MoodsTable, local.Mood> _activeMoodsQuery(
      String userId) {
    return _db.select(_db.moods)
      ..where((t) => t.userId.equals(userId) & t.deletedAt.isNull())
      ..orderBy([
        (t) => OrderingTerm.asc(t.sortOrder),
        (t) => OrderingTerm.asc(t.name),
      ]);
  }

  SimpleSelectStatement<local.$CategoriesTable, local.Category>
      _allCategoriesQuery(String userId) {
    return _db.select(_db.categories)
      ..where((t) => t.userId.equals(userId))
      ..orderBy([
        (t) => OrderingTerm.asc(t.sortOrder),
        (t) => OrderingTerm.asc(t.name),
      ]);
  }

  SimpleSelectStatement<local.$MoodsTable, local.Mood> _allMoodsQuery(
      String userId) {
    return _db.select(_db.moods)
      ..where((t) => t.userId.equals(userId))
      ..orderBy([
        (t) => OrderingTerm.asc(t.sortOrder),
        (t) => OrderingTerm.asc(t.name),
      ]);
  }

  // ── Writes ────────────────────────────────────────────────────

  Future<void> insertCategory(
    local.CategoriesCompanion row, {
    InsertMode mode = InsertMode.insert,
  }) =>
      _db.into(_db.categories).insert(row, mode: mode);

  Future<void> insertMood(
    local.MoodsCompanion row, {
    InsertMode mode = InsertMode.insert,
  }) =>
      _db.into(_db.moods).insert(row, mode: mode);

  Future<void> updateCategory(String id, local.CategoriesCompanion patch) =>
      (_db.update(_db.categories)..where((t) => t.id.equals(id)))
          .write(patch);

  Future<void> updateMood(String id, local.MoodsCompanion patch) =>
      (_db.update(_db.moods)..where((t) => t.id.equals(id))).write(patch);

  // ── Entry usage counts (honest delete confirmations) ──────────

  Future<int> entryCountForCategory(String categoryId) async {
    final count = _db.diaryEntries.id.count();
    final query = _db.selectOnly(_db.diaryEntries)
      ..addColumns([count])
      ..where(_db.diaryEntries.categoryId.equals(categoryId) &
          _db.diaryEntries.deletedAt.isNull());
    final row = await query.getSingle();
    return row.read(count) ?? 0;
  }

  Future<int> entryCountForMood(String moodId) async {
    final count = _db.diaryEntries.id.count();
    final query = _db.selectOnly(_db.diaryEntries)
      ..addColumns([count])
      ..where(_db.diaryEntries.moodId.equals(moodId) &
          _db.diaryEntries.deletedAt.isNull());
    final row = await query.getSingle();
    return row.read(count) ?? 0;
  }

  // ── Seeding helpers (Task 05) ──────────────────────────────────

  /// Re-announces default rows to the sync engine (self-healing).
  Future<void> markDefaultCategoriesPending(String userId) =>
      (_db.update(_db.categories)
            ..where((t) =>
                t.userId.equals(userId) &
                t.isDefault.equals(true) &
                t.deletedAt.isNull()))
          .write(const local.CategoriesCompanion(
        syncStatus: Value(AppConstants.syncStatusPending),
      ));

  Future<void> markDefaultMoodsPending(String userId) =>
      (_db.update(_db.moods)
            ..where((t) =>
                t.userId.equals(userId) &
                t.isDefault.equals(true) &
                t.deletedAt.isNull()))
          .write(const local.MoodsCompanion(
        syncStatus: Value(AppConstants.syncStatusPending),
      ));

  // ── Sync support ──────────────────────────────────────────────

  Future<List<local.Category>> pendingCategories(String userId) =>
      (_db.select(_db.categories)
            ..where((t) =>
                t.userId.equals(userId) &
                t.syncStatus.isIn(const [
                  AppConstants.syncStatusLocal,
                  AppConstants.syncStatusPending,
                ])))
          .get();

  Future<List<local.Mood>> pendingMoods(String userId) =>
      (_db.select(_db.moods)
            ..where((t) =>
                t.userId.equals(userId) &
                t.syncStatus.isIn(const [
                  AppConstants.syncStatusLocal,
                  AppConstants.syncStatusPending,
                ])))
          .get();

  Future<void> markCategoriesSynced(List<String> ids) =>
      (_db.update(_db.categories)..where((t) => t.id.isIn(ids))).write(
        const local.CategoriesCompanion(
          syncStatus: Value(AppConstants.syncStatusSynced),
        ),
      );

  Future<void> markMoodsSynced(List<String> ids) =>
      (_db.update(_db.moods)..where((t) => t.id.isIn(ids))).write(
        const local.MoodsCompanion(
          syncStatus: Value(AppConstants.syncStatusSynced),
        ),
      );
}
