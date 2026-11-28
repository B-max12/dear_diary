import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../data/local/datasources/media_local_data_source.dart';
import '../../data/local/files/media_file_service.dart';
import '../../data/repositories/media_repository_impl.dart';
import '../../domain/entities/diary_media.dart';
import '../../domain/repositories/media_repository.dart';
import 'app_providers.dart';
import 'diary_providers.dart';
import 'session_provider.dart';
import 'sync_providers.dart';

/// Media directory: {app documents}/media. Tests override this.
final FutureProvider<Directory> mediaDirectoryProvider =
    FutureProvider<Directory>((ref) async {
  final docs = await getApplicationDocumentsDirectory();
  final dir = Directory('${docs.path}/media');
  if (!dir.existsSync()) dir.createSync(recursive: true);
  return dir;
});

/// Media repository — registered with the sync engine LAST
/// (cloud FK order: lookups → entries → blocks → media; and media
/// rows upload only after their files — see MediaRepositoryImpl).
final Provider<MediaRepository> mediaRepositoryProvider =
    Provider<MediaRepository>((ref) {
  final engine = ref.watch(syncEngineProvider);
  ref.watch(entryBlockRepositoryProvider); // ordering guarantee

  final repository = MediaRepositoryImpl(
    local: MediaLocalDataSource(ref.watch(appDatabaseProvider)),
    cloud: ref.watch(cloudDataSourceProvider),
    session: ref.watch(sessionReaderProvider),
    trigger: engine,
    files: MediaFileService(
      baseDirResolver: () => ref.read(mediaDirectoryProvider.future),
    ),
  );

  engine.register(repository);
  return repository;
});

/// All photos (album), newest first.
final photosProvider = StreamProvider.autoDispose<List<DiaryMedia>>((ref) {
  ref.watch(sessionProvider); // re-subscribe on login/logout
  return ref.watch(mediaRepositoryProvider).watchPhotos();
});

/// One media record (embed blocks, viewer).
final mediaByIdProvider =
    StreamProvider.autoDispose.family<DiaryMedia?, String>((ref, id) {
  return ref.watch(mediaRepositoryProvider).watchById(id);
});

/// Local thumbnail file for a media id (null when missing).
final mediaThumbFileProvider =
    FutureProvider.autoDispose.family<File?, String>((ref, mediaId) async {
  final dir = await ref.watch(mediaDirectoryProvider.future);
  final file = MediaFileService.thumbnailFileIn(dir, mediaId);
  return file.existsSync() ? file : null;
});

/// Local original file for a media id (null when missing).
final mediaOriginalFileProvider =
    FutureProvider.autoDispose.family<File?, String>((ref, mediaId) async {
  final dir = await ref.watch(mediaDirectoryProvider.future);
  final media = await ref.watch(mediaRepositoryProvider).getById(mediaId);
  if (media == null) {
    final fallback = MediaFileService.originalFileIn(dir, mediaId);
    return fallback.existsSync() ? fallback : null;
  }
  final file = MediaFileService.mediaFileIn(dir, media);
  return file.existsSync() ? file : null;
});

/// Local audio file for a media id (null when missing).
final mediaAudioFileProvider =
    FutureProvider.autoDispose.family<File?, String>((ref, mediaId) async {
  final dir = await ref.watch(mediaDirectoryProvider.future);
  final media = await ref.watch(mediaRepositoryProvider).getById(mediaId);
  final file = MediaFileService.audioFileIn(
    dir,
    mediaId,
    extension: media == null
        ? 'm4a'
        : MediaFileService.extensionFromStoragePath(media.storagePath),
  );
  return file.existsSync() ? file : null;
});

/// All videos (library), newest first.
final videosProvider = StreamProvider.autoDispose<List<DiaryMedia>>((ref) {
  ref.watch(sessionProvider); // re-subscribe on login/logout
  return ref.watch(mediaRepositoryProvider).watchVideos();
});

/// Local video file for a media id (null when missing).
final mediaVideoFileProvider =
    FutureProvider.autoDispose.family<File?, String>((ref, mediaId) async {
  final dir = await ref.watch(mediaDirectoryProvider.future);
  final media = await ref.watch(mediaRepositoryProvider).getById(mediaId);
  final file = MediaFileService.videoFileIn(
    dir,
    mediaId,
    extension: media == null
        ? 'mp4'
        : MediaFileService.extensionFromStoragePath(media.storagePath),
  );
  return file.existsSync() ? file : null;
});

/// All documents (library), newest first.
final documentsProvider = StreamProvider.autoDispose<List<DiaryMedia>>((ref) {
  ref.watch(sessionProvider);
  return ref.watch(mediaRepositoryProvider).watchDocuments();
});

/// Local document file for a media id (null when missing).
final mediaDocumentFileProvider =
    FutureProvider.autoDispose.family<File?, String>((ref, mediaId) async {
  final dir = await ref.watch(mediaDirectoryProvider.future);
  final media = await ref.watch(mediaRepositoryProvider).getById(mediaId);
  final file = MediaFileService.documentFileIn(
    dir,
    mediaId,
    extension: media == null
        ? 'pdf'
        : MediaFileService.extensionFromStoragePath(media.storagePath),
  );
  return file.existsSync() ? file : null;
});
