import 'package:drift/drift.dart';

import '../../../core/constants/app_constants.dart';
import '../database/app_database.dart' as local;

/// Drift data source for private_letters.
class PrivateLetterLocalDataSource {
  PrivateLetterLocalDataSource(this._db);

  final local.AppDatabase _db;

  Future<void> insert(local.PrivateLettersCompanion row) =>
      _db.into(_db.privateLetters).insert(row);

  Future<local.PrivateLetter?> getById(String id) =>
      (_db.select(_db.privateLetters)..where((t) => t.id.equals(id)))
          .getSingleOrNull();

  Future<local.PrivateLetter?> getActiveById(String id) =>
      (_db.select(_db.privateLetters)
            ..where((t) => t.id.equals(id) & t.deletedAt.isNull()))
          .getSingleOrNull();

  Stream<List<local.PrivateLetter>> watchAll(String userId) =>
      (_db.select(_db.privateLetters)
            ..where(
                (t) => t.userId.equals(userId) & t.deletedAt.isNull())
            ..orderBy([
              (t) => OrderingTerm.desc(t.letterDate),
              (t) => OrderingTerm.desc(t.createdAt),
            ]))
          .watch();

  Future<void> update(String id, local.PrivateLettersCompanion patch) =>
      (_db.update(_db.privateLetters)..where((t) => t.id.equals(id)))
          .write(patch);

  /// HARD delete — the row is gone forever.
  Future<void> hardDelete(String id) =>
      (_db.delete(_db.privateLetters)..where((t) => t.id.equals(id)))
          .go();

  Future<List<local.PrivateLetter>> pending(String userId) =>
      (_db.select(_db.privateLetters)
            ..where((t) =>
                t.userId.equals(userId) &
                t.syncStatus.isIn(const [
                  AppConstants.syncStatusLocal,
                  AppConstants.syncStatusPending,
                ]))
            ..orderBy([(t) => OrderingTerm.asc(t.updatedAt)]))
          .get();

  Future<void> markSynced(List<String> ids) =>
      (_db.update(_db.privateLetters)..where((t) => t.id.isIn(ids)))
          .write(
        const local.PrivateLettersCompanion(
          syncStatus: Value(AppConstants.syncStatusSynced),
        ),
      );
}
