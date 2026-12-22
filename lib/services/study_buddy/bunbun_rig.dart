import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show AssetBundle, rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme_engine/sanctuary_theme_id.dart';
import '../../core/theme_engine/sanctuary_theme_provider.dart';

typedef _JsonMap = Map<String, dynamic>;

class _RigPiece {
  _RigPiece(List<dynamic> v, double scale)
      : source = ui.Rect.fromLTWH(
          (v[0] as num).toDouble(),
          (v[1] as num).toDouble(),
          (v[2] as num).toDouble(),
          (v[3] as num).toDouble(),
        ),
        destination = ui.Rect.fromLTWH(
          (v[4] as num) / scale,
          (v[5] as num) / scale,
          (v[2] as num) / scale,
          (v[3] as num) / scale,
        );

  final ui.Rect source;
  final ui.Rect destination;
}

class _RigTrack {
  _RigTrack(this.loopAt, this.offsets);

  final int loopAt;
  final Uint32List offsets;

  int frame(int index) {
    if (index < 0) return 0;
    if (index < offsets.length) return index;
    if (loopAt < 0) return offsets.length - 1;
    return loopAt + (index - loopAt) % (offsets.length - loopAt);
  }
}

/// Decoded articulated 30 fps BunBun actor rig from `assets/bunbun/`.
///
/// Plays the 13 packaged character & prop clips in the 432 × 864 design space
/// with zero per-frame allocation.
class BunBunRig {
  BunBunRig._(
    this.skin,
    this.fps,
    this._image,
    this._data,
    this._pieces,
    this._tracks,
  );

  static const String base = 'assets/bunbun/';

  final String skin;
  final int fps;
  final ui.Image _image;
  final ByteData _data;
  final List<_RigPiece> _pieces;
  final Map<String, _RigTrack> _tracks;
  final ui.Paint _paint = ui.Paint()..filterQuality = ui.FilterQuality.low;
  final Float64List _matrix = Float64List(16)
    ..[10] = 1
    ..[15] = 1;
  bool _disposed = false;

  bool get isDisposed => _disposed;

  static Future<BunBunRig> load(String skin, {AssetBundle? bundle}) async {
    final source = bundle ?? rootBundle;
    Future<_JsonMap> readMap(String file) async =>
        jsonDecode(await source.loadString(base + file)) as _JsonMap;

    final meta = await readMap('motion.json');
    final sheet = await readMap('bunbun.json');
    final spec = (meta['themeFiles'] as _JsonMap)[skin] as _JsonMap?;
    if (spec == null ||
        meta['version'] != 1 ||
        meta['recordBytes'] != 14 ||
        meta['linearUnit'] != 10000 ||
        meta['translationUnit'] != 128) {
      throw const FormatException('Unsupported BunBun motion data');
    }
    final data = await source.load(base + (spec['file'] as String));
    if (data.lengthInBytes != spec['bytes']) {
      throw const FormatException('Incomplete motion file');
    }
    final rects = sheet['frames'] as _JsonMap;
    final scale = (sheet['assetScale'] as num).toDouble();
    final pieces = (meta['ids'] as List<dynamic>)
        .map((id) => _RigPiece(rects[id] as List<dynamic>, scale))
        .toList(growable: false);

    final tracks = <String, _RigTrack>{};
    for (final item in (spec['clips'] as _JsonMap).entries) {
      final clip = item.value as _JsonMap;
      var pos = clip['offset'] as int;
      final offsets = Uint32List(clip['count'] as int);
      final loopAt = clip['loopAt'] as int;
      if (offsets.isEmpty || loopAt >= offsets.length || loopAt < -1) {
        throw const FormatException('Invalid loop');
      }
      for (var i = 0; i < offsets.length; i++) {
        offsets[i] = pos;
        final count = data.getUint8(pos);
        pos += 1 + 14 * count;
        if (pos > data.lengthInBytes) {
          throw const FormatException('Cut off BunBun pose');
        }
      }
      tracks[item.key] = _RigTrack(loopAt, offsets);
    }

    final bytes = await source.load('${base}bunbun.png');
    final codec = await ui.instantiateImageCodec(
      bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
    );
    try {
      final image = (await codec.getNextFrame()).image;
      return BunBunRig._(
        skin,
        meta['fps'] as int,
        image,
        data,
        pieces,
        tracks,
      );
    } finally {
      codec.dispose();
    }
  }

