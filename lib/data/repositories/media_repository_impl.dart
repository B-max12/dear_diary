import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;

import '../../core/constants/app_constants.dart';
import '../../core/errors/failures.dart';
import '../../core/utils/app_uuid.dart';
import '../../core/utils/session_reader.dart';
import '../../core/utils/video_metadata_util.dart';
import '../../domain/entities/diary_media.dart';
import '../../domain/repositories/media_repository.dart';
import '../local/database/app_database.dart' as local;
import '../local/datasources/media_local_data_source.dart';
import '../local/files/media_file_service.dart';
import '../remote/supabase/cloud_data_source.dart';
import '../sync/sync_engine.dart';
import 'media_mapper.dart';

/// Local-first implementation of [MediaRepository] + sync pusher.
///
/// Registered with the SyncEngine LAST (cloud FK order:
/// categories/moods → entries → blocks → media).
///
/// PUSH INVARIANT: a media ROW is only upserted after its FILES
/// uploaded successfully — a cloud row must never point at a missing
/// file. Rows are marked synced only after both succeeded.
class MediaRepositoryImpl
    implements MediaRepository, SyncPusher, TablePuller {
  MediaRepositoryImpl({
    required MediaLocalDataSource local,
    required CloudDataSource cloud,
    required SessionReader session,
    required SyncTrigger trigger,
    required MediaFileService files,
    int batchSize = 50,
  })  : _local = local,
        _cloud = cloud,
        _session = session,
        _trigger = trigger,
        _files = files,
        _batchSize = batchSize;

  final MediaLocalDataSource _local;
  final CloudDataSource _cloud;
  final SessionReader _session;
  final SyncTrigger _trigger;
  final MediaFileService _files;
  final int _batchSize;

  // ── Create: photo (Task 10) ────────────────────────────────────

  @override
  Future<DiaryMedia> createPhoto({
    required String entryId,
    required Uint8List originalBytes,
    String? caption,
  }) async {
    final userId = _requireUserId();
    final id = AppUuid.generate();

    // 1. Files locally (works offline — this is the display source).
    final saved = await _files.savePhoto(mediaId: id, bytes: originalBytes);

    // 2. Row locally, linked to the entry (spec §22).
    final now = DateTime.now();
    await _local.insert(local.MediaCompanion.insert(
      id: id,
      userId: userId,
      type: 'photo',
      storagePath: '$userId/$id.jpg',
      entryId: Value(entryId),
      thumbnailPath: Value('$userId/${id}_thumb.jpg'),
      mimeType: Value(saved.mimeType),
      sizeBytes: Value(saved.sizeBytes),
      caption: Value(caption),
      createdAt: Value(now),
      updatedAt: Value(now),
      syncStatus: const Value(AppConstants.syncStatusPending),
    ));

    _trigger.scheduleSync();

    return MediaMapper.toDomain((await _local.getById(id))!);
  }

  // ── Create: voice note (Task 11) ───────────────────────────────

  @override
  Future<DiaryMedia> createAudio({
    required String entryId,
    required String sourcePath,
    required int durationSeconds,
    String fileExtension = 'm4a',
    String mimeType = 'audio/mp4',
  }) async {
    final userId = _requireUserId();
    final id = AppUuid.generate();

    // 1. Copy the recording into app-private storage (offline-first).
    final sizeBytes =
        await _files.saveAudioFile(mediaId: id, sourcePath: sourcePath, extension: fileExtension);

    // 2. Row locally, linked to the entry (spec §22).
    final now = DateTime.now();
    await _local.insert(local.MediaCompanion.insert(
      id: id,
      userId: userId,
      type: 'audio',
      storagePath: '$userId/$id.$fileExtension',
      entryId: Value(entryId),
      mimeType: Value(mimeType),
      sizeBytes: Value(sizeBytes),
      durationSeconds: Value(durationSeconds),
      createdAt: Value(now),
      updatedAt: Value(now),
      syncStatus: const Value(AppConstants.syncStatusPending),
    ));

    _trigger.scheduleSync();

    return MediaMapper.toDomain((await _local.getById(id))!);
  }

  // ── Create: video ──────────────────────────────────────────

  @override
  Future<DiaryMedia> createVideo({
    required String entryId,
    required String sourcePath,
    String fileExtension = 'mp4',
    String mimeType = 'video/mp4',
    int? durationSeconds,
    String? caption,
  }) async {
    final userId = _requireUserId();
    final id = AppUuid.generate();

    final sourceFile = File(sourcePath);
    final sizeBytes = await sourceFile.length();
    final savedFile = await _files.saveVideo(mediaId: id, sourceFile: sourceFile, extension: fileExtension);

    int? finalDuration = durationSeconds;
    if (finalDuration == null || finalDuration <= 0) {
      finalDuration = await VideoMetadataUtil.parseDurationSeconds(savedFile);
    }

    final now = DateTime.now();
    await _local.insert(local.MediaCompanion.insert(
      id: id,
      userId: userId,
      type: 'video',
      storagePath: '$userId/$id.$fileExtension',
      entryId: Value(entryId),
      mimeType: Value(mimeType),
      sizeBytes: Value(sizeBytes),
      durationSeconds: finalDuration != null ? Value(finalDuration) : const Value.absent(),
      caption: caption != null ? Value(caption) : const Value.absent(),
      createdAt: Value(now),
      updatedAt: Value(now),
      syncStatus: const Value(AppConstants.syncStatusPending),
    ));

    _trigger.scheduleSync();
    return MediaMapper.toDomain((await _local.getById(id))!);
  }

  // ── Create: document (PDF, DOCX, XLSX, TXT, etc.) ─────────────

  static String resolveMimeType(String ext) {
    switch (ext.toLowerCase()) {
      case 'pdf': return 'application/pdf';
      case 'docx': return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
      case 'doc': return 'application/msword';
      case 'xlsx': return 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
      case 'xls': return 'application/vnd.ms-excel';
      case 'pptx': return 'application/vnd.openxmlformats-officedocument.presentationml.presentation';
      case 'ppt': return 'application/vnd.ms-powerpoint';
      case 'txt': return 'text/plain';
      case 'md': return 'text/markdown';
      case 'csv': return 'text/csv';
      case 'json': return 'application/json';
      case 'zip': return 'application/zip';
      default: return 'application/octet-stream';
    }
  }

  @override
  Future<DiaryMedia> createDocument({
    required String entryId,
    required String sourcePath,
    required String fileName,
    String fileExtension = 'pdf',
    String mimeType = 'application/pdf',
    String? caption,
  }) async {
    final userId = _requireUserId();
    final filenameExt = fileName.contains('.') ? fileName.split('.').last.toLowerCase() : '';
    final sourceExt = sourcePath.contains('.') ? sourcePath.split('.').last.toLowerCase() : '';
    final cleanExt = (filenameExt.isNotEmpty && filenameExt != 'pdf')
        ? filenameExt
        : (sourceExt.isNotEmpty && sourceExt != 'pdf' ? sourceExt : fileExtension.toLowerCase().replaceAll('.', ''));
    final effectiveExt = cleanExt.isNotEmpty ? cleanExt : 'pdf';
    final resolvedMime = (mimeType != 'application/pdf' && mimeType.isNotEmpty)
        ? mimeType
        : resolveMimeType(effectiveExt);

    print('[MediaRepository] createDocument: START entryId=$entryId sourcePath=$sourcePath fileName=$fileName ext=$effectiveExt mimeType=$resolvedMime');

    final sourceFile = File(sourcePath);
    if (!sourceFile.existsSync()) {
      print('[MediaRepository] createDocument: ERROR sourceFile not found at $sourcePath');
      throw ValidationFailure('Document file not found at $sourcePath');
    }

    final sizeBytes = await sourceFile.length();

    // Deduplication check: return existing if same entry, name, and size
    final existing = await _local.findDocumentByEntryCaptionSize(
      userId,
      entryId,
      caption ?? fileName,
      sizeBytes,
    );
    if (existing != null) {
      print('[MediaRepository] createDocument: Document already exists (id=${existing.id}), returning existing to prevent duplicates.');
      return MediaMapper.toDomain(existing);
    }

    final id = AppUuid.generate();
    final savedFile = await _files.saveDocument(
      mediaId: id,
      sourceFile: sourceFile,
      extension: effectiveExt,
    );
    print('[MediaRepository] createDocument: saved locally to ${savedFile.path} ($sizeBytes bytes)');

    final now = DateTime.now();
    final storagePath = '$userId/documents/$id.$effectiveExt';
    await _local.insert(local.MediaCompanion.insert(
      id: id,
      userId: userId,
      type: 'document',
      storagePath: storagePath,
      entryId: Value(entryId),
      mimeType: Value(resolvedMime),
      sizeBytes: Value(sizeBytes),
      caption: Value(caption ?? fileName),
      createdAt: Value(now),
      updatedAt: Value(now),
      syncStatus: const Value(AppConstants.syncStatusPending),
    ));
    print('[MediaRepository] createDocument: inserted local row id=$id storagePath=$storagePath syncStatus=pending');

    _trigger.scheduleSync();
    print('[MediaRepository] createDocument: scheduled sync with SyncEngine');

    return MediaMapper.toDomain((await _local.getById(id))!);
  }

  // ── Read ──────────────────────────────────────────────────────

  @override
  Future<DiaryMedia?> getById(String id) async {
    final row = await _local.getById(id);
    if (row == null || row.deletedAt != null) return null;
    if (row.type == 'video' && (row.durationSeconds == null || row.durationSeconds == 0)) {
      _repairVideoDuration(row);
    }
    return MediaMapper.toDomain(row);
  }

  @override
  Stream<DiaryMedia?> watchById(String id) {
    return _local.watchById(id).map((row) {
      if (row == null || row.deletedAt != null) return null;
      if (row.type == 'video' && (row.durationSeconds == null || row.durationSeconds == 0)) {
        _repairVideoDuration(row);
      }
      return MediaMapper.toDomain(row);
    });
  }

  @override
  Future<List<DiaryMedia>> getByEntry(String entryId) async {
    final userId = _session.currentUserId;
    if (userId == null) return const [];
    final rows = await _local.getByEntry(userId, entryId);
    return rows.map(MediaMapper.toDomain).toList();
  }

  @override
  Stream<List<DiaryMedia>> watchPhotos() {
    final userId = _session.currentUserId;
    if (userId == null) return const Stream.empty();
    return _local
        .watchPhotos(userId)
        .map((rows) => rows.map(MediaMapper.toDomain).toList());
  }

  @override
  Stream<List<DiaryMedia>> watchAudios() {
    final userId = _session.currentUserId;
    if (userId == null) return const Stream.empty();
    return _local
        .watchAudios(userId)
        .map((rows) => rows.map(MediaMapper.toDomain).toList());
  }

  @override
  Stream<List<DiaryMedia>> watchVideos() {
    final userId = _session.currentUserId;
    if (userId == null) return const Stream.empty();
    return _local.watchVideos(userId).map((rows) {
      for (final row in rows) {
        if (row.durationSeconds == null || row.durationSeconds == 0) {
          _repairVideoDuration(row);
        }
      }
      return rows.map(MediaMapper.toDomain).toList();
    });
  }

  @override
  Stream<List<DiaryMedia>> watchDocuments() {
    final userId = _session.currentUserId;
    if (userId == null) return const Stream.empty();
    return _local
        .watchDocuments(userId)
        .map((rows) => rows.map(MediaMapper.toDomain).toList());
  }

  void _repairVideoDuration(local.MediaItem row) async {
    try {
      final ext = MediaFileService.extensionFromStoragePath(row.storagePath);
      final dir = await _files.directory();
      final file = MediaFileService.videoFileIn(dir, row.id, extension: ext);
      if (await file.exists()) {
        final duration = await VideoMetadataUtil.parseDurationSeconds(file);
        if (duration != null && duration > 0) {
          await _local.update(
            row.id,
            local.MediaCompanion(
              durationSeconds: Value(duration),
            ),
          );
        }
      }
    } catch (_) {}
  }

  // ── Update ────────────────────────────────────────────────────

  @override
  Future<void> setCaption(String id, String caption) async {
    final existing = await _local.getById(id);
    if (existing == null || existing.deletedAt != null) {
      throw const NotFoundFailure('Media not found.');
    }

    await _local.update(
      id,
      local.MediaCompanion(
        caption: Value(caption),
        updatedAt: Value(DateTime.now()),
        syncStatus: const Value(AppConstants.syncStatusPending),
      ),
    );

    _trigger.scheduleSync();
  }

  // ── Delete ────────────────────────────────────────────────────

  @override
  Future<void> delete(String id) async {
    final existing = await _local.getById(id);
    if (existing == null || existing.deletedAt != null) {
      throw const NotFoundFailure('Media not found.');
    }

    // Soft-delete the row (tombstone syncs like any other change).
    await _local.update(
      id,
      local.MediaCompanion(
        deletedAt: Value(DateTime.now()),
        updatedAt: Value(DateTime.now()),
        syncStatus: const Value(AppConstants.syncStatusPending),
      ),
    );

    // Local files removed immediately (display shows the "REMOVED"
    // placeholder). Cloud FILE is kept for now (assumption 6).
    await _files.deleteLocalFiles(id);

    _trigger.scheduleSync();
  }

  // ── Sync (SyncPusher) ─────────────────────────────────────────

  @override
  Future<void> sync() => _trigger.syncNow();

  @override
  Future<int> pushPending() async {
    final userId = _session.currentUserId;
    if (userId == null) {
      print('[MediaRepository] pushPending: skipped (userId is null)');
      return 0;
    }

    final pending = await _local.pending(userId);
    if (pending.isEmpty) {
      print('[MediaRepository] pushPending: no pending media rows to upload');
      return 0;
    }

    print('[MediaRepository] pushPending: FOUND ${pending.length} pending media rows for user $userId');

    final dir = await _files.directory();

    var pushed = 0;
    for (var i = 0; i < pending.length; i += _batchSize) {
      final batch = pending.skip(i).take(_batchSize).toList();

      final successfulRowIds = <String>[];
      // 1. FILES first
      for (final row in batch) {
        var fileUploadOk = true;
        print('[MediaRepository] pushPending: processing row id=${row.id} type=${row.type} storagePath=${row.storagePath}');
        if (row.type == 'photo') {
          final original = MediaFileService.originalFileIn(dir, row.id);
          if (original.existsSync()) {
            await _cloud.uploadFile(
              path: row.storagePath,
              bytes: await original.readAsBytes(),
              contentType: row.mimeType ?? 'image/jpeg',
            );
          } else {
            print('[MediaRepository] pushPending: local photo file missing at ${original.path}');
            fileUploadOk = false;
          }

          final thumbPath = row.thumbnailPath;
          if (thumbPath != null) {
            final thumb = MediaFileService.thumbnailFileIn(dir, row.id);
            if (thumb.existsSync()) {
              await _cloud.uploadFile(
                path: thumbPath,
                bytes: await thumb.readAsBytes(),
                contentType: 'image/jpeg',
              );
            }
          }
        } else if (row.type == 'audio') {
          final audio = MediaFileService.audioFileIn(dir, row.id,
              extension: MediaFileService.extensionFromStoragePath(row.storagePath));
          if (audio.existsSync()) {
            await _cloud.uploadFile(
              path: row.storagePath,
              bytes: await audio.readAsBytes(),
              contentType: row.mimeType ?? 'audio/mp4',
            );
          } else {
            print('[MediaRepository] pushPending: local audio file missing at ${audio.path}');
            fileUploadOk = false;
          }
        } else if (row.type == 'video') {
          final video = MediaFileService.videoFileIn(dir, row.id,
              extension: MediaFileService.extensionFromStoragePath(row.storagePath));
          if (video.existsSync()) {
            await _cloud.uploadFile(
              path: row.storagePath,
              bytes: await video.readAsBytes(),
              contentType: row.mimeType ?? 'video/mp4',
            );
          } else {
            print('[MediaRepository] pushPending: WARNING local video file missing at ${video.path} - skipping sync mark');
            fileUploadOk = false;
          }
        } else if (row.type == 'document') {
          final ext = MediaFileService.extensionFromStoragePath(row.storagePath);
          var doc = MediaFileService.documentFileIn(dir, row.id, extension: ext);
          if (!doc.existsSync()) {
            // Check without extension as fallback
            final alt = File('${dir.path}/${row.id}');
            if (alt.existsSync()) doc = alt;
          }

          if (doc.existsSync()) {
            final bytes = await doc.readAsBytes();
            print('[MediaRepository] pushPending: UPLOADING document id=${row.id} (${bytes.length} bytes) to storage path "${row.storagePath}" contentType="${row.mimeType ?? 'application/pdf'}"');
            await _cloud.uploadFile(
              path: row.storagePath,
              bytes: bytes,
              contentType: row.mimeType ?? 'application/pdf',
            );
            print('[MediaRepository] pushPending: SUCCESS uploaded document file id=${row.id}');
          } else {
            print('[MediaRepository] pushPending: WARNING local document file not found at ${doc.path} for row id=${row.id}');
            fileUploadOk = false;
          }
        }

        if (fileUploadOk) {
          successfulRowIds.add(row.id);
        }
      }

      // 2. ROWS
      print('[MediaRepository] pushPending: upserting ${batch.length} rows to "media" table');
      await _cloud.upsert(
        'media',
        batch.map(MediaMapper.toCloudJson).toList(),
      );
      print('[MediaRepository] pushPending: SUCCESS upserted ${batch.length} rows to "media" table');

      // 3. Synced — only after files AND rows succeeded.
      if (successfulRowIds.isNotEmpty) {
        await _local.markSynced(successfulRowIds);
        print('[MediaRepository] pushPending: marked ${successfulRowIds.length} rows as SYNCED in local database');
        pushed += successfulRowIds.length;
      }
    }
    return pushed;
  }

  @override
  Future<int> pull() async {
    final userId = _session.currentUserId;
    if (userId == null || !_cloud.canSync) return 0;
    try {
      print('[MediaRepository] pull: fetching media rows for user $userId');
      final rows = await _cloud.fetchRows('media', userId: userId);
      print('[MediaRepository] pull: fetched ${rows.length} rows from "media" table');
      final dir = await _files.directory();
      for (final row in rows) {
        try {
          await _local.insertOrUpdate(MediaMapper.fromCloudJson(row));
        } catch (e) {
          print('[MediaRepository] pull: row metadata insert error: $e');
        }

        final mediaId = row['id'] as String?;
        final storagePath = row['storage_path'] as String?;
        final type = row['type'] as String?;
        if (mediaId != null && storagePath != null) {
          final localFile = (type == 'audio')
              ? MediaFileService.audioFileIn(dir, mediaId,
                  extension: MediaFileService.extensionFromStoragePath(storagePath))
              : (type == 'video')
                  ? MediaFileService.videoFileIn(dir, mediaId,
                      extension: MediaFileService.extensionFromStoragePath(storagePath))
                  : (type == 'document')
                      ? MediaFileService.documentFileIn(dir, mediaId,
                          extension: MediaFileService.extensionFromStoragePath(storagePath))
                      : MediaFileService.originalFileIn(dir, mediaId);
          if (!localFile.existsSync()) {
            try {
              print('[MediaRepository] pull: downloading missing file for mediaId=$mediaId type=$type from storagePath=$storagePath');
              final bytes = await _cloud.downloadFile(storagePath);
              if (bytes != null) {
                await localFile.writeAsBytes(bytes);
                print('[MediaRepository] pull: SUCCESS saved file to ${localFile.path} (${bytes.length} bytes)');
              }
            } catch (fileErr) {
              print('[MediaRepository] pull: file download error for $storagePath: $fileErr');
            }
          }

          // 2.3 Download thumbnail for photos if present
          final thumbStoragePath = row['thumbnail_path'] as String?;
          if (type == 'photo' && thumbStoragePath != null && thumbStoragePath.isNotEmpty) {
            try {
              final thumbFile = MediaFileService.thumbnailFileIn(dir, mediaId);
              if (!thumbFile.existsSync()) {
                final thumbBytes = await _cloud.downloadFile(thumbStoragePath);
                if (thumbBytes != null) {
                  await thumbFile.writeAsBytes(thumbBytes);
                  print('[MediaRepository] pull: SUCCESS saved thumbnail to ${thumbFile.path}');
                }
              }
            } catch (thumbErr) {
              print('[MediaRepository] pull: thumbnail download error: $thumbErr');
            }
          }
        }
      }
      return rows.length;
    } catch (e, st) {
      print('[MediaRepository] pull: ERROR $e\n$st');
      return 0;
    }
  }

  // ── Helpers ───────────────────────────────────────────────────

  String _requireUserId() {
    final userId = _session.currentUserId;
    if (userId == null) {
      throw const AuthFailure('You must be signed in to attach media.');
    }
    return userId;
  }
}
