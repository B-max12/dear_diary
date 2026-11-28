import 'package:drift/drift.dart';

import '../../../core/constants/app_constants.dart';
import '../database/app_database.dart' as local;

/// Drift data source for the media table.
class MediaLocalDataSource {
  MediaLocalDataSource(this._db);

  final local.AppDatabase _db;

  Future<void> insert(local.MediaCompanion row) =>
      _db.into(_db.media).insert(row);

  Future<local.MediaItem?> getById(String id) =>
      (_db.select(_db.media)..where((t) => t.id.equals(id)))
          .getSingleOrNull();

  Stream<local.MediaItem?> watchById(String id) =>
      (_db.select(_db.media)..where((t) => t.id.equals(id)))
          .watchSingleOrNull();

  Future<List<local.MediaItem>> getByEntry(
    String userId,
    String entryId,
  ) =>
      (_db.select(_db.media)
            ..where((t) =>
                t.userId.equals(userId) &
                t.entryId.equals(entryId) &
                t.deletedAt.isNull())
            ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
          .get();

  Stream<List<local.MediaItem>> watchPhotos(String userId) =>
      _watchByType(userId, 'photo');

  Stream<List<local.MediaItem>> watchAudios(String userId) =>
      _watchByType(userId, 'audio');

  Stream<List<local.MediaItem>> watchVideos(String userId) =>
      _watchByType(userId, 'video');

  Stream<List<local.MediaItem>> watchDocuments(String userId) =>
      _watchByType(userId, 'document');

  Stream<List<local.MediaItem>> _watchByType(String userId, String type) =>
      (_db.select(_db.media)
            ..where((t) =>
                t.userId.equals(userId) &
                t.type.equals(type) &
                t.deletedAt.isNull())
            ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
          .watch();

  Future<void> update(String id, local.MediaCompanion patch) =>
      (_db.update(_db.media)..where((t) => t.id.equals(id))).write(patch);

  Future<void> insertOrUpdate(local.MediaCompanion row) =>
      _db.into(_db.media).insertOnConflictUpdate(row);

  Future<local.MediaItem?> findDocumentByEntryCaptionSize(
    String userId,
    String entryId,
    String caption,
    int sizeBytes,
  ) =>
      (_db.select(_db.media)
            ..where((t) =>
                t.userId.equals(userId) &
                t.entryId.equals(entryId) &
                t.type.equals('document') &
                t.caption.equals(caption) &
                t.sizeBytes.equals(sizeBytes) &
                t.deletedAt.isNull()))
          .getSingleOrNull();

  Future<List<local.MediaItem>> pending(String userId) =>
      (_db.select(_db.media)
            ..where((t) =>
                t.userId.equals(userId) &
                t.syncStatus.isIn(const [
                  AppConstants.syncStatusLocal,
                  AppConstants.syncStatusPending,
                ]))
            ..orderBy([(t) => OrderingTerm.asc(t.updatedAt)]))
          .get();

  Future<void> markSynced(List<String> ids) =>
      (_db.update(_db.media)..where((t) => t.id.isIn(ids))).write(
        const local.MediaCompanion(
          syncStatus: Value(AppConstants.syncStatusSynced),
        ),
      );

  /// Non-deleted media of [type] created within [from]–[to] (inclusive;
  /// [to] extends to its end of day; null = unbounded).
  Future<int> countByType(
    String userId,
    String type,
    DateTime? from,
    DateTime? to,
  ) async {
    final media = _db.media;
    final countExpr = media.id.count();

    var condition = media.userId.equals(userId) &
        media.type.equals(type) &
        media.deletedAt.isNull();
    if (from != null) {
      condition =
          condition & media.createdAt.isBiggerOrEqualValue(from);
    }
    if (to != null) {
      final endOfDay = DateTime(to.year, to.month, to.day, 23, 59, 59, 999);
      condition =
          condition & media.createdAt.isSmallerOrEqualValue(endOfDay);
    }

    final query = _db.selectOnly(media)
      ..addColumns([countExpr])
      ..where(condition);
    final row = await query.getSingle();
    return row.read(countExpr) ?? 0;
  }
}

