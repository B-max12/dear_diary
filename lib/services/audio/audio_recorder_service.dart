import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:record/record.dart';

/// Contract for microphone recording (Task 11).
///
/// Implemented by the `record` package; faked in tests. Keeping this
/// interface means the recorder engine can be swapped without touching
/// controllers or UI.
abstract interface class AudioRecorderService {
  /// False when permission is denied (spec Task 11 edge case).
  Future<bool> hasPermission();

  Future<void> start(String path);

  Future<void> pause();

  Future<void> resume();

  /// Stops and returns the recorded file path (null on failure).
  Future<String?> stop();
}

/// `record` package implementation with dynamic multiplatform encoder
/// negotiation (AAC-LC with automatic WAV fallback for Linux/Android environments).
class RecordPackageRecorderService implements AudioRecorderService {
  RecordPackageRecorderService({AudioRecorder? recorder})
      : _record = recorder ?? AudioRecorder();

  final AudioRecorder _record;

  @override
  Future<bool> hasPermission() async {
    try {
      return await _record.hasPermission();
    } catch (e) {
      debugPrint('[AudioRecorder] hasPermission check failed: $e');
      return false;
    }
  }

  @override
  Future<void> start(String path) async {
    final parent = File(path).parent;
    if (!parent.existsSync()) {
      parent.createSync(recursive: true);
    }

    AudioEncoder encoder = AudioEncoder.aacLc;
    try {
      final aacOk = await _record.isEncoderSupported(AudioEncoder.aacLc);
      if (!aacOk) {
        encoder = AudioEncoder.wav;
      }
    } catch (_) {
      encoder = AudioEncoder.wav;
    }

    try {
      await _record.start(
        RecordConfig(
          encoder: encoder,
          bitRate: encoder == AudioEncoder.aacLc ? 64000 : 128000,
          sampleRate: 44100,
        ),
        path: path,
      );
    } catch (e) {
      debugPrint('[AudioRecorder] Failed to start with $encoder: $e. Retrying with WAV.');
      await _record.start(
        const RecordConfig(
          encoder: AudioEncoder.wav,
          sampleRate: 44100,
        ),
        path: path,
      );
    }
  }

  @override
  Future<void> pause() => _record.pause();

  @override
  Future<void> resume() => _record.resume();

  @override
  Future<String?> stop() => _record.stop();
}
