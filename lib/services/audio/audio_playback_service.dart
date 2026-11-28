import 'package:just_audio/just_audio.dart';

/// Contract for audio playback (Task 11): load / play / pause / seek +
/// position & playing streams. Implemented by just_audio; faked in
/// tests. One service instance per playback session (per sheet).
abstract interface class AudioPlaybackService {
  /// Loads a local file. Returns its duration, or null on failure —
  /// callers then fall back to the stored metadata duration.
  Future<Duration?> load(String filePath);

  Future<void> play();

  Future<void> pause();

  Future<void> seek(Duration position);

  Stream<Duration> get positionStream;

  Stream<bool> get playingStream;

  Future<void> dispose();
}

class JustAudioPlaybackService implements AudioPlaybackService {
  JustAudioPlaybackService();

  final AudioPlayer _player = AudioPlayer();

  @override
  Future<Duration?> load(String filePath) async {
    try {
      return await _player.setFilePath(filePath);
    } catch (_) {
      return null; // missing file / decoder error — never crash the sheet
    }
  }

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Stream<Duration> get positionStream => _player.positionStream;

  @override
  Stream<bool> get playingStream => _player.playingStream;

  @override
  Future<void> dispose() => _player.dispose();
}
