import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../services/audio/audio_playback_service.dart';

enum VoiceNotePlayerState { loading, ready, playing, paused, error }

/// Playback session state for ONE voice note: load / play / pause /
/// seek over [AudioPlaybackService] — fully testable with a fake.
class VoiceNotePlayerController extends ChangeNotifier {
  VoiceNotePlayerController({
    required AudioPlaybackService service,
    required String filePath,
    required Duration fallbackDuration,
  })  : _service = service,
        _filePath = filePath,
        _duration = fallbackDuration {
    _init();
  }

  final AudioPlaybackService _service;
  final String _filePath;

  VoiceNotePlayerState _state = VoiceNotePlayerState.loading;
  Duration _position = Duration.zero;
  Duration _duration;
  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<bool>? _playingSub;
  bool _disposed = false;

  VoiceNotePlayerState get state => _state;
  Duration get position => _position;

  /// Authoritative for display: metadata duration until (and unless)
  /// the loaded file reports its real duration.
  Duration get duration => _duration;

  Future<void> _init() async {
    _playingSub = _service.playingStream.listen((playing) {
      if (_disposed) return;
      if (playing) {
        _state = VoiceNotePlayerState.playing;
      } else if (_state == VoiceNotePlayerState.playing) {
        _state = VoiceNotePlayerState.paused;
      }
      _notify();
    });

    Duration? loaded;
    try {
      loaded = await _service.load(_filePath);
    } catch (_) {
      loaded = null;
    }
    if (_disposed) return;

    if (loaded != null && loaded > Duration.zero) {
      _duration = loaded;
    }
    // else: keep the metadata (fallback) duration.

    _positionSub = _service.positionStream.listen((position) {
      if (_disposed) return;
      _position = position;
      _notify();
    });

    _state = VoiceNotePlayerState.ready;
    _notify();
  }

  Future<void> toggle() async {
    switch (_state) {
      case VoiceNotePlayerState.playing:
        try {
          await _service.pause();
        } catch (_) {}
      case VoiceNotePlayerState.ready:
      case VoiceNotePlayerState.paused:
        try {
          await _service.play();
        } catch (_) {
          _state = VoiceNotePlayerState.error;
          _notify();
        }
      case VoiceNotePlayerState.loading:
      case VoiceNotePlayerState.error:
        break;
    }
  }

  Future<void> seekTo(Duration position) async {
    _position = position;
    _notify();
    try {
      await _service.seek(position);
    } catch (_) {}
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _positionSub?.cancel();
    _playingSub?.cancel();
    unawaited(_service.dispose());
    super.dispose();
  }
}
