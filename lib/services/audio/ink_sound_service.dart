import 'dart:async';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ──────────────────────────────────────────────────────────────────────────────
//  INK SOUND SERVICE — Reactive Pen Scratching & Ink Dip Sounds
//
//  Provides ambient pen sounds that react to typing cadence:
//    • Slow typing (>400ms gap)  → slow pen scratch loop
//    • Fast typing (<150ms gap)  → fast pen scratch loop
//    • Pause (>2s gap)           → ink dip + silence
//    • All sounds gated behind user preference toggle
// ──────────────────────────────────────────────────────────────────────────────

/// Manages reactive pen scratching and ink-dip audio during writing sessions.
class InkSoundService {
  InkSoundService._();
  static final InkSoundService instance = InkSoundService._();

  static const String _prefKey = 'dear_diary_ink_sound_enabled';
  static const double _defaultVolume = 0.15;

  AudioPlayer? _slowScratchPlayer;
  AudioPlayer? _fastScratchPlayer;
  AudioPlayer? _inkDipPlayer;
  AudioPlayer? _pageTurnPlayer;

  bool _initialized = false;
  bool _enabled = false;
  double _volume = _defaultVolume;

  DateTime? _lastKeystroke;
  Timer? _pauseTimer;
  _InkSoundState _currentState = _InkSoundState.silent;

  bool get isEnabled => _enabled;
  double get volume => _volume;

  /// Initialize audio players and load preference.
  Future<void> init() async {
    if (_initialized) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      _enabled = prefs.getBool(_prefKey) ?? false;

      _slowScratchPlayer = AudioPlayer();
      _fastScratchPlayer = AudioPlayer();
      _inkDipPlayer = AudioPlayer();
      _pageTurnPlayer = AudioPlayer();

      // Set volumes
      await _slowScratchPlayer?.setVolume(_volume);
      await _fastScratchPlayer?.setVolume(_volume + 0.05);
      await _inkDipPlayer?.setVolume(_volume + 0.08);
      await _pageTurnPlayer?.setVolume(_volume + 0.05);

      _initialized = true;
    } catch (_) {
      // Audio init may fail on some platforms — degrade gracefully
      _initialized = false;
    }
  }

  /// Toggle ink sounds on/off and persist the preference.
  Future<void> toggle() async {
    _enabled = !_enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefKey, _enabled);

    if (!_enabled) {
      await stopAll();
    }
  }

  /// Set enabled state directly.
  Future<void> setEnabled(bool enabled) async {
    _enabled = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefKey, _enabled);
    if (!_enabled) await stopAll();
  }

  /// Update volume (0.0 to 1.0).
  Future<void> setVolume(double vol) async {
    _volume = vol.clamp(0.0, 1.0);
    await _slowScratchPlayer?.setVolume(_volume);
    await _fastScratchPlayer?.setVolume(_volume + 0.05);
    await _inkDipPlayer?.setVolume(_volume + 0.08);
    await _pageTurnPlayer?.setVolume(_volume + 0.05);
  }

  /// Call this on every keystroke in the editor.
  /// Analyzes typing cadence and transitions between sound states.
  void onKeystroke() {
    if (!_enabled || !_initialized) return;

    final now = DateTime.now();
    final gap = _lastKeystroke != null
        ? now.difference(_lastKeystroke!).inMilliseconds
        : 1000;
    _lastKeystroke = now;

    // Cancel existing pause timer
    _pauseTimer?.cancel();

    if (gap < 150) {
      // Fast typing
      _transitionTo(_InkSoundState.fastScratch);
    } else if (gap < 400) {
      // Normal/slow typing
      _transitionTo(_InkSoundState.slowScratch);
    } else {
      // Coming back from a pause
      _transitionTo(_InkSoundState.slowScratch);
    }

    // Set pause timer — if no keystroke for 2s, play ink dip
    _pauseTimer = Timer(const Duration(seconds: 2), () {
      _transitionTo(_InkSoundState.inkDip);
    });
  }

  /// Transition between sound states with crossfading.
  void _transitionTo(_InkSoundState newState) {
    if (newState == _currentState) return;
    _currentState = newState;

    switch (newState) {
      case _InkSoundState.silent:
        _fadeOutAll();

      case _InkSoundState.slowScratch:
        _playSlowScratch();

      case _InkSoundState.fastScratch:
        _playFastScratch();

      case _InkSoundState.inkDip:
        _playInkDip();
    }
  }

  Future<void> _playSlowScratch() async {
    try {
      await _fastScratchPlayer?.pause();
      if (_slowScratchPlayer?.playing != true) {
        await _slowScratchPlayer?.setAsset('assets/sounds/pen_scratch_slow.mp3');
        await _slowScratchPlayer?.setLoopMode(LoopMode.one);
        await _slowScratchPlayer?.play();
      }
    } catch (_) {}
  }

  Future<void> _playFastScratch() async {
    try {
      await _slowScratchPlayer?.pause();
      if (_fastScratchPlayer?.playing != true) {
        await _fastScratchPlayer?.setAsset('assets/sounds/pen_scratch_fast.mp3');
        await _fastScratchPlayer?.setLoopMode(LoopMode.one);
        await _fastScratchPlayer?.play();
      }
    } catch (_) {}
  }

  Future<void> _playInkDip() async {
    try {
      await _slowScratchPlayer?.pause();
      await _fastScratchPlayer?.pause();
      await _inkDipPlayer?.setAsset('assets/sounds/ink_dip.mp3');
      await _inkDipPlayer?.seek(Duration.zero);
      await _inkDipPlayer?.play();
      _currentState = _InkSoundState.silent;
    } catch (_) {}
  }

  /// Play a page turn sound effect.
  Future<void> playPageTurn() async {
    if (!_enabled || !_initialized) return;
    try {
      await _pageTurnPlayer?.setAsset('assets/sounds/page_turn.mp3');
      await _pageTurnPlayer?.seek(Duration.zero);
      await _pageTurnPlayer?.play();
    } catch (_) {}
  }

  Future<void> _fadeOutAll() async {
    try {
      await _slowScratchPlayer?.pause();
      await _fastScratchPlayer?.pause();
    } catch (_) {}
  }

  /// Stop all playing sounds and reset state.
  Future<void> stopAll() async {
    _pauseTimer?.cancel();
    _currentState = _InkSoundState.silent;
    try {
      await _slowScratchPlayer?.stop();
      await _fastScratchPlayer?.stop();
      await _inkDipPlayer?.stop();
    } catch (_) {}
  }

  /// Dispose all audio players. Call when app is shutting down.
  Future<void> dispose() async {
    _pauseTimer?.cancel();
    await _slowScratchPlayer?.dispose();
    await _fastScratchPlayer?.dispose();
    await _inkDipPlayer?.dispose();
    await _pageTurnPlayer?.dispose();
    _initialized = false;
  }
}

enum _InkSoundState {
  silent,
  slowScratch,
  fastScratch,
  inkDip,
}
