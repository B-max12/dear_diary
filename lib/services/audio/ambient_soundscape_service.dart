import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AmbientSoundscape {
  rain(
    id: 'rain',
    name: 'Gentle Rain',
    emoji: '🌧️',
    description: 'Soft steady rainfall on autumn leaves',
    assetPath: 'assets/sounds/rain.mp3',
    url: 'https://actions.google.com/sounds/v1/weather/rain_heavy.ogg',
  ),
  fireplace(
    id: 'fireplace',
    name: 'Cozy Fireplace',
    emoji: '🔥',
    description: 'Crackling hearth and warm embers',
    assetPath: 'assets/sounds/fireplace.mp3',
    url: 'https://actions.google.com/sounds/v1/ambiences/fire.ogg',
  ),
  cafe(
    id: 'cafe',
    name: 'Old Café',
    emoji: '☕',
    description: 'Subtle murmur and distant porcelain',
    assetPath: 'assets/sounds/cafe.mp3',
    url: 'https://actions.google.com/sounds/v1/ambiences/coffee_shop.ogg',
  ),
  forest(
    id: 'forest',
    name: 'Misty Forest',
    emoji: '🌲',
    description: 'Gentle wind through pines and songbirds',
    assetPath: 'assets/sounds/forest.mp3',
    url: 'https://actions.google.com/sounds/v1/ambiences/forest_day.ogg',
  ),
  night(
    id: 'night',
    name: 'Crickets & Night',
    emoji: '🦗',
    description: 'Quiet summer twilight under the stars',
    assetPath: 'assets/sounds/night.mp3',
    url: 'https://actions.google.com/sounds/v1/ambiences/crickets_chirping_at_night.ogg',
  ),
  waves(
    id: 'waves',
    name: 'Ocean Shore',
    emoji: '🌊',
    description: 'Rhythmic tide sweeping across wet sand',
    assetPath: 'assets/sounds/waves.mp3',
    url: 'https://actions.google.com/sounds/v1/water/waves_crashing_on_rocks.ogg',
  );

  const AmbientSoundscape({
    required this.id,
    required this.name,
    required this.emoji,
    required this.description,
    required this.assetPath,
    required this.url,
  });

  final String id;
  final String name;
  final String emoji;
  final String description;
  final String assetPath;
  final String url;
}

class AmbientSoundscapeService {
  AmbientSoundscapeService._();
  static final AmbientSoundscapeService instance = AmbientSoundscapeService._();

  static const String _prefKeySound = 'dear_diary_ambient_sound';
  static const String _prefKeyVolume = 'dear_diary_ambient_volume';

  AudioPlayer? _player;
  AmbientSoundscape _currentSound = AmbientSoundscape.rain;
  double _volume = 0.5;
  bool _isPlaying = false;
  bool _isLoading = false;

  final _stateController = StreamController<bool>.broadcast();
  Stream<bool> get isPlayingStream => _stateController.stream;

  AmbientSoundscape get currentSound => _currentSound;
  double get volume => _volume;
  bool get isPlaying => _isPlaying;
  bool get isLoading => _isLoading;

  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedSoundId = prefs.getString(_prefKeySound);
      if (savedSoundId != null) {
        _currentSound = AmbientSoundscape.values.firstWhere(
          (s) => s.id == savedSoundId,
          orElse: () => AmbientSoundscape.rain,
        );
      }
      _volume = prefs.getDouble(_prefKeyVolume) ?? 0.5;
    } catch (e) {
      debugPrint('[AmbientSoundscape] Init prefs error: $e');
    }
  }

  AudioPlayer _getOrCreatePlayer() {
    if (_player != null) return _player!;
    final p = AudioPlayer();
    p.setLoopMode(LoopMode.one);
    p.setVolume(_volume);
    p.playerStateStream.listen((state) {
      final playing = state.playing && state.processingState != ProcessingState.completed;
      if (_isPlaying != playing) {
        _isPlaying = playing;
        _stateController.add(_isPlaying);
      }
    });
    _player = p;
    return p;
  }

  Future<void> playSound(AmbientSoundscape sound) async {
    _currentSound = sound;
    _isLoading = true;
    _stateController.add(true);

    try {
      final player = _getOrCreatePlayer();
      try {
        await player.setAsset(sound.assetPath);
      } catch (assetErr) {
        debugPrint('[AmbientSoundscape] setAsset error: $assetErr. Falling back to url...');
        await player.setUrl(sound.url);
      }
      await player.setLoopMode(LoopMode.one);
      await player.setVolume(_volume);
      await player.play();
      _isPlaying = true;

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefKeySound, sound.id);
    } catch (e) {
      debugPrint('[AmbientSoundscape] Play error for ${sound.name}: $e');
      _isPlaying = false;
    } finally {
      _isLoading = false;
      _stateController.add(_isPlaying);
    }
  }

  Future<void> togglePlay() async {
    if (_isPlaying) {
      await pause();
    } else {
      await playSound(_currentSound);
    }
  }

  Future<void> pause() async {
    try {
      await _player?.pause();
      _isPlaying = false;
      _stateController.add(false);
    } catch (e) {
      debugPrint('[AmbientSoundscape] Pause error: $e');
    }
  }

  Future<void> stop() async {
    try {
      await _player?.stop();
      _isPlaying = false;
      _stateController.add(false);
    } catch (e) {
      debugPrint('[AmbientSoundscape] Stop error: $e');
    }
  }

  Future<void> setVolume(double val) async {
    _volume = val.clamp(0.0, 1.0);
    try {
      await _player?.setVolume(_volume);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_prefKeyVolume, _volume);
    } catch (e) {
      debugPrint('[AmbientSoundscape] Volume error: $e');
    }
  }

  void dispose() {
    _player?.dispose();
    _player = null;
    _stateController.close();
  }
}
