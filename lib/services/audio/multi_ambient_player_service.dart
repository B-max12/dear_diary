import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Sound categories matching StoryPad's Relax Sounds catalog.
enum RelaxSoundCategory {
  music('Music'),
  rainy('Rain'),
  water('Water'),
  animal('Nature & Wildlife'),
  melody('Melody'),
  fire('Fire & Cozy'),
  body('Body'),
  activity('Activity');

  const RelaxSoundCategory(this.label);
  final String label;
}

/// Complete StoryPad Relax Sounds catalog (24 StoryPad CDN-cached sounds +
/// bundled offline fallbacks and Old Café).
enum RelaxSoundTrack {
  // ── Music ─────────────────────────────────────────────────────
  acousticGuitar(
    id: 'acoustic_guitar_duet',
    label: 'Acoustic Guitar',
    artist: '@graham_makes',
    emoji: '🎸',
    category: RelaxSoundCategory.music,
    cdnHashPath:
        '/relax_sounds/musics/acoustic_guitar_duet-04d6b7e986ec4094f0791c1bd89e8d3c.mp3',
  ),
  serenePiano(
    id: 'serene_piano_reflections',
    label: 'Piano',
    artist: '@Matio888',
    emoji: '🎹',
    category: RelaxSoundCategory.music,
    cdnHashPath:
        '/relax_sounds/musics/serene_piano_reflections-623541f7663eb848e8d3f410d446933e.mp3',
  ),
  sereneMoments(
    id: 'serene_moments',
    label: 'Serene Moments',
    artist: '@Gustavo_Alivera',
    emoji: '🎼',
    category: RelaxSoundCategory.music,
    cdnHashPath:
        '/relax_sounds/musics/serene_moments-200078421b803ff0abf04490e1b7b805.mp3',
  ),
  musicBox(
    id: 'music_box',
    label: 'Music Box',
    artist: '@voyouz',
    emoji: '🎵',
    category: RelaxSoundCategory.music,
    cdnHashPath:
        '/relax_sounds/musics/music_box-b769cf7361a40392acf305be7a68968c.wav',
  ),

  // ── Rain ──────────────────────────────────────────────────────
  lightRain(
    id: 'light_rain',
    label: 'Light Rain',
    artist: '@jmbphilmes',
    emoji: '🌦️',
    category: RelaxSoundCategory.rainy,
    cdnHashPath:
        '/relax_sounds/rainy/light_rain-3320827c6737b2319ea331f02a32d488.wav',
    fallbackAssetPath: 'assets/sounds/rain.mp3',
  ),
  rainOnWindow(
    id: 'rain_on_window',
    label: 'Rain on Window',
    artist: '@InspectorJ',
    emoji: '🪟',
    category: RelaxSoundCategory.rainy,
    cdnHashPath:
        '/relax_sounds/rainy/rain_on_window-c343c3d1f37795f4c03ad76b61e66f52.wav',
    fallbackAssetPath: 'assets/sounds/rain.mp3',
  ),
  heavyRain(
    id: 'heavy_rain',
    label: 'Heavy Rain',
    artist: '@lebaston100',
    emoji: '🌧️',
    category: RelaxSoundCategory.rainy,
    cdnHashPath:
        '/relax_sounds/rainy/heavy_rain-9d51a5c88b19260b0ea27aa8690a4757.wav',
    fallbackAssetPath: 'assets/sounds/rain.mp3',
  ),
  thunder(
    id: 'thunder',
    label: 'Thunder',
    artist: '@laribum',
    emoji: '⛈️',
    category: RelaxSoundCategory.rainy,
    cdnHashPath:
        '/relax_sounds/rainy/thunder-a2b146cc11af8423c40e50287e9f4702.wav',
  ),