  /// Paints clip [name] at monotonic [elapsed] onto [canvas] in 432 × 864 space.
  void paint(
    ui.Canvas canvas,
    String name,
    Duration elapsed,
    ui.Offset pivot,
    double scale,
  ) {
    if (_disposed) return;
    final track = _tracks[name];
    if (track == null) return;
    final index =
        elapsed.inMicroseconds * fps ~/ Duration.microsecondsPerSecond;
    var p = track.offsets[track.frame(index)];
    final layers = _data.getUint8(p++);
    canvas.save();
    try {
      canvas.translate(pivot.dx, pivot.dy);
      canvas.scale(scale);
      for (var j = 0; j < layers; j++, p += 14) {
        final piece = _pieces[_data.getUint8(p)];
        final alpha = _data.getUint8(p + 1);
        if (alpha == 0) continue;
        _matrix[0] = _data.getInt16(p + 2, Endian.little) / 10000;
        _matrix[1] = _data.getInt16(p + 4, Endian.little) / 10000;
        _matrix[4] = _data.getInt16(p + 6, Endian.little) / 10000;
        _matrix[5] = _data.getInt16(p + 8, Endian.little) / 10000;
        _matrix[12] = _data.getInt16(p + 10, Endian.little) / 128;
        _matrix[13] = _data.getInt16(p + 12, Endian.little) / 128;
        _paint.color = ui.Color.fromARGB(alpha, 255, 255, 255);
        canvas.save();
        canvas.transform(_matrix);
        canvas.drawImageRect(_image, piece.source, piece.destination, _paint);
        canvas.restore();
      }
    } finally {
      canvas.restore();
    }
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _image.dispose();
  }
}

/// Measured palette & room placement specification from `assets/bunbun/themes.json`.
class BunBunRoomSpec {
  const BunBunRoomSpec({
    required this.id,
    required this.title,
    required this.main,
    required this.mid,
    required this.light,
    required this.dark,
    required this.soft,
    required this.ink,
    required this.lamp,
    required this.deskRect,
    required this.edge,
    required this.pillow,
    required this.zoom,
  });

  final String id;
  final String title;
  final Color main;
  final Color mid;
  final Color light;
  final Color dark;
  final Color soft;
  final Color ink;
  final Offset lamp;
  final Rect deskRect;
  final Offset edge;
  final Offset pillow;
  final double zoom;

  String get bedAsset => '${BunBunRig.base}$id-bed.webp';
  double get sleepScale => id == 'meadow' ? 0.93 : 1.10;

  static const List<BunBunRoomSpec> all = [
    BunBunRoomSpec(
      id: 'meadow',
      title: 'Daisy Meadow',
      main: Color(0xFF788943),
      mid: Color(0xFFB0B860),
      light: Color(0xFFE9EDBE),
      dark: Color(0xFF405021),
      soft: Color(0xFFDAE2A0),
      ink: Color(0xFF433B1E),
      lamp: Offset(213, 83),
      deskRect: Rect.fromLTWH(1, 1, 468, 833),
      edge: Offset(230, 519),
      pillow: Offset(182, 806),
      zoom: 1.53,
    ),
    BunBunRoomSpec(
      id: 'jade',
      title: 'Jade Lotus',
      main: Color(0xFF54725B),
      mid: Color(0xFF92A983),
      light: Color(0xFFD4DEC1),
      dark: Color(0xFF2D493C),
      soft: Color(0xFFCBDBB9),
      ink: Color(0xFF294A38),
      lamp: Offset(215, 87),
      deskRect: Rect.fromLTWH(472, 1, 468, 833),
      edge: Offset(218, 528),
      pillow: Offset(445, 972),
      zoom: 1.28,
    ),
    BunBunRoomSpec(
      id: 'lilac',
      title: 'Lilac Dream',
      main: Color(0xFF8F6CA2),
      mid: Color(0xFFC6A5D3),
      light: Color(0xFFF1DCF3),
      dark: Color(0xFF624071),
      soft: Color(0xFFE7CFEA),
      ink: Color(0xFF593364),
      lamp: Offset(215, 85),
      deskRect: Rect.fromLTWH(1, 837, 468, 834),
      edge: Offset(217, 537),
      pillow: Offset(438, 982),
      zoom: 1.26,
    ),
    BunBunRoomSpec(
      id: 'amber',
      title: 'Amber Letters',
      main: Color(0xFF9A572D),
      mid: Color(0xFFCE8847),
      light: Color(0xFFF8DFAD),
      dark: Color(0xFF632F21),
      soft: Color(0xFFF3CEA0),
      ink: Color(0xFF593423),
      lamp: Offset(210, 76),
      deskRect: Rect.fromLTWH(472, 837, 468, 834),
      edge: Offset(222, 536),
      pillow: Offset(426, 965),
      zoom: 1.28,
    ),
  ];

  static bool isValidSkin(String? id) => all.any((s) => s.id == id);

  static BunBunRoomSpec byId(String id) =>
      all.firstWhere((s) => s.id == id, orElse: () => all.first);

  static String skinForSanctuary(SanctuaryThemeId themeId) => switch (themeId) {
        SanctuaryThemeId.storybook => 'meadow',
        SanctuaryThemeId.jadeSerenity => 'jade',
        SanctuaryThemeId.etherealGlass => 'lilac',
        SanctuaryThemeId.typewriter => 'amber',
        SanctuaryThemeId.classic => 'meadow',
        SanctuaryThemeId.myWorld => 'meadow',
      };
}

/// Complete decoded asset bundle for one active BunBun room skin.
class BunBunLoadedScene {
  BunBunLoadedScene({
    required this.spec,
    required this.rig,
    required this.bedImage,
    required this.studiesImage,
  });

