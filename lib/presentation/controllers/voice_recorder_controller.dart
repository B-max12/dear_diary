import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../services/audio/audio_recorder_service.dart';

enum RecorderState { idle, recording, paused }

/// A finished recording waiting to be persisted by the repository.
class RecordedVoiceNote {
  const RecordedVoiceNote({required this.path, required this.durationSeconds});

  final String path;
  final int durationSeconds;
}

/// Recording session state (spec §25): start / pause / resume / stop /
/// cancel, with a live elapsed timer. Pure state machine over
/// [AudioRecorderService] — fully testable with a fake.
class VoiceRecorderController extends ChangeNotifier {
  VoiceRecorderController({
    required AudioRecorderService service,
    required Future<String> Function() recordingPathResolver,
  })  : _service = service,
        _recordingPathResolver = recordingPathResolver;

  final AudioRecorderService _service;
  final Future<String> Function() _recordingPathResolver;

  RecorderState _state = RecorderState.idle;
  Duration _elapsed = Duration.zero;
  String? _path;
  Timer? _ticker;
  final Stopwatch _watch = Stopwatch();
  bool _disposed = false;

  RecorderState get state => _state;
  Duration get elapsed => _elapsed;
  bool get isActive => _state != RecorderState.idle;

  /// Returns false when permission is denied or the recorder failed
  /// (spec Task 11 edge cases) — callers show a friendly message.
  Future<bool> start() async {
    if (_state != RecorderState.idle) return false;
    if (!await _service.hasPermission()) return false;

    final path = await _recordingPathResolver();
    try {
      await _service.start(path);
    } catch (e, st) {
      debugPrint('[VoiceRecorderController] start failed: $e\n$st');
      return false;
    }

    _path = path;
    _elapsed = Duration.zero;
    _watch
      ..reset()
      ..start();
    _startTicker();
    _state = RecorderState.recording;
    _notify();
    return true;
  }

  Future<void> pause() async {
    if (_state != RecorderState.recording) return;
    try {
      await _service.pause();
    } catch (_) {
      return;
    }
    _watch.stop();
    _ticker?.cancel();
    _ticker = null;
    _elapsed = _watch.elapsed;
    _state = RecorderState.paused;
    _notify();
  }

  Future<void> resume() async {
    if (_state != RecorderState.paused) return;
    try {
      await _service.resume();
    } catch (_) {
      return;
    }
    _watch.start();
    _startTicker();
    _state = RecorderState.recording;
    _notify();
  }

  /// Stops and returns the recording (path + duration ≥ 1s), or null
  /// when nothing was recorded / the recorder failed completely.
  Future<RecordedVoiceNote?> stop() async {
    if (_state == RecorderState.idle) return null;

    String? stoppedPath;
    try {
      stoppedPath = await _service.stop();
    } catch (_) {
      stoppedPath = null;
    }

    final duration = _watch.elapsed;
    final path = stoppedPath ?? _path;
    _reset();

    if (path == null) return null;
    return RecordedVoiceNote(
      path: path,
      durationSeconds: duration.inSeconds < 1 ? 1 : duration.inSeconds,
    );
  }

  /// Discards the recording and deletes the temp file.
  Future<void> cancel() async {
    if (_state == RecorderState.idle) return;
    try {
      await _service.stop();
    } catch (_) {}
    final path = _path;
    _reset();
    if (path != null) {
      try {
        final file = File(path);
        if (file.existsSync()) file.deleteSync();
      } catch (_) {}
    }
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(milliseconds: 200), (_) {
      _elapsed = _watch.elapsed;
      _notify();
    });
  }

  void _reset() {
    _ticker?.cancel();
    _ticker = null;
    _watch
      ..stop()
      ..reset();
    _elapsed = Duration.zero;
    _state = RecorderState.idle;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _ticker?.cancel();
    _watch.stop();
    super.dispose();
  }
}