  // ── Water ─────────────────────────────────────────────────────
  oceanWaves(
    id: 'ocean_waves',
    label: 'Ocean Waves',
    artist: '@Profispiesser',
    emoji: '🌊',
    category: RelaxSoundCategory.water,
    cdnHashPath:
        '/relax_sounds/water/ocean_waves-e3314b906cfa52065417f9c51c9b2f59.wav',
    fallbackAssetPath: 'assets/sounds/waves.mp3',
  ),
  riverStream(
    id: 'river_stream',
    label: 'River Stream',
    artist: '@felix.blume',
    emoji: '🏞️',
    category: RelaxSoundCategory.water,
    cdnHashPath:
        '/relax_sounds/water/river_stream-fd60b586ac2bc25d511a2c41ef7c6faa.wav',
    fallbackAssetPath: 'assets/sounds/waves.mp3',
  ),
  droplets(
    id: 'droplets',
    label: 'Droplets',
    artist: '@Lydmakeren',
    emoji: '💧',
    category: RelaxSoundCategory.water,
    cdnHashPath:
        '/relax_sounds/water/droplets-c168803f5cdd92aadfc20ee15b0a58d6.wav',
  ),
  bubbles(
    id: 'bubbles',
    label: 'Bubbles',
    artist: '@brunoboselli',
    emoji: '🫧',
    category: RelaxSoundCategory.water,
    cdnHashPath:
        '/relax_sounds/water/bubbles-e69d7f421622fcefeda93eef6255e13c.wav',
  ),

  // ── Nature & Wildlife ─────────────────────────────────────────
  nightCrickets(
    id: 'night_crickets',
    label: 'Night Crickets',
    artist: '@Virgile_Loiseau',
    emoji: '🦗',
    category: RelaxSoundCategory.animal,
    cdnHashPath:
        '/relax_sounds/animal/night_crickets-e2046bc2f186abb5910982a49f66a19e.wav',
    fallbackAssetPath: 'assets/sounds/night.mp3',
  ),
  cicada(
    id: 'cicada',
    label: 'Cicada',
    artist: '@sacred_steel',
    emoji: '🌿',
    category: RelaxSoundCategory.animal,
    cdnHashPath:
        '/relax_sounds/animal/cicada-4779817091d8a17c6eee9c3195157430.wav',
  ),
  frogs(
    id: 'frogs',
    label: 'Frogs',
    artist: '@eyecandyuk',
    emoji: '🐸',
    category: RelaxSoundCategory.animal,
    cdnHashPath:
        '/relax_sounds/animal/frogs-203bffa5b7147bdd5bebd6040345ec11.wav',
  ),
  forestBirds(
    id: 'forest_birds',
    label: 'Forest Birds',
    artist: '@reinsamba',
    emoji: '🐦',
    category: RelaxSoundCategory.animal,
    cdnHashPath:
        '/relax_sounds/animal/forest_birds-db9a166048d096258f92de82b0348eae.wav',
    fallbackAssetPath: 'assets/sounds/forest.mp3',
  ),
  seagulls(
    id: 'seagulls',
    label: 'Seagulls',
    artist: '@interstellar_galleon',
    emoji: '🕊️',
    category: RelaxSoundCategory.animal,
    cdnHashPath:
        '/relax_sounds/animal/seagulls-b3413c8bfeb73c67312e2d17d8a3b95c.wav',
  ),

  // ── Melody ────────────────────────────────────────────────────
  windChime(
    id: 'wind_chime',
    label: 'Wind Chime',
    artist: '@AnoukJade',
    emoji: '🎐',
    category: RelaxSoundCategory.melody,
    cdnHashPath:
        '/relax_sounds/melody/wind_chime-1d3f3e270bd5cb057e912eb4cb8dbf83.wav',
  ),
  bambooWindchime(
    id: 'bamboo_windchime',
    label: 'Bamboo Windchime',
    artist: '@LoopUdu',
    emoji: '🎋',
    category: RelaxSoundCategory.melody,
    cdnHashPath:
        '/relax_sounds/melody/bamboo_windchime-120f35dc35338ce5f8e1a18d87ed5511.wav',
  ),
  singingBowl(
    id: 'singing_bowl',
    label: 'Singing Bowl',
    artist: '@imagefilm.berlin',
    emoji: '🥣',
    category: RelaxSoundCategory.melody,
    cdnHashPath:
        '/relax_sounds/melody/singing_bowl-ce3ec3bce2f60a3293bcc06f95ecb6da.wav',
  ),
  tickingClock(
    id: 'ticking_clock',
    label: 'Ticking Clock',
    artist: '@mhuxley',
    emoji: '🕰️',
    category: RelaxSoundCategory.melody,
    cdnHashPath:
        '/relax_sounds/melody/ticking_clock-3acd8d6b45848a13392e45b2a46a90b8.wav',
  ),