  final BunBunRoomSpec spec;
  final BunBunRig rig;
  final ui.Image bedImage;
  final ui.Image studiesImage;
  bool _disposed = false;

  bool get isDisposed => _disposed;

  static Future<ui.Image> _decodeAsset(
    String path, {
    AssetBundle? bundle,
  }) async {
    final source = bundle ?? rootBundle;
    final bytes = await source.load(path);
    final codec = await ui.instantiateImageCodec(
      bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
    );
    try {
      return (await codec.getNextFrame()).image;
    } finally {
      codec.dispose();
    }
  }

  static Future<BunBunLoadedScene> load(
    String skinId, {
    AssetBundle? bundle,
  }) async {
    final spec = BunBunRoomSpec.byId(skinId);
    final rigFuture = BunBunRig.load(spec.id, bundle: bundle);
    final bedFuture = _decodeAsset(spec.bedAsset, bundle: bundle);
    final studiesFuture =
        _decodeAsset('${BunBunRig.base}studies.webp', bundle: bundle);
    final results = await Future.wait<dynamic>([
      rigFuture,
      bedFuture,
      studiesFuture,
    ]);
    return BunBunLoadedScene(
      spec: spec,
      rig: results[0] as BunBunRig,
      bedImage: results[1] as ui.Image,
      studiesImage: results[2] as ui.Image,
    );
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    rig.dispose();
    bedImage.dispose();
    studiesImage.dispose();
  }
}

/// Local non-interrupting audio player for BunBun's 8 short WAV cues.
class BunBunAudioPlayer {
  AudioPlayer? _player;
  bool _enabled = false;
  bool _disposed = false;

  bool get isEnabled => _enabled;

  void setEnabled(bool value) {
    _enabled = value;
    if (!value) {
      unawaited(stop());
    }
  }

  Future<void> playCue(String fileName) async {
    if (!_enabled || _disposed) return;
    try {
      final player = _player ??= AudioPlayer(
        handleInterruptions: false,
        androidApplyAudioAttributes: false,
      );
      await player.setAsset('${BunBunRig.base}$fileName');
      await player.setVolume(0.75);
      await player.seek(Duration.zero);
      unawaited(player.play());
    } catch (_) {
      // Headless tests / missing audio backend must never break study sessions.
    }
  }

  Future<void> stop() async {
    try {
      await _player?.stop();
    } catch (_) {}
  }

  Future<void> dispose() async {
    _disposed = true;
    try {
      await _player?.dispose();
    } catch (_) {}
    _player = null;
  }
}

const String _kBunBunRoomPrefKey = 'dear_diary.bunbun_room_pref.v1';
const String _kBunBunSoundPrefKey = 'dear_diary.bunbun_sound_enabled.v1';

/// Separate Study Buddy room override (`null` = Follow app theme).
class BunBunRoomPreferenceNotifier extends Notifier<String?> {
  @override
  String? build() {
    _load();
    return null;
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_kBunBunRoomPrefKey);
      if (saved != null && BunBunRoomSpec.isValidSkin(saved)) {
        state = saved;
      }
    } catch (_) {}
  }

  Future<void> setRoom(String? skinId) async {
    final normalized = BunBunRoomSpec.isValidSkin(skinId) ? skinId : null;
    state = normalized;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (normalized == null) {
        await prefs.remove(_kBunBunRoomPrefKey);
      } else {
        await prefs.setString(_kBunBunRoomPrefKey, normalized);
      }
    } catch (_) {}
  }
}

final bunBunRoomPreferenceProvider =
    NotifierProvider<BunBunRoomPreferenceNotifier, String?>(
  BunBunRoomPreferenceNotifier.new,
);

/// Resolved active BunBun room skin (`meadow`, `jade`, `lilac`, or `amber`).
final resolvedBunBunRoomSpecProvider = Provider<BunBunRoomSpec>((ref) {
  final override = ref.watch(bunBunRoomPreferenceProvider);
  if (override != null && BunBunRoomSpec.isValidSkin(override)) {
    return BunBunRoomSpec.byId(override);
  }
  final sanctuary = ref.watch(activeSanctuaryIdProvider);
  return BunBunRoomSpec.byId(BunBunRoomSpec.skinForSanctuary(sanctuary));
});

/// Opt-in audio toggle for BunBun Study Buddy cues (default `false` per spec).
class BunBunSoundEnabledNotifier extends Notifier<bool> {
  @override
  bool build() {
    _load();
    return false;
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getBool(_kBunBunSoundPrefKey);
      if (saved != null) {
        state = saved;
      }
    } catch (_) {}
  }

  Future<void> setEnabled(bool enabled) async {
    state = enabled;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kBunBunSoundPrefKey, enabled);
    } catch (_) {}
  }

  Future<void> toggle() => setEnabled(!state);
}

final bunBunSoundEnabledProvider =
    NotifierProvider<BunBunSoundEnabledNotifier, bool>(
  BunBunSoundEnabledNotifier.new,
);
