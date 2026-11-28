import 'dart:async';

import 'package:dear_diary/services/audio/audio_playback_service.dart';
import 'package:dear_diary/services/audio/audio_recorder_service.dart';

class FakeAudioPlaybackService implements AudioPlaybackService {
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

class FakeAudioRecorderService implements AudioRecorderService {
  bool isRecording = false;

  @override
  Future<bool> hasPermission() async => true;

  @override
  Future<void> start(String path) async {
    isRecording = true;
  }

  @override
  Future<String?> stop() async {
    isRecording = false;
    return 'fake_recorded.m4a';
  }

  @override
  Future<void> pause() async {}

  @override
  Future<void> resume() async {}
}