  // ── Fire & Cozy ───────────────────────────────────────────────
  campfire(
    id: 'campfire',
    label: 'Campfire',
    artist: '@StevenMyat_',
    emoji: '🔥',
    category: RelaxSoundCategory.fire,
    cdnHashPath:
        '/relax_sounds/fire/campfire-e946e9d4c381a1c28c5a16b74cbec357.wav',
    fallbackAssetPath: 'assets/sounds/fireplace.mp3',
  ),
  cafe(
    id: 'cafe',
    label: 'Old Café',
    artist: 'Dear Diary',
    emoji: '☕',
    category: RelaxSoundCategory.fire,
    fallbackAssetPath: 'assets/sounds/cafe.mp3',
  ),

  // ── Body ──────────────────────────────────────────────────────
  heartbeat(
    id: 'heartbeat',
    label: 'Heartbeat',
    artist: '@RICHERlandTV',
    emoji: '💓',
    category: RelaxSoundCategory.body,
    cdnHashPath:
        '/relax_sounds/body/heartbeat-3be14623233e76bedc2d3a78e1d59d73.wav',
  ),

  // ── Activity ──────────────────────────────────────────────────
  typing(
    id: 'typing',
    label: 'Typing',
    artist: '@forfii',
    emoji: '⌨️',
    category: RelaxSoundCategory.activity,
    cdnHashPath:
        '/relax_sounds/activity/typing-5b256259119706d60983f49b07e17279.wav',
  );

  const RelaxSoundTrack({
    required this.id,
    required this.label,
    required this.artist,
    required this.emoji,
    required this.category,
    this.cdnHashPath,
    this.fallbackAssetPath,
  });

  final String id;
  final String label;
  final String artist;
  final String emoji;
  final RelaxSoundCategory category;
  final String? cdnHashPath;
  final String? fallbackAssetPath;

  String? get cdnUrl =>
      cdnHashPath == null ? null : 'https://static.storypad.me$cdnHashPath';

  static const Map<String, String> _legacyIdAliases = {
    'rain': 'light_rain',
    'waves': 'ocean_waves',
    'forest': 'forest_birds',
    'night': 'night_crickets',
    'fireplace': 'campfire',
  };

  static RelaxSoundTrack? fromId(String id) {
    final normalized = _legacyIdAliases[id] ?? id;
    for (final track in values) {
      if (track.id == normalized) return track;
    }
    return null;
  }
}

/// A saved custom sound mix (e.g., "Rainy Café").
class SavedSoundMix {
  const SavedSoundMix({
    required this.id,
    required this.name,
    required this.volumesByTrackId,
  });

  final String id;
  final String name;
  final Map<String, double> volumesByTrackId;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'volumes': volumesByTrackId,
      };

  factory SavedSoundMix.fromJson(Map<String, dynamic> json) {
    final rawVolumes = json['volumes'] as Map<String, dynamic>? ?? {};
    final parsed = <String, double>{};
    for (final entry in rawVolumes.entries) {
      final v = entry.value;
      if (v is num) {
        parsed[entry.key] = v.toDouble().clamp(0.0, 1.0);
      }
    }
    return SavedSoundMix(
      id: (json['id'] as String?) ??
          DateTime.now().millisecondsSinceEpoch.toString(),
      name: (json['name'] as String?) ?? 'Custom Mix',
      volumesByTrackId: parsed,
    );
  }
}

/// StoryPad-compatible multi-track ambient audio player with on-demand CDN
/// download + offline file cache, fallback bundled assets, per-track volumes,
/// saved mixes, and a sleep countdown timer.
class MultiAmbientPlayerService {
  MultiAmbientPlayerService._();
  static final MultiAmbientPlayerService instance = MultiAmbientPlayerService._();

  static const String _mixesPrefKey = 'dear_diary_saved_sound_mixes_v1';

  final Map<String, AudioPlayer> _players = {};
  final Map<String, double> _volumes = {};
  final Set<String> _downloadingTrackIds = {};
  final Set<String> _cachedTrackIds = {};
  bool _isPlaying = false;
  String? _lastError;

