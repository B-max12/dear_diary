import 'dart:typed_data';

import '../entities/diary_media.dart';

/// Contract for media: photos (Task 10) and voice notes (Task 11).
///
/// LOCAL-FIRST: files are written to app-private storage and rows to
/// SQLite immediately — everything works offline; cloud upload happens
/// through the SyncEngine.
abstract interface class MediaRepository {
  /// Compresses + stores the photo locally, inserts a pending row
  /// linked to [entryId], schedules sync, and returns the record.
  Future<DiaryMedia> createPhoto({
    required String entryId,
    required Uint8List originalBytes,
    String? caption,
  });

  /// Copies a finished recording (.m4a) into app-private storage,
  /// inserts a pending row linked to [entryId], schedules sync.
  Future<DiaryMedia> createAudio({
    required String entryId,
    required String sourcePath,
    required int durationSeconds,
    String fileExtension = 'm4a',
    String mimeType = 'audio/mp4',
  });

  /// Copies a video file (.mp4, .mov, etc.) into app-private storage,
  /// inserts a pending row linked to [entryId], schedules sync.
  Future<DiaryMedia> createVideo({
    required String entryId,
    required String sourcePath,
    String fileExtension = 'mp4',
    String mimeType = 'video/mp4',
    int? durationSeconds,
    String? caption,
  });

  /// Copies an attached document (.pdf, .docx, .xlsx, .txt, etc.) into app-private storage,
  /// inserts a pending row linked to [entryId], schedules sync.
  Future<DiaryMedia> createDocument({
    required String entryId,
    required String sourcePath,
    required String fileName,
    String fileExtension = 'pdf',
    String mimeType = 'application/pdf',
    String? caption,
  });

  Future<DiaryMedia?> getById(String id);

  /// Live record for embed blocks / viewers (null when deleted/missing).
  Stream<DiaryMedia?> watchById(String id);

  Future<List<DiaryMedia>> getByEntry(String entryId);

  /// All photos (album), newest first, deleted excluded.
  Stream<List<DiaryMedia>> watchPhotos();

  /// All voice notes (library), newest first, deleted excluded.
  Stream<List<DiaryMedia>> watchAudios();

  /// All videos (library), newest first, deleted excluded.
  Stream<List<DiaryMedia>> watchVideos();

  /// All inline documents, newest first, deleted excluded.
  Stream<List<DiaryMedia>> watchDocuments();

  Future<void> setCaption(String id, String caption);

  /// Soft-deletes the row and removes the local files.
  Future<void> delete(String id);

  Future<void> sync();
}
