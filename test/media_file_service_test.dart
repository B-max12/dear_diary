import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:flutter_test/flutter_test.dart';

import 'package:dear_diary/core/errors/failures.dart';
import 'package:dear_diary/data/local/files/media_file_service.dart';

Uint8List _jpegBytes({int width = 1200, int height = 900}) {
  final image = img.Image(width: width, height: height);
  img.fill(image, color: img.ColorRgb8(170, 60, 50));
  return img.encodeJpg(image);
}

void main() {
  late Directory dir;
  late MediaFileService service;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('dd_media_svc');
    service = MediaFileService(baseDirResolver: () async => dir);
  });
  tearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  test('savePhoto writes original + thumbnail and returns metadata', () async {
    final saved = await service.savePhoto(mediaId: 'm1', bytes: _jpegBytes());

    expect(saved.mimeType, 'image/jpeg');
    expect(saved.sizeBytes, greaterThan(0));

    final original = MediaFileService.originalFileIn(dir, 'm1');
    final thumb = MediaFileService.thumbnailFileIn(dir, 'm1');
    expect(original.existsSync(), isTrue);
    expect(thumb.existsSync(), isTrue);

    final decodedOriginal = img.decodeImage(original.readAsBytesSync())!;
    expect(
      math.max(decodedOriginal.width, decodedOriginal.height),
      lessThanOrEqualTo(MediaFileService.maxOriginalDimension),
    );

    final decodedThumb = img.decodeImage(thumb.readAsBytesSync())!;
    expect(
      math.max(decodedThumb.width, decodedThumb.height),
      lessThanOrEqualTo(MediaFileService.maxThumbnailDimension),
    );
  });

  test('oversized originals are downscaled to the 2000px maximum', () async {
    await service.savePhoto(
        mediaId: 'big', bytes: _jpegBytes(width: 4000, height: 3000));

    final decoded = img.decodeImage(
      MediaFileService.originalFileIn(dir, 'big').readAsBytesSync(),
    )!;
    expect(math.max(decoded.width, decoded.height), 2000);
  });

  test('small images keep their exact size (no upscaling)', () async {
    await service.savePhoto(
        mediaId: 'small', bytes: _jpegBytes(width: 40, height: 30));

    final decoded = img.decodeImage(
      MediaFileService.originalFileIn(dir, 'small').readAsBytesSync(),
    )!;
    expect(decoded.width, 40);
    expect(decoded.height, 30);
  });

  test('invalid bytes throw a user-friendly failure', () async {
    expect(
      () => service.savePhoto(
        mediaId: 'bad',
        bytes: Uint8List.fromList([1, 2, 3, 4]),
      ),
      throwsA(isA<ValidationFailure>()),
    );
  });

  test('deleteLocalFiles removes both files (and tolerates missing)', () async {
    await service.savePhoto(mediaId: 'm2', bytes: _jpegBytes());
    await service.deleteLocalFiles('m2');

    expect(MediaFileService.originalFileIn(dir, 'm2').existsSync(), isFalse);
    expect(MediaFileService.thumbnailFileIn(dir, 'm2').existsSync(), isFalse);

    // Deleting again must not throw.
    await service.deleteLocalFiles('m2');
  });

  test('audio import preserves the selected supported file extension',
      () async {
    final source = File('${dir.path}/source.mp3')..writeAsBytesSync([1, 2, 3]);
    await service.saveAudioFile(
      mediaId: 'audio',
      sourcePath: source.path,
      extension: 'mp3',
    );
    expect(
        MediaFileService.audioFileIn(dir, 'audio', extension: 'mp3')
            .existsSync(),
        isTrue);
    expect(MediaFileService.extensionFromStoragePath('user/audio.ogg'), 'ogg');
  });
}
