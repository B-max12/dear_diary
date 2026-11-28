import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:flutter_test/flutter_test.dart';

import 'package:dear_diary/data/local/files/media_file_service.dart';
import 'package:dear_diary/data/sync/sync_engine.dart';
import 'package:dear_diary/presentation/widgets/document_embed.dart';

import 'helpers/diary_sync_harness.dart';

Uint8List _jpegBytes() {
  final image = img.Image(width: 40, height: 30);
  img.fill(image, color: img.ColorRgb8(90, 120, 170));
  return img.encodeJpg(image);
}

void main() {
  test('createPhoto offline: files saved locally, row pending & linked',
      () async {
    await withHarness(online: false, (h) async {
      final entry = await h.repository.create(entryDate: DateTime(2026, 8, 24));
      final media = await h.mediaRepository.createPhoto(
        entryId: entry.id,
        originalBytes: _jpegBytes(),
      );

      expect(media.entryId, entry.id);
      expect(media.type, 'photo');
      expect(media.mimeType, 'image/jpeg');
      expect(media.sizeBytes, greaterThan(0));
      expect(media.storagePath, 'user-1/${media.id}.jpg');

      final row = await h.db.select(h.db.media).getSingle();
      expect(row.syncStatus, 'pending');

      expect(
        MediaFileService.originalFileIn(h.mediaDirectory, media.id)
            .existsSync(),
        isTrue,
      );
      expect(
        MediaFileService.thumbnailFileIn(h.mediaDirectory, media.id)
            .existsSync(),
        isTrue,
      );

      expect(h.cloud.rowsOf('media'), isEmpty);
      expect(h.cloud.files, isEmpty);
    });
  });

  test('sync uploads files BEFORE the media row; entry row first (FK)',
      () async {
    await withHarness((h) async {
      final entry = await h.repository.create(entryDate: DateTime(2026, 8, 24));
      final media = await h.mediaRepository.createPhoto(
        entryId: entry.id,
        originalBytes: _jpegBytes(),
      );
      await h.engine.syncNow();

      expect(h.cloud.fileBytesOf(media.storagePath), isNotNull);
      expect(h.cloud.fileBytesOf(media.thumbnailPath!), isNotNull);
      expect(h.cloud.rowOf('media', media.id), isNotNull);

      final uploadIdx = h.cloud.callLog.indexOf('upload:${media.storagePath}');
      final mediaIdx = h.cloud.callLog.indexOf('upsert:media');
      final entryIdx = h.cloud.callLog.indexOf('upsert:diary_entries');

      expect(uploadIdx, greaterThanOrEqualTo(0));
      expect(mediaIdx, greaterThan(uploadIdx)); // files before row
      expect(entryIdx, greaterThanOrEqualTo(0));
      expect(mediaIdx, greaterThan(entryIdx)); // entry before media (FK)

      final row = await h.db.select(h.db.media).getSingle();
      expect(row.syncStatus, 'synced');

      // Duplicate prevention.
      await h.engine.syncNow();
      expect(h.cloud.callsFor('media'), 1);
      expect(h.cloud.files, hasLength(2));
    });
  });

  test('failed file upload keeps the row pending; retry succeeds', () async {
    await withHarness((h) async {
      // The engine intentionally retries after an error. Under a parallel
      // suite the retry may have begun before this assertion runs, so verify
      // the observable error transition instead of sampling a transient
      // current state. This still proves the failure is surfaced to the UI.
      final states = <SyncState>[];
      final errorObserved = Completer<void>();
      final subscription = h.engine.stateStream.listen((state) {
        states.add(state);
        if (state == SyncState.error && !errorObserved.isCompleted) {
          errorObserved.complete();
        }
      });
      addTearDown(subscription.cancel);
      h.cloud.failNextUploads(1);

      final entry = await h.repository.create(entryDate: DateTime(2026, 8, 24));
      final media = await h.mediaRepository.createPhoto(
        entryId: entry.id,
        originalBytes: _jpegBytes(),
      );
      await errorObserved.future.timeout(const Duration(seconds: 2));

      expect(states, contains(SyncState.error));
      expect(h.cloud.rowOf('media', media.id), isNull);
      expect(h.cloud.files, isEmpty);

      await Future<void>.delayed(const Duration(milliseconds: 800));
      await h.settle();

      expect(h.engine.state, SyncState.synced);
      expect(h.cloud.rowOf('media', media.id), isNotNull);
      expect(h.cloud.fileBytesOf(media.storagePath), isNotNull);
    });
  });

  test('setCaption updates the row and re-syncs', () async {
    await withHarness((h) async {
      final entry = await h.repository.create(entryDate: DateTime(2026, 8, 24));
      final media = await h.mediaRepository
          .createPhoto(entryId: entry.id, originalBytes: _jpegBytes());
      await h.engine.syncNow();

      await h.mediaRepository.setCaption(media.id, 'Sunset at the lake');
      await h.engine.syncNow();

      expect(
        h.cloud.rowOf('media', media.id)!['caption'],
        'Sunset at the lake',
      );
    });
  });

  test('delete soft-deletes, removes local files, syncs the tombstone',
      () async {
    await withHarness((h) async {
      final entry = await h.repository.create(entryDate: DateTime(2026, 8, 24));
      final media = await h.mediaRepository
          .createPhoto(entryId: entry.id, originalBytes: _jpegBytes());
      await h.engine.syncNow();

      await h.mediaRepository.delete(media.id);

      expect(await h.mediaRepository.getById(media.id), isNull);
      expect(
        MediaFileService.originalFileIn(h.mediaDirectory, media.id)
            .existsSync(),
        isFalse,
      );

      await h.engine.syncNow();

      final cloudRow = h.cloud.rowOf('media', media.id)!;
      expect(cloudRow['deleted_at'], isNotNull);
      // Cloud FILE kept for now (assumption 4).
      expect(h.cloud.fileBytesOf(media.storagePath), isNotNull);
    });
  });

  test('watchPhotos emits photos and drops deleted ones', () async {
    await withHarness(online: false, (h) async {
      final entry = await h.repository.create(entryDate: DateTime(2026, 8, 24));
      final first = await h.mediaRepository
          .createPhoto(entryId: entry.id, originalBytes: _jpegBytes());
      final second = await h.mediaRepository
          .createPhoto(entryId: entry.id, originalBytes: _jpegBytes());

      final emitted = <List<dynamic>>[];
      final sub = h.mediaRepository.watchPhotos().listen(emitted.add);
      await h.settle();
      expect(emitted.last, hasLength(2));

      await h.mediaRepository.delete(first.id);
      await h.settle();

      expect(emitted.last, hasLength(1));
      expect(emitted.last.single.id, second.id);
      await sub.cancel();
    });
  });

  test('createDocument offline: file saved locally, row pending & type document', () async {
    await withHarness(online: false, (h) async {
      final entry = await h.repository.create(entryDate: DateTime(2026, 8, 24));
      final tempDoc = File('${h.mediaDirectory.path}/temp_source.docx');
      await tempDoc.writeAsString('Test document content');

      final media = await h.mediaRepository.createDocument(
        entryId: entry.id,
        sourcePath: tempDoc.path,
        fileName: 'Offer of employment.docx',
        fileExtension: 'docx',
        mimeType: 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      );

      expect(media.entryId, entry.id);
      expect(media.type, 'document');
      expect(media.storagePath, 'user-1/documents/${media.id}.docx');
      expect(media.caption, 'Offer of employment.docx');

      final row = await h.db.select(h.db.media).getSingle();
      expect(row.syncStatus, 'pending');
      expect(row.type, 'document');

      final savedDoc = MediaFileService.documentFileIn(h.mediaDirectory, media.id, extension: 'docx');
      expect(savedDoc.existsSync(), isTrue);
      expect(await savedDoc.readAsString(), 'Test document content');

      expect(h.cloud.rowsOf('media'), isEmpty);
      expect(h.cloud.files, isEmpty);
    });
  });

  test('sync uploads document file to Supabase Storage before media row', () async {
    await withHarness((h) async {
      final entry = await h.repository.create(entryDate: DateTime(2026, 8, 24));
      final tempDoc = File('${h.mediaDirectory.path}/temp_source.pdf');
      await tempDoc.writeAsString('%PDF-1.4 test document');

      final media = await h.mediaRepository.createDocument(
        entryId: entry.id,
        sourcePath: tempDoc.path,
        fileName: 'Resume.pdf',
        fileExtension: 'pdf',
        mimeType: 'application/pdf',
      );

      await h.engine.syncNow();

      expect(h.cloud.fileBytesOf(media.storagePath), isNotNull);
      expect(h.cloud.rowOf('media', media.id), isNotNull);
      expect(h.cloud.rowOf('media', media.id)!['type'], 'document');

      final uploadIdx = h.cloud.callLog.indexOf('upload:${media.storagePath}');
      final mediaIdx = h.cloud.callLog.indexOf('upsert:media');
      final entryIdx = h.cloud.callLog.indexOf('upsert:diary_entries');

      expect(uploadIdx, greaterThanOrEqualTo(0));
      expect(mediaIdx, greaterThan(uploadIdx)); // file uploaded before row upsert
      expect(entryIdx, greaterThanOrEqualTo(0));
      expect(mediaIdx, greaterThan(entryIdx)); // entry row before media row (FK)

      final row = await h.db.select(h.db.media).getSingle();
      expect(row.syncStatus, 'synced');
    });
  });

  test('DearDocEmbed roundtrip handles storagePath, mediaId, localPath, and legacy blocks', () {
    // 1. New format with storagePath and mediaId
    final embed = DearDocEmbed(
      filePath: 'user-1/documents/doc123.pdf',
      fileName: 'Doc.pdf',
      fileExtension: 'pdf',
      fileSizeBytes: 1024,
      mediaId: 'doc123',
      storagePath: 'user-1/documents/doc123.pdf',
      localPath: '/data/user/0/documents/doc123.pdf',
    );
    final deserialized = DearDocEmbed.fromData(embed.data);
    expect(deserialized.fileName, 'Doc.pdf');
    expect(deserialized.fileExtension, 'pdf');
    expect(deserialized.fileSizeBytes, 1024);
    expect(deserialized.mediaId, 'doc123');
    expect(deserialized.storagePath, 'user-1/documents/doc123.pdf');
    expect(deserialized.localPath, '/data/user/0/documents/doc123.pdf');

    // 2. Legacy format with only path, name, ext, size
    const legacyJson = '{"path":"/data/user/0/com.yourname.deardiary/app_flutter/documents/test.docx","name":"test.docx","ext":"docx","size":138265}';
    final legacyEmbed = DearDocEmbed.fromData(legacyJson);
    expect(legacyEmbed.fileName, 'test.docx');
    expect(legacyEmbed.filePath, '/data/user/0/com.yourname.deardiary/app_flutter/documents/test.docx');
    expect(legacyEmbed.fileExtension, 'docx');
    expect(legacyEmbed.fileSizeBytes, 138265);
    expect(legacyEmbed.mediaId, isNull);
    expect(legacyEmbed.storagePath, isNull);
  });
}
