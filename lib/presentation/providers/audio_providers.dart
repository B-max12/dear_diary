import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:path_provider/path_provider.dart';

import '../../domain/entities/diary_media.dart';
import '../../services/audio/audio_playback_service.dart';
import '../../services/audio/audio_recorder_service.dart';
import '../controllers/voice_recorder_controller.dart';
import 'media_providers.dart';
import 'session_provider.dart';

/// Microphone recorder (record package behind an interface).
final Provider<AudioRecorderService> audioRecorderServiceProvider =
    Provider<AudioRecorderService>((ref) => RecordPackageRecorderService());

/// Unique temp path per recording (getTemporaryDirectory).
final Provider<Future<String> Function()> recordingPathResolverProvider =
    Provider<Future<String> Function()>((ref) {
  return () async {
    final tmp = await getTemporaryDirectory();
    if (!tmp.existsSync()) {
      await tmp.create(recursive: true);
    }
    final stamp = DateTime.now().microsecondsSinceEpoch;
    return '${tmp.path}/dd_voice_note_$stamp.m4a';
  };
});

/// App-scoped recording session (idle / recording / paused + timer).
final ChangeNotifierProvider<VoiceRecorderController>
    voiceRecorderControllerProvider =
    ChangeNotifierProvider<VoiceRecorderController>((ref) {
  final controller = VoiceRecorderController(
    service: ref.watch(audioRecorderServiceProvider),
    recordingPathResolver: ref.watch(recordingPathResolverProvider),
  );
  ref.onDispose(controller.dispose);
  return controller;
});

/// Factory for playback service instances (one per sheet).
final Provider<AudioPlaybackService Function()>
    audioPlaybackServiceFactoryProvider =
    Provider<AudioPlaybackService Function()>(
  (ref) => JustAudioPlaybackService.new,
);

/// All voice notes (library), newest first.
final audiosProvider = StreamProvider.autoDispose<List<DiaryMedia>>((ref) {
  ref.watch(sessionProvider); // re-subscribe on login/logout
  return ref.watch(mediaRepositoryProvider).watchAudios();
});
