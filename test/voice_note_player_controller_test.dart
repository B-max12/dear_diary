import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:dear_diary/presentation/controllers/voice_note_player_controller.dart';
import 'package:dear_diary/services/audio/audio_playback_service.dart';

class _FakePlaybackService implements AudioPlaybackService {
  final StreamController<Duration> _posController =
      StreamController<Duration>.broadcast();
  final StreamController<bool> _playController =
      StreamController<bool>.broadcast();

  bool isPlaying = false;
  Duration currentPos = Duration.zero;

  @override
  Future<Duration?> load(String filePath) async {
    return const Duration(seconds: 45);
  }

  @override
  Future<void> play() async {
    isPlaying = true;
    _playController.add(true);
  }

  @override
  Future<void> pause() async {
    isPlaying = false;
    _playController.add(false);
  }

  @override
  Future<void> seek(Duration position) async {
    currentPos = position;
    _posController.add(position);
  }

  @override
  Stream<Duration> get positionStream => _posController.stream;

  @override
  Stream<bool> get playingStream => _playController.stream;

  @override
  Future<void> dispose() async {
    await _posController.close();
    await _playController.close();
  }
}

void main() {
  test('initializes and plays/pauses/seeks audio', () async {
    final fake = _FakePlaybackService();
    final controller = VoiceNotePlayerController(
      service: fake,
      filePath: '/tmp/test.m4a',
      fallbackDuration: const Duration(seconds: 30),
    );
    addTearDown(controller.dispose);

    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(controller.state, VoiceNotePlayerState.ready);
    expect(controller.duration, const Duration(seconds: 45));

    await controller.toggle();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(controller.state, VoiceNotePlayerState.playing);

    await controller.seekTo(const Duration(seconds: 15));
    expect(controller.position, const Duration(seconds: 15));

    await controller.toggle();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(controller.state, VoiceNotePlayerState.paused);
  });
}
