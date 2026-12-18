import 'dart:convert';

import 'package:flutter/material.dart';

import 'sanctuary_theme_id.dart';

enum MyWorldSurfaceMaterial {
  parchment('Parchment', 'assets/themes/storybook/textures/parchment_tile.webp'),
  marble('Marble', 'assets/themes/custom/textures/marble.webp'),
  softClay('Soft Clay', 'assets/themes/custom/textures/soft_clay.webp'),
  darkMatte('Dark Matte', 'assets/themes/custom/textures/dark_matte.webp'),
  frostedGlass('Frosted Glass', 'assets/themes/ethereal_glass/textures/frosted_glass_tile.webp');

  const MyWorldSurfaceMaterial(this.label, this.textureAsset);
  final String label;
  final String textureAsset;
}

enum MyWorldTypographyStyle {
  serif('Serif (Playfair)', 'serif'),
  sans('Sans (Inter)', null),
  typewriter('Typewriter (Courier)', 'monospace');

  const MyWorldTypographyStyle(this.label, this.fontFamily);
  final String label;
  final String? fontFamily;
}

enum MyWorldDockStyle {
  floatingPill('Floating Pill'),
  glassCapsule('Glass Capsule'),
  minimalBar('Minimal Bar');

  const MyWorldDockStyle(this.label);
  final String label;
}

/// Complete configuration-driven theme definition for the "My World" Studio.
/// Supports full offline creation, persistence, and safe JSON export/import.
class MyWorldConfig {
  const MyWorldConfig({
    this.name = 'My Personal Sanctuary',
    this.wallpaperAsset = 'assets/themes/custom/backgrounds/ocean_sunset.webp',
    this.customPhotoPath,
    this.primaryColorValue = 0xFF7C3AED,
    this.accentColorValue = 0xFFEC4899,
    this.typography = MyWorldTypographyStyle.serif,
    this.moodPack = SanctuaryThemeId.storybook,
    this.surfaceMaterial = MyWorldSurfaceMaterial.frostedGlass,
    this.dockStyle = MyWorldDockStyle.floatingPill,
    this.ambientMotion = true,
    this.writingSounds = false,
    this.natureAmbience = false,
    this.subtleGlow = true,
    this.showQuotePanel = true,
    this.showCardArtwork = true,
    this.paperTextureOpacity = 0.25,
  });

  final String name;
  final String wallpaperAsset;
  final String? customPhotoPath;
  final int primaryColorValue;
  final int accentColorValue;
  final MyWorldTypographyStyle typography;
  final SanctuaryThemeId moodPack;
  final MyWorldSurfaceMaterial surfaceMaterial;
  final MyWorldDockStyle dockStyle;
  final bool ambientMotion;
  final bool writingSounds;
  final bool natureAmbience;
  final bool subtleGlow;
  final bool showQuotePanel;
  final bool showCardArtwork;
  final double paperTextureOpacity;

  Color get primaryColor => Color(primaryColorValue);
  Color get accentColor => Color(accentColorValue);

  static const List<({String label, String asset})> bundledWallpapers = [
    (label: 'Ocean Sunset', asset: 'assets/themes/custom/backgrounds/ocean_sunset.webp'),
    (label: 'Aurora Sky', asset: 'assets/themes/custom/backgrounds/aurora.webp'),
    (label: 'Cherry Blossom', asset: 'assets/themes/custom/backgrounds/blossom.webp'),
    (label: 'Quiet Forest', asset: 'assets/themes/custom/backgrounds/forest.webp'),
    (label: 'Ink Mountains', asset: 'assets/themes/custom/backgrounds/ink_mountains.webp'),
    (label: 'Lavender Dream', asset: 'assets/themes/custom/backgrounds/lavender_dream.webp'),
    (label: 'Moonlight Lake', asset: 'assets/themes/custom/backgrounds/moonlight.webp'),
    (label: 'Porcelain Poetry', asset: 'assets/themes/custom/backgrounds/porcelain_poetry.webp'),
    (label: 'Rose Sanctuary', asset: 'assets/themes/custom/backgrounds/rose_sanctuary.webp'),
    (label: 'Silk Road', asset: 'assets/themes/custom/backgrounds/silk_road.webp'),
    (label: 'Snow Peaks', asset: 'assets/themes/custom/backgrounds/snow_mountains.webp'),
    (label: 'Starfield', asset: 'assets/themes/custom/backgrounds/starfield.webp'),
    (label: 'Golden Sunrise', asset: 'assets/themes/custom/backgrounds/sunrise.webp'),
    (label: 'Tea House', asset: 'assets/themes/custom/backgrounds/tea_house.webp'),
  ];

  static const List<int> colorSwatches = [
    0xFF7C3AED, // Royal Violet
    0xFF0EA5E9, // Sky Crystal
    0xFF10B981, // Jade Emerald
    0xFF0D9488, // Deep Teal
    0xFFEC4899, // Rose Blossom
    0xFFF59E0B, // Honey Amber
    0xFF8B4513, // Cognac Leather
    0xFF334155, // Slate Ink
  ];

