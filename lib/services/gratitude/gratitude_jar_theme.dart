import 'dart:convert';

import 'package:flutter/services.dart';

import '../../core/theme_engine/sanctuary_theme_id.dart';

/// Immutable sRGB palette metadata loaded from `assets/gratitude_jar/themes.json`.
///
/// The PNG sprites already contain highlights, gradients, and outlines, so
/// these exact sRGB colors are used only for vector strokes (sweeping ribbon
/// ends, paper heart, confirmation heart, and palette swatch rings).
class GratitudeJarPalette {
  const GratitudeJarPalette({
    required this.id,
    required this.name,
    required this.primary,
    required this.secondary,
    required this.accent,
  });

  final String id;
  final String name;
  final Color primary;
  final Color secondary;
  final Color accent;

  String get iconAssetPath => 'assets/gratitude_jar/${id}_icon.png';
  String get paperAssetPath => 'assets/gratitude_jar/${id}_paper.png';

  factory GratitudeJarPalette.fromJson(Map<String, dynamic> json) {
    return GratitudeJarPalette(
      id: json['id'] as String,
      name: json['name'] as String,
      primary: _parseHex(json['primary'] as String),
      secondary: _parseHex(json['secondary'] as String),
      accent: _parseHex(json['accent'] as String),
    );
  }

  static Color _parseHex(String hex) {
    final cleaned = hex.trim().replaceFirst('#', '');
    if (cleaned.length == 6) {
      return Color(int.parse('FF$cleaned', radix: 16));
    }
    if (cleaned.length == 8) {
      return Color(int.parse(cleaned, radix: 16));
    }
    throw FormatException('Invalid hex color: $hex');
  }
}

/// Offline catalog of the six approved Gratitude Jar palettes and automatic
/// mapping from [SanctuaryThemeId].
class GratitudeJarThemeCatalog {
  const GratitudeJarThemeCatalog._();

  static const String themesJsonAsset = 'assets/gratitude_jar/themes.json';

  static const String cosmicBloomId = 'cosmic-bloom';
  static const String vintageAmberId = 'vintage-amber';
  static const String etherealGlassId = 'ethereal-glass';
  static const String dustyRoseId = 'dusty-rose';
  static const String jadeSerenityId = 'jade-serenity';
  static const String midnightCoralId = 'midnight-coral';

  /// Exact fallback copy of `assets/gratitude_jar/themes.json` (used before
  /// async asset parsing completes or in synchronous contexts).
  static const List<GratitudeJarPalette> fallbackPalettes = [
    GratitudeJarPalette(
      id: cosmicBloomId,
      name: 'Cosmic Bloom',
      primary: Color(0xFF885CF6),
      secondary: Color(0xFF06B6D4),
      accent: Color(0xFFEC4899),
    ),
    GratitudeJarPalette(
      id: vintageAmberId,
      name: 'Vintage Amber',
      primary: Color(0xFF884513),
      secondary: Color(0xFFD4AF37),
      accent: Color(0xFFBBC3A3),
    ),
    GratitudeJarPalette(
      id: etherealGlassId,
      name: 'Ethereal Glass',
      primary: Color(0xFF818CF8),
      secondary: Color(0xFFE8A0BF),
      accent: Color(0xFF87CBE5),
    ),
    GratitudeJarPalette(
      id: dustyRoseId,
      name: 'Dusty Rose',
      primary: Color(0xFFC97A7A),
      secondary: Color(0xFFA1887F),
      accent: Color(0xFFD8C3A0),
    ),
    GratitudeJarPalette(
      id: jadeSerenityId,
      name: 'Jade Serenity',
      primary: Color(0xFF087F68),
      secondary: Color(0xFF80DCC0),
      accent: Color(0xFFF4BB50),
    ),
    GratitudeJarPalette(
      id: midnightCoralId,
      name: 'Midnight Coral',
      primary: Color(0xFF243B72),
      secondary: Color(0xFFFF755F),
      accent: Color(0xFFFFCB89),
    ),
  ];

  static List<GratitudeJarPalette>? _cached;

  /// Loads and caches the palette list directly from `assets/gratitude_jar/themes.json`.
  static Future<List<GratitudeJarPalette>> load({AssetBundle? bundle}) async {
    if (_cached != null && bundle == null) return _cached!;
    final b = bundle ?? rootBundle;
    final raw = await b.loadString(themesJsonAsset);
    final decoded = jsonDecode(raw) as List<dynamic>;
    final list = decoded
        .whereType<Map<String, dynamic>>()
        .map(GratitudeJarPalette.fromJson)
        .toList(growable: false);
    if (bundle == null && list.isNotEmpty) {
      _cached = list;
    }
    return list.isEmpty ? fallbackPalettes : list;
  }

  /// Synchronously returns loaded palettes or exact fallback copy.
  static List<GratitudeJarPalette> get palettes => _cached ?? fallbackPalettes;

  /// Looks up a palette by string ID, falling back to `cosmic-bloom`.
  static GratitudeJarPalette byId(String? id) {
    final source = palettes;
    if (id != null && id.isNotEmpty) {
      for (final p in source) {
        if (p.id == id) return p;
      }
    }
    return source.first;
  }

  /// True when [id] matches one of the six known runtime palette IDs.
  static bool isValidPaletteId(String? id) {
    if (id == null || id.isEmpty) return false;
    return palettes.any((p) => p.id == id);
  }

  /// Automatic palette default for each Dear Diary Sanctuary theme.
  static String defaultPaletteIdForSanctuary(SanctuaryThemeId sanctuaryId) {
    return switch (sanctuaryId) {
      SanctuaryThemeId.classic => cosmicBloomId,
      SanctuaryThemeId.storybook => dustyRoseId,
      SanctuaryThemeId.typewriter => vintageAmberId,
      SanctuaryThemeId.etherealGlass => etherealGlassId,
      SanctuaryThemeId.jadeSerenity => jadeSerenityId,
      SanctuaryThemeId.myWorld => midnightCoralId,
    };
  }

  /// Resolves the active palette ID, preserving any valid explicit user choice.
  static String resolvePaletteId({
    required SanctuaryThemeId sanctuaryId,
    String? explicitOverrideId,
  }) {
    if (isValidPaletteId(explicitOverrideId)) {
      return explicitOverrideId!;
    }
    return defaultPaletteIdForSanctuary(sanctuaryId);
  }
}
