import 'dart:io';
import 'dart:typed_data';

/// Utility to inspect local video files (pure Dart, zero dependencies).
/// Reads the ISO Base Media File Format (MP4 / MOV / M4V) atom tree
/// to extract exact duration without transcoding or heavy decoders.
abstract final class VideoMetadataUtil {
  /// Reads the duration in seconds from an MP4/MOV file.
  /// Returns null if the file cannot be read or is not an MP4/MOV container.
  static Future<int?> parseDurationSeconds(File file) async {
    try {
      if (!await file.exists()) return null;
      final length = await file.length();
      if (length < 32) return null;

      // 1. Read first 4MB (most MP4s have `moov` at the start)
      final headLength = length > 4 * 1024 * 1024 ? 4 * 1024 * 1024 : length;
      final raf = await file.open(mode: FileMode.read);
      final headBytes = await raf.read(headLength);
      await raf.close();

      final headDuration = _findMvhdDuration(headBytes);
      if (headDuration != null && headDuration > 0) return headDuration;

      // 2. Read tail 2MB (in case `moov` atom is at the end of the file)
      if (length > headLength) {
        final tailRaf = await file.open(mode: FileMode.read);
        final tailStart = length > 2 * 1024 * 1024 ? length - 2 * 1024 * 1024 : 0;
        await tailRaf.setPosition(tailStart);
        final tailBytes = await tailRaf.read(length - tailStart);
        await tailRaf.close();

        final tailDuration = _findMvhdDuration(tailBytes);
        if (tailDuration != null && tailDuration > 0) return tailDuration;
      }
    } catch (_) {
      // Fall back gracefully
    }
    return null;
  }

  /// Parses `mvhd` atom in raw bytes:
  /// Bytes 0..3: 'mvhd' (0x6D, 0x76, 0x68, 0x64)
  /// Byte 4: version (0 or 1)
  /// Bytes 5..7: flags
  /// If version == 0:
  ///   Bytes 8..11: creation time
  ///   Bytes 12..15: modification time
  ///   Bytes 16..19: timescale (uint32 big-endian)
  ///   Bytes 20..23: duration (uint32 big-endian)
  /// If version == 1:
  ///   Bytes 8..15: creation time (uint64)
  ///   Bytes 16..23: modification time (uint64)
  ///   Bytes 24..27: timescale (uint32 big-endian)
  ///   Bytes 28..35: duration (uint64 big-endian)
  static int? _findMvhdDuration(Uint8List bytes) {
    if (bytes.length < 40) return null;

    for (int i = 0; i <= bytes.length - 40; i++) {
      if (bytes[i] == 0x6D &&
          bytes[i + 1] == 0x76 &&
          bytes[i + 2] == 0x68 &&
          bytes[i + 3] == 0x64) {
        final byteData = ByteData.sublistView(bytes, i + 4);
        final version = byteData.getUint8(0);

        if (version == 0) {
          final timescale = byteData.getUint32(12, Endian.big);
          final duration = byteData.getUint32(16, Endian.big);
          if (timescale > 0) {
            final secs = (duration / timescale).round();
            return secs > 0 ? secs : 1;
          }
        } else if (version == 1) {
          final timescale = byteData.getUint32(20, Endian.big);
          final duration = byteData.getUint64(24, Endian.big);
          if (timescale > 0) {
            final secs = (duration / timescale).round();
            return secs > 0 ? secs : 1;
          }
        }
      }
    }
    return null;
  }
}
