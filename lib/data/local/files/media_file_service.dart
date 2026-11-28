import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import '../../../core/errors/failures.dart';
import '../../../domain/entities/diary_media.dart';

/// Result of persisting a photo locally.
class SavedPhoto {
  const SavedPhoto({required this.sizeBytes, required this.mimeType});

  final int sizeBytes;
  final String mimeType;
}

/// Local media file storage (offline-first, spec §101):
///   {mediaDir}/{mediaId}.jpg        → compressed original (≤2000px)
///   {mediaDir}/{mediaId}_thumb.jpg  → thumbnail (≤400px)
///   {mediaDir}/{mediaId}.m4a        → voice note (Task 11)
///
/// Cloud copies live in the private Supabase "media" bucket — uploaded
/// by the sync engine. The LOCAL files are the display/playback source
/// (works with zero internet).
class MediaFileService {
  MediaFileService({required Future<Directory> Function() baseDirResolver})
      : _baseDirResolver = baseDirResolver;

  final Future<Directory> Function() _baseDirResolver;
  Directory? _cachedDir;

  static const int maxOriginalDimension = 2000;
  static const int maxThumbnailDimension = 400;

  Future<Directory> directory() async {
    final cached = _cachedDir;
    if (cached != null) return cached;
    final dir = await _baseDirResolver();
    if (!dir.existsSync()) dir.createSync(recursive: true);
    _cachedDir = dir;
    return dir;
  }

  static File originalFileIn(Directory dir, String mediaId) =>
      File('${dir.path}/$mediaId.jpg');

  static File thumbnailFileIn(Directory dir, String mediaId) =>
      File('${dir.path}/${mediaId}_thumb.jpg');

  static File audioFileIn(Directory dir, String mediaId, {String extension = 'm4a'}) =>
      File('${dir.path}/$mediaId.$extension');

  static String extensionFromStoragePath(String storagePath) {
    final filename = storagePath.split('/').last;
    final dot = filename.lastIndexOf('.');
    return dot < 0 ? 'm4a' : filename.substring(dot + 1).toLowerCase();
  }

  Future<File> originalFileOf(String mediaId) async =>
      originalFileIn(await directory(), mediaId);

  Future<File> thumbnailFileOf(String mediaId) async =>
      thumbnailFileIn(await directory(), mediaId);

  Future<File> audioFileOf(String mediaId) async =>
      audioFileIn(await directory(), mediaId);

  static File videoFileIn(Directory dir, String mediaId, {String extension = 'mp4'}) =>
      File('${dir.path}/$mediaId.$extension');

  Future<File> videoFileOf(String mediaId, {String extension = 'mp4'}) async =>
      videoFileIn(await directory(), mediaId, extension: extension);

  static File documentFileIn(Directory dir, String mediaId, {String extension = 'pdf'}) =>
      File('${dir.path}/$mediaId.$extension');

  Future<File> documentFileOf(String mediaId, {String extension = 'pdf'}) async =>
      documentFileIn(await directory(), mediaId, extension: extension);

  /// Resolves the local file for a media record (photo .jpg / audio .m4a / video .mp4 / document etc.).
  static File mediaFileIn(Directory dir, DiaryMedia media) {
    if (media.isAudio) {
      return audioFileIn(dir, media.id,
          extension: extensionFromStoragePath(media.storagePath));
    }
    if (media.isVideo) {
      return videoFileIn(dir, media.id,
          extension: extensionFromStoragePath(media.storagePath));
    }
    if (media.isDocument) {
      return documentFileIn(dir, media.id,
          extension: extensionFromStoragePath(media.storagePath));
    }
    return originalFileIn(dir, media.id);
  }

  Future<File> saveVideo({
    required String mediaId,
    required File sourceFile,
    String extension = 'mp4',
  }) async {
    final dir = await directory();
    final dest = videoFileIn(dir, mediaId, extension: extension);
    return await sourceFile.copy(dest.path);
  }

  Future<File> saveDocument({
    required String mediaId,
    required File sourceFile,
    String extension = 'pdf',
  }) async {
    final dir = await directory();
    final dest = documentFileIn(dir, mediaId, extension: extension);
    return await sourceFile.copy(dest.path);
  }

  // ── Photos (Task 10) ──────────────────────────────────────────

  /// Decodes [bytes], downscales oversized originals, writes the
  /// original JPEG + thumbnail, and returns metadata. Pure Dart —
  /// no platform channels (works everywhere, incl. tests).
  Future<SavedPhoto> savePhoto({
    required String mediaId,
    required Uint8List bytes,
  }) async {
    img.Image? decoded;
    try {
      decoded = img.decodeImage(bytes);
    } catch (_) {
      decoded = null;
    }
    if (decoded == null) {
      throw const ValidationFailure('That image format is not supported.');
    }

    final dir = await directory();

    // Original (compressed, never upscaled).
    var original = decoded;
    final maxOriginal = math.max(original.width, original.height);
    if (maxOriginal > maxOriginalDimension) {
      final ratio = maxOriginalDimension / maxOriginal;
      original = img.copyResize(
        original,
        width: (original.width * ratio).round(),
        height: (original.height * ratio).round(),
      );
    }
    final originalBytes = img.encodeJpg(original, quality: 85);
    originalFileIn(dir, mediaId).writeAsBytesSync(originalBytes);

    // Thumbnail.
    var thumb = decoded;
    final maxThumb = math.max(thumb.width, thumb.height);
    if (maxThumb > maxThumbnailDimension) {
      final ratio = maxThumbnailDimension / maxThumb;
      thumb = img.copyResize(
        thumb,
        width: (thumb.width * ratio).round(),
        height: (thumb.height * ratio).round(),
      );
    }
    final thumbBytes = img.encodeJpg(thumb, quality: 80);
    thumbnailFileIn(dir, mediaId).writeAsBytesSync(thumbBytes);

    return SavedPhoto(sizeBytes: originalBytes.length, mimeType: 'image/jpeg');
  }

  // ── Audio (Task 11) ───────────────────────────────────────────

  /// Copies a finished recording into app-private storage and returns
  /// its size in bytes.
  Future<int> saveAudioFile({
    required String mediaId,
    required String sourcePath,
    String extension = 'm4a',
  }) async {
    final source = File(sourcePath);
    if (!source.existsSync()) {
      throw const ValidationFailure('Recording file not found.');
    }
    final dir = await directory();
    final dest = audioFileIn(dir, mediaId, extension: extension);
    source.copySync(dest.path);
    return dest.lengthSync();
  }

  // ── Cleanup ───────────────────────────────────────────────────

  Future<void> deleteLocalFiles(String mediaId) async {
    final dir = await directory();
    final candidates = [
      originalFileIn(dir, mediaId),
      thumbnailFileIn(dir, mediaId),
      audioFileIn(dir, mediaId),
    ];
    for (final file in candidates) {
      if (file.existsSync()) {
        try { file.deleteSync(); } catch (_) {}
      }
    }
    // Also clean any other audio extension (mp3, wav, ogg, etc.)
    try {
      final matches = dir.listSync().whereType<File>().where(
            (f) => f.uri.pathSegments.last.startsWith('$mediaId.'),
          );
      for (final file in matches) {
        if (file.existsSync()) {
          try { file.deleteSync(); } catch (_) {}
        }
      }
    } catch (_) {}
  }
}