  Timer? _sleepTimer;
  Duration? _remainingTimer;

  final StreamController<void> _changesController =
      StreamController<void>.broadcast();
  Stream<void> get changes => _changesController.stream;

  Map<String, double> get activeVolumes => Map.unmodifiable(_volumes);
  Set<String> get downloadingTrackIds => Set.unmodifiable(_downloadingTrackIds);
  Set<String> get cachedTrackIds => Set.unmodifiable(_cachedTrackIds);
  bool get hasActiveTracks => _volumes.isNotEmpty;
  bool get isPlaying => _isPlaying && _volumes.isNotEmpty;
  Duration? get remainingTimer => _remainingTimer;
  String? get lastError => _lastError;

  Future<Directory?> _cacheDirectory() async {
    try {
      final supportDir = await getApplicationSupportDirectory();
      final dir = Directory('${supportDir.path}/relax_sounds');
      if (!dir.existsSync()) dir.createSync(recursive: true);
      return dir;
    } catch (_) {
      return null;
    }
  }

  Future<File?> _cachedFileFor(RelaxSoundTrack track) async {
    final hashPath = track.cdnHashPath;
    if (hashPath == null) return null;
    final dir = await _cacheDirectory();
    if (dir == null) return null;
    final ext = hashPath.split('.').last;
    return File('${dir.path}/${track.id}.$ext');
  }

  Future<void> refreshCacheIndex() async {
    final dir = await _cacheDirectory();
    if (dir == null) return;
    _cachedTrackIds.clear();
    for (final track in RelaxSoundTrack.values) {
      if (track.cdnHashPath == null) {
        if (track.fallbackAssetPath != null) {
          _cachedTrackIds.add(track.id);
        }
        continue;
      }
      final file = await _cachedFileFor(track);
      if (file != null && file.existsSync() && file.lengthSync() > 0) {
        _cachedTrackIds.add(track.id);
      }
    }
    _notify();
  }

