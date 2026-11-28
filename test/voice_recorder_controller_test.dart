import 'package:flutter_test/flutter_test.dart';

import 'package:dear_diary/presentation/controllers/voice_recorder_controller.dart';
import 'package:dear_diary/services/audio/audio_recorder_service.dart';

class _FakeRecorderService implements AudioRecorderService {
  bool permission = true;
  bool fails = false;
  String? currentPath;
  bool isRecording = false;
  bool isPaused = false;

  @override
  Future<bool> hasPermission() async => permission;

  @override
  Future<void> start(String path) async {
    if (fails) throw Exception('Recorder error');
    currentPath = path;
    isRecording = true;
    isPaused = false;
  }

  @override
  Future<void> pause() async {
    isPaused = true;
  }

  @override
  Future<void> resume() async {
    isPaused = false;
  }

  @override
  Future<String?> stop() async {
    if (fails) throw Exception('Stop failed');
    final p = currentPath;
    currentPath = null;
    isRecording = false;
    isPaused = false;
    return p;
  }
}

void main() {
  test('start sets state to recording and updates elapsed timer', () async {
    final fake = _FakeRecorderService();
    final controller = VoiceRecorderController(
      service: fake,
      recordingPathResolver: () async => '/tmp/test_rec.m4a',
    );
    addTearDown(controller.dispose);

    expect(controller.state, RecorderState.idle);

    final started = await controller.start();
    expect(started, isTrue);
    expect(controller.state, RecorderState.recording);
    expect(controller.isActive, isTrue);

    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(controller.elapsed.inMilliseconds, greaterThan(0));

    await controller.pause();
    expect(controller.state, RecorderState.paused);

    await controller.resume();
    expect(controller.state, RecorderState.recording);

    final note = await controller.stop();
    expect(note, isNotNull);
    expect(note!.path, '/tmp/test_rec.m4a');
    expect(note.durationSeconds, greaterThanOrEqualTo(1));
    expect(controller.state, RecorderState.idle);
  });

  test('permission denied fails gracefully and remains idle', () async {
    final fake = _FakeRecorderService()..permission = false;
    final controller = VoiceRecorderController(
      service: fake,
      recordingPathResolver: () async => '/tmp/test_rec.m4a',
    );
    addTearDown(controller.dispose);

    final started = await controller.start();
    expect(started, isFalse);
    expect(controller.state, RecorderState.idle);
  });

  test('cancel discards active recording', () async {
    final fake = _FakeRecorderService();
    final controller = VoiceRecorderController(
      service: fake,
      recordingPathResolver: () async => '/tmp/test_rec.m4a',
    );
    addTearDown(controller.dispose);

    await controller.start();
    await controller.cancel();
    expect(controller.state, RecorderState.idle);
  });
}
