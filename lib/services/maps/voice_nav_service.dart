import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

class VoiceNavService {
  VoiceNavService._();
  static final VoiceNavService instance = VoiceNavService._();

  final FlutterTts _tts = FlutterTts();
  bool _initialized = false;
  bool _isMuted = false;
  String? _lastSpokenText;
  DateTime? _lastSpokenTime;

  bool get isMuted => _isMuted;

  void toggleMute() {
    _isMuted = !_isMuted;
    if (_isMuted) {
      _tts.stop();
    }
  }

  Future<void> init() async {
    if (_initialized) return;
    try {
      await _tts.setLanguage('en-US');
      await _tts.setSpeechRate(0.5);
      await _tts.setPitch(1.0);
      await _tts.setVolume(1.0);
      _initialized = true;
    } catch (e) {
      debugPrint('[VoiceNavService] TTS init error: $e');
    }
  }

  Future<void> speak(String text) async {
    if (_isMuted) return;
    final now = DateTime.now();

    // Prevent spamming identical announcements within 6 seconds
    if (_lastSpokenText == text &&
        _lastSpokenTime != null &&
        now.difference(_lastSpokenTime!) < const Duration(seconds: 6)) {
      return;
    }

    await init();
    try {
      _lastSpokenText = text;
      _lastSpokenTime = now;
      await _tts.stop();
      await _tts.speak(text);
    } catch (e) {
      debugPrint('[VoiceNavService] speak error: $e');
    }
  }

  Future<void> stop() async {
    try {
      await _tts.stop();
    } catch (_) {}
  }
}
