import 'dart:io';
import 'dart:typed_data';

import 'package:dear_diary/core/utils/video_metadata_util.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('VideoMetadataUtil extracts duration from synthetic MP4 mvhd atom', () async {
    final tempDir = await Directory.systemTemp.createTemp('video_test');
    final testFile = File('${tempDir.path}/test.mp4');

    final bytes = BytesBuilder();
    // dummy ftyp box
    bytes.add([
      0x00, 0x00, 0x00, 0x14, 0x66, 0x74, 0x79, 0x70,
      0x69, 0x73, 0x6F, 0x6D, 0x00, 0x00, 0x02, 0x00,
      0x69, 0x73, 0x6F, 0x6D
    ]);
    // mvhd atom
    bytes.add([
      0x6D, 0x76, 0x68, 0x64, // 'mvhd'
      0x00, // version 0
      0x00, 0x00, 0x00, // flags
      0x00, 0x00, 0x00, 0x00, // creation time
      0x00, 0x00, 0x00, 0x00, // modification time
      0x00, 0x00, 0x03, 0xE8, // timescale = 1000
      0x00, 0x00, 0x13, 0x88, // duration = 5000 (5 seconds)
      0x00, 0x01, 0x00, 0x00, // rate
      0x01, 0x00, // volume
      0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
    ]);
    await testFile.writeAsBytes(bytes.toBytes());

    final duration = await VideoMetadataUtil.parseDurationSeconds(testFile);
    expect(duration, equals(5));

    await tempDir.delete(recursive: true);
  });
}