  MyWorldConfig copyWith({
    String? name,
    String? wallpaperAsset,
    String? customPhotoPath,
    bool clearCustomPhoto = false,
    int? primaryColorValue,
    int? accentColorValue,
    MyWorldTypographyStyle? typography,
    SanctuaryThemeId? moodPack,
    MyWorldSurfaceMaterial? surfaceMaterial,
    MyWorldDockStyle? dockStyle,
    bool? ambientMotion,
    bool? writingSounds,
    bool? natureAmbience,
    bool? subtleGlow,
    bool? showQuotePanel,
    bool? showCardArtwork,
    double? paperTextureOpacity,
  }) {
    return MyWorldConfig(
      name: name ?? this.name,
      wallpaperAsset: wallpaperAsset ?? this.wallpaperAsset,
      customPhotoPath:
          clearCustomPhoto ? null : (customPhotoPath ?? this.customPhotoPath),
      primaryColorValue: primaryColorValue ?? this.primaryColorValue,
      accentColorValue: accentColorValue ?? this.accentColorValue,
      typography: typography ?? this.typography,
      moodPack: moodPack ?? this.moodPack,
      surfaceMaterial: surfaceMaterial ?? this.surfaceMaterial,
      dockStyle: dockStyle ?? this.dockStyle,
      ambientMotion: ambientMotion ?? this.ambientMotion,
      writingSounds: writingSounds ?? this.writingSounds,
      natureAmbience: natureAmbience ?? this.natureAmbience,
      subtleGlow: subtleGlow ?? this.subtleGlow,
      showQuotePanel: showQuotePanel ?? this.showQuotePanel,
      showCardArtwork: showCardArtwork ?? this.showCardArtwork,
      paperTextureOpacity: paperTextureOpacity ?? this.paperTextureOpacity,
    );
  }

  Map<String, dynamic> toJson() => {
        'schemaVersion': 1,
        'name': name,
        'wallpaperAsset': wallpaperAsset,
        'customPhotoPath': customPhotoPath,
        'primaryColorValue': primaryColorValue,
        'accentColorValue': accentColorValue,
        'typography': typography.name,
        'moodPack': moodPack.id,
        'surfaceMaterial': surfaceMaterial.name,
        'dockStyle': dockStyle.name,
        'ambientMotion': ambientMotion,
        'writingSounds': writingSounds,
        'natureAmbience': natureAmbience,
        'subtleGlow': subtleGlow,
        'showQuotePanel': showQuotePanel,
        'showCardArtwork': showCardArtwork,
        'paperTextureOpacity': paperTextureOpacity,
      };

  String toPrettyJson() => const JsonEncoder.withIndent('  ').convert(toJson());

  /// Safe, validated decoder — never throws on corrupt imports, always falls
  /// back to accessible defaults.
  factory MyWorldConfig.fromJson(Map<String, dynamic> json) {
    MyWorldTypographyStyle typo = MyWorldTypographyStyle.serif;
    MyWorldSurfaceMaterial mat = MyWorldSurfaceMaterial.frostedGlass;
    MyWorldDockStyle dock = MyWorldDockStyle.floatingPill;

    try {
      if (json['typography'] is String) {
        typo = MyWorldTypographyStyle.values
            .byName(json['typography'] as String);
      }
    } catch (_) {}
    try {
      if (json['surfaceMaterial'] is String) {
        mat = MyWorldSurfaceMaterial.values
            .byName(json['surfaceMaterial'] as String);
      }
    } catch (_) {}
    try {
      if (json['dockStyle'] is String) {
        dock = MyWorldDockStyle.values.byName(json['dockStyle'] as String);
      }
    } catch (_) {}

    final validAssets = bundledWallpapers.map((e) => e.asset).toSet();
    final rawWallpaper = json['wallpaperAsset'] as String?;
    final safeWallpaper =
        (rawWallpaper != null && validAssets.contains(rawWallpaper))
            ? rawWallpaper
            : bundledWallpapers.first.asset;

    final rawPack = SanctuaryThemeId.fromString(json['moodPack'] as String?);
    final safeMoodPack = (rawPack == SanctuaryThemeId.classic ||
            rawPack == SanctuaryThemeId.myWorld)
        ? SanctuaryThemeId.storybook
        : rawPack;

    return MyWorldConfig(
      name: (json['name'] as String?)?.trim().isNotEmpty == true
          ? (json['name'] as String).trim()
          : 'My Personal Sanctuary',
      wallpaperAsset: safeWallpaper,
      customPhotoPath: json['customPhotoPath'] as String?,
      primaryColorValue:
          (json['primaryColorValue'] as num?)?.toInt() ?? 0xFF7C3AED,
      accentColorValue:
          (json['accentColorValue'] as num?)?.toInt() ?? 0xFFEC4899,
      typography: typo,
      moodPack: safeMoodPack,
      surfaceMaterial: mat,
      dockStyle: dock,
      ambientMotion: (json['ambientMotion'] as bool?) ?? true,
      writingSounds: (json['writingSounds'] as bool?) ?? false,
      natureAmbience: (json['natureAmbience'] as bool?) ?? false,
      subtleGlow: (json['subtleGlow'] as bool?) ?? true,
      showQuotePanel: (json['showQuotePanel'] as bool?) ?? true,
      showCardArtwork: (json['showCardArtwork'] as bool?) ?? true,
      paperTextureOpacity:
          ((json['paperTextureOpacity'] as num?)?.toDouble() ?? 0.25)
              .clamp(0.0, 0.7),
    );
  }
}
