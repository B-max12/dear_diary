import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

/// Offline audio player for the Gratitude Jar drop sequence and paper unroll.
///
/// Configures `just_audio` so playback never steals audio focus or interrupts
/// diary background music / ambient soundscapes, and degrades silently if
/// platform audio is unavailable so saving always remains 100% functional.
class GratitudeJarAudioController {
  GratitudeJarAudioController({bool enabled = true}) : _enabled = enabled;

  static const String dropSequenceAsset = 'assets/gratitude_jar/drop_sequence.wav';
  static const String paperUnrollAsset = 'assets/gratitude_jar/paper_unroll.wav';

  AudioPlayer? _dropPlayer;
  AudioPlayer? _unrollPlayer;
  bool _enabled;
  bool _preloaded = false;
  bool _disposed = false;

  bool get isEnabled => _enabled;

  void setEnabled(bool enabled) {
    _enabled = enabled;
    if (!enabled) {
      stop();
    }
  }

  AudioPlayer _createNonInterruptingPlayer() {
    return AudioPlayer(
      handleInterruptions: false,
      androidApplyAudioAttributes: false,
      handleAudioSessionActivation: false,
    );
  }

  /// Preloads both local WAV assets offline without throwing on unsupported
  /// hosts (such as headless widget test runners).
  Future<void> preload() async {
    if (_preloaded || _disposed) return;
    _preloaded = true;
    try {
      final drop = _createNonInterruptingPlayer();
      final unroll = _createNonInterruptingPlayer();
      await drop.setAsset(dropSequenceAsset);
      await unroll.setAsset(paperUnrollAsset);
      if (_disposed) {
        await drop.dispose();
        await unroll.dispose();
        return;
      }
      _dropPlayer = drop;
      _unrollPlayer = unroll;
    } catch (e) {
      debugPrint('GratitudeJarAudioController preload skipped: $e');
      await _dropPlayer?.dispose();
      await _unrollPlayer?.dispose();
      _dropPlayer = null;
      _unrollPlayer = null;
    }
  }

  /// Starts `drop_sequence.wav` at motion time `0 ms` (no extra delay; final
  /// 500 ms are its built-in decay tail).
  Future<void> playDropSequence() async {
    if (!_enabled || _disposed) return;
    try {
      await preload();
      final player = _dropPlayer;
      if (player == null || _disposed || !_enabled) return;
      await _unrollPlayer?.stop();
      await player.seek(Duration.zero);
      await player.play();
    } catch (_) {
      // Never allow audio issues to interrupt animation or saving.
    }
  }

  /// Plays the optional `paper_unroll.wav` cue when an existing scroll opens.
  Future<void> playPaperUnroll() async {
    if (!_enabled || _disposed) return;
    try {
      await preload();
      final player = _unrollPlayer;
      if (player == null || _disposed || !_enabled) return;
      await _dropPlayer?.stop();
      await player.seek(Duration.zero);
      await player.play();
    } catch (_) {}
  }

  /// Immediately stops all playing Gratitude Jar cues (on mute, skip, lock, or
  /// backgrounding).
  Future<void> stop() async {
    try {
      await _dropPlayer?.stop();
    } catch (_) {}
    try {
      await _unrollPlayer?.stop();
    } catch (_) {}
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    final d = _dropPlayer;
    final u = _unrollPlayer;
    _dropPlayer = null;
    _unrollPlayer = null;
    try {
      await d?.dispose();
    } catch (_) {}
    try {
      await u?.dispose();
    } catch (_) {}
  }
}