  Future<File?> _downloadOrGetCached(RelaxSoundTrack track) async {
    final cached = await _cachedFileFor(track);
    if (cached != null && cached.existsSync() && cached.lengthSync() > 0) {
      _cachedTrackIds.add(track.id);
      return cached;
    }

    final url = track.cdnUrl;
    if (url == null || cached == null) return null;

    _downloadingTrackIds.add(track.id);
    _lastError = null;
    _notify();

    try {
      final res = await http
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 25));
      if (res.statusCode == 200 && res.bodyBytes.isNotEmpty) {
        await cached.writeAsBytes(res.bodyBytes, flush: true);
        _cachedTrackIds.add(track.id);
        return cached;
      }
      _lastError = 'Could not download ${track.label} (HTTP ${res.statusCode}).';
    } catch (e) {
      debugPrint('[MultiAmbientPlayer] CDN download failed for ${track.id}: $e');
      _lastError = 'Offline or download failed for ${track.label}.';
    } finally {
      _downloadingTrackIds.remove(track.id);
      _notify();
    }
    return null;
  }

  Future<void> toggleTrack(
    RelaxSoundTrack track, {
    double initialVolume = 0.55,
  }) async {
    if (_volumes.containsKey(track.id)) {
      await removeTrack(track.id);
      return;
    }
    if (_downloadingTrackIds.contains(track.id)) return;

    _lastError = null;
    File? localFile;
    if (track.cdnHashPath != null) {
      localFile = await _downloadOrGetCached(track);
    }

    // If CDN download failed and no offline fallback exists, abort cleanly.
    if (localFile == null && track.fallbackAssetPath == null) {
      _notify();
      return;
    }

    final volume = initialVolume.clamp(0.05, 1.0);
    _volumes[track.id] = volume;
    try {
      final player = AudioPlayer();
      _players[track.id] = player;
      await player.setLoopMode(LoopMode.one);
      await player.setVolume(volume);
      if (localFile != null) {
        await player.setFilePath(localFile.path);
      } else {
        await player.setAsset(track.fallbackAssetPath!);
      }
      _isPlaying = true;
      unawaited(player.play());
    } catch (e) {
      debugPrint('[MultiAmbientPlayer] Failed to play ${track.id}: $e');
      _volumes.remove(track.id);
      await _players.remove(track.id)?.dispose();
      _lastError = 'Could not play ${track.label}.';
    }
    _notify();
  }

  Future<void> setTrackVolume(String trackId, double volume) async {
    final clamped = volume.clamp(0.0, 1.0);
    if (!_volumes.containsKey(trackId)) return;
    _volumes[trackId] = clamped;
    try {
      await _players[trackId]?.setVolume(clamped);
    } catch (_) {}
    _notify();
  }

  Future<void> removeTrack(String trackId) async {
    _volumes.remove(trackId);
    final player = _players.remove(trackId);
    try {
      await player?.stop();
      await player?.dispose();
    } catch (_) {}
    if (_volumes.isEmpty) {
      _isPlaying = false;
      cancelTimer();
    }
    _notify();
  }

  Future<void> playAll() async {
    if (_volumes.isEmpty) return;
    _isPlaying = true;
    for (final player in _players.values) {
      try {
        unawaited(player.play());
      } catch (_) {}
    }
    _notify();
  }

  Future<void> pauseAll() async {
    _isPlaying = false;
    for (final player in _players.values) {
      try {
        await player.pause();
      } catch (_) {}
    }
    _notify();
  }

  Future<void> stopAll() async {
    _isPlaying = false;
    cancelTimer();
    final players = List<AudioPlayer>.from(_players.values);
    _players.clear();
    _volumes.clear();
    for (final player in players) {
      try {
        await player.stop();
        await player.dispose();
      } catch (_) {}
    }
    _notify();
  }

  Future<void> applyMix(SavedSoundMix mix) async {
    await stopAll();
    for (final entry in mix.volumesByTrackId.entries) {
      final track = RelaxSoundTrack.fromId(entry.key);
      if (track != null) {
        await toggleTrack(track, initialVolume: entry.value);
      }
    }
  }

  void startTimer(Duration duration) {
    cancelTimer();
    _remainingTimer = duration;
    _sleepTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_remainingTimer == null) {
        timer.cancel();
        return;
      }
      final next = _remainingTimer! - const Duration(seconds: 1);
      if (next <= Duration.zero) {
        timer.cancel();
        _remainingTimer = null;
        unawaited(pauseAll());
      } else {
        _remainingTimer = next;
        _notify();
      }
    });
    _notify();
  }

  void cancelTimer() {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    _remainingTimer = null;
    _notify();
  }

  Future<List<SavedSoundMix>> loadSavedMixes() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_mixesPrefKey);
      if (raw == null || raw.isEmpty) return _defaultPresets;
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map<String, dynamic>>()
          .map(SavedSoundMix.fromJson)
          .toList();
    } catch (_) {
      return _defaultPresets;
    }
  }

  Future<void> saveMix(SavedSoundMix mix) async {
    final current = await loadSavedMixes();
    final updated = [mix, ...current.where((m) => m.id != mix.id)];
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _mixesPrefKey,
      jsonEncode(updated.map((m) => m.toJson()).toList()),
    );
  }

  Future<void> deleteMix(String mixId) async {
    final current = await loadSavedMixes();
    final updated = current.where((m) => m.id != mixId).toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _mixesPrefKey,
      jsonEncode(updated.map((m) => m.toJson()).toList()),
    );
  }

  static const List<SavedSoundMix> _defaultPresets = [
    SavedSoundMix(
      id: 'preset_piano_rain',
      name: 'Piano & Light Rain',
      volumesByTrackId: {
        'serene_piano_reflections': 0.65,
        'light_rain': 0.50,
      },
    ),
    SavedSoundMix(
      id: 'preset_rainy_hearth',
      name: 'Rainy Campfire',
      volumesByTrackId: {'rain_on_window': 0.65, 'campfire': 0.55},
    ),
    SavedSoundMix(
      id: 'preset_midnight_cafe',
      name: 'Midnight Café',
      volumesByTrackId: {'cafe': 0.55, 'light_rain': 0.45},
    ),
    SavedSoundMix(
      id: 'preset_forest_shore',
      name: 'Forest & Ocean',
      volumesByTrackId: {'forest_birds': 0.55, 'ocean_waves': 0.45},
    ),
  ];

  void _notify() {
    if (!_changesController.isClosed) {
      _changesController.add(null);
    }
  }
}
