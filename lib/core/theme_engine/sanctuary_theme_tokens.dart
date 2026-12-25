import 'package:flutter/material.dart';

import 'my_world_config.dart';
import 'sanctuary_theme_id.dart';

/// Surface / card aesthetic signature for each Personal Sanctuary.
enum SanctuaryCardStyle {
  classic,
  storybookBookRings,
  typewriterParchment,
  jadeXuanScroll,
  etherealOpticalGlass,
}

/// Primary CTA button style on the Timeline screen.
enum SanctuaryWriteButtonStyle {
  classicFab,
  cognacLeatherCapsule,
  brassTypewriterBar,
  carvedJadeCapsule,
  luminousGlassCapsule,
}

/// Color tokens for a single Day or Night variant of a Sanctuary theme.
class SanctuaryColorTokens {
  const SanctuaryColorTokens({
    required this.background,
    required this.surface,
    required this.surfaceSecondary,
    required this.border,
    required this.ornamentGold,
    required this.primaryAccent,
    required this.deepAccent,
    required this.textPrimary,
    required this.textSecondary,
    required this.dockStart,
    required this.dockEnd,
    required this.dockActivePill,
    required this.dockActiveForeground,
    required this.heroTextColor,
    required this.heroScrimTop,
    required this.heroScrimBottom,
    required this.isGlass,
  });

  final Color background;
  final Color surface;
  final Color surfaceSecondary;
  final Color border;
  final Color ornamentGold;
  final Color primaryAccent;
  final Color deepAccent;
  final Color textPrimary;
  final Color textSecondary;
  final Color dockStart;
  final Color dockEnd;
  final Color dockActivePill;
  final Color dockActiveForeground;
  final Color heroTextColor;
  final Color heroScrimTop;
  final Color heroScrimBottom;
  final bool isGlass;
}

/// Local asset bundle mapping for a Sanctuary theme.
class SanctuaryAssets {
  const SanctuaryAssets({
    required this.heroDay,
    required this.heroNight,
    required this.paperTextureDay,
    required this.paperTextureNight,
    required this.moodAssets,
    required this.entryArtPool,
    this.customPhotoPath,
    this.leatherTexture,
    this.cornerDecoration,
    this.featherDecoration,
    this.quoteSketch,
    this.safinaMascot,
  });

  final String heroDay;
  final String heroNight;
  final String? customPhotoPath;
  final String paperTextureDay;
  final String paperTextureNight;
  final Map<String, String> moodAssets;
  final List<String> entryArtPool;
  final String? leatherTexture;
  final String? cornerDecoration;
  final String? featherDecoration;
  final String? quoteSketch;
  final String? safinaMascot;

  String heroFor(bool isNight) => isNight ? heroNight : heroDay;
  String paperFor(bool isNight) => isNight ? paperTextureNight : paperTextureDay;

  /// Resolves an illustrated mood asset for a mood name with clean fallback
  /// to the shared illustrated mood pack.
  String moodAssetFor(String moodName) {
    final key = _canonicalMoodKey(moodName);
    return moodAssets[key] ??
        'assets/themes/shared/moods/$key.webp';
  }

  /// Deterministically maps any entry ID to a stable local scenic illustration
  /// so cards never flicker or change artwork across rebuilds/restarts.
  String entryArtFor(String entryId) {
    if (entryArtPool.isEmpty) {
      return 'assets/themes/storybook/entry_art/peaceful_evening.webp';
    }
    var hash = 0;
    for (final code in entryId.codeUnits) {
      hash = (hash * 31 + code) & 0x7fffffff;
    }
    return entryArtPool[hash % entryArtPool.length];
  }

  static String _canonicalMoodKey(String raw) {
    final lower = raw.trim().toLowerCase();
    if (lower.contains('happy') || lower.contains('joy') || lower.contains('cheer')) {
      return 'happy';
    }
    if (lower.contains('calm') || lower.contains('peace') || lower.contains('serene') || lower.contains('relax')) {
      return 'calm';
    }
    if (lower.contains('sad') || lower.contains('down') || lower.contains('blue') || lower.contains('melanch')) {
      return 'sad';
    }
    if (lower.contains('tired') || lower.contains('sleep') || lower.contains('exhaust') || lower.contains('drain')) {
      return 'tired';
    }
    if (lower.contains('love') || lower.contains('warm') || lower.contains('affection') || lower.contains('heart')) {
      return 'loved';
    }
    if (lower.contains('grate') || lower.contains('thank')) return 'grateful';
    if (lower.contains('anxi') || lower.contains('stress') || lower.contains('worr')) return 'anxious';
    if (lower.contains('angr') || lower.contains('frustrat') || lower.contains('mad')) return 'angry';
    if (lower.contains('hope')) return 'hopeful';
    if (lower.contains('inspir') || lower.contains('creat')) return 'inspired';
    if (lower.contains('confus')) return 'confused';
    return 'calm';
  }
}

/// Complete definition of one Dear Diary Personal Sanctuary theme.
class SanctuaryThemeDefinition {
  const SanctuaryThemeDefinition({
    required this.id,
    required this.dayTokens,
    required this.nightTokens,
    required this.assets,
    required this.cardStyle,
    required this.writeButtonStyle,
    required this.headingFontFamily,
    required this.bodyFontFamily,
    required this.quoteText,
    required this.writeCtaLabel,
    required this.safinaSubtitle,
    required this.calendarSubtitle,
    required this.moreSubtitle,
    this.myWorldConfig,
  });

  final SanctuaryThemeId id;
  final SanctuaryColorTokens dayTokens;
  final SanctuaryColorTokens nightTokens;
  final SanctuaryAssets assets;
  final SanctuaryCardStyle cardStyle;
  final SanctuaryWriteButtonStyle writeButtonStyle;
  final String? headingFontFamily;
  final String? bodyFontFamily;
  final String quoteText;
  final String writeCtaLabel;
  final String safinaSubtitle;
  final String calendarSubtitle;
  final String moreSubtitle;
  final MyWorldConfig? myWorldConfig;

  SanctuaryColorTokens tokensFor(bool isNight) =>
      isNight ? nightTokens : dayTokens;
}

/// Central Theme Registry mapping every [SanctuaryThemeId] to its full visual
/// specification (Day + Night tokens, isolated assets, typography, card styles).
abstract final class SanctuaryThemeRegistry {
  static SanctuaryThemeDefinition resolve(
    SanctuaryThemeId id, {
    MyWorldConfig myWorld = const MyWorldConfig(),
  }) {
    return switch (id) {
      SanctuaryThemeId.classic => classic,
      SanctuaryThemeId.storybook => storybook,
      SanctuaryThemeId.typewriter => typewriter,
      SanctuaryThemeId.jadeSerenity => jadeSerenity,
      SanctuaryThemeId.etherealGlass => etherealGlass,
      SanctuaryThemeId.myWorld => buildMyWorld(myWorld),
    };
  }

  // ── 1. CLASSIC (Existing Dear Diary Fallback) ────────────────────────
  static const SanctuaryThemeDefinition classic = SanctuaryThemeDefinition(
    id: SanctuaryThemeId.classic,
    cardStyle: SanctuaryCardStyle.classic,
    writeButtonStyle: SanctuaryWriteButtonStyle.classicFab,
    headingFontFamily: 'serif',
    bodyFontFamily: null,
    quoteText: 'Every day is a new page in your story.',
    writeCtaLabel: 'Write Today\'s Entry',
    safinaSubtitle: 'Your gentle AI companion for reflection.',
    calendarSubtitle: 'Your Journal Calendar',
    moreSubtitle: 'Explore your journal library & settings',
    dayTokens: SanctuaryColorTokens(
      background: Color(0xFFFDFBF7),
      surface: Color(0xFFF7F3E9),
      surfaceSecondary: Color(0xFFFFF6E4),
      border: Color(0xFFE6DEC9),
      ornamentGold: Color(0xFFD4AF37),
      primaryAccent: Color(0xFF8B4513),
      deepAccent: Color(0xFF663916),
      textPrimary: Color(0xFF2D241E),
      textSecondary: Color(0xFF6B5E54),
      dockStart: Color(0xFFFFFCF7),
      dockEnd: Color(0xFFF3EAD9),
      dockActivePill: Color(0xFFF0D7AC),
      dockActiveForeground: Color(0xFF663916),
      heroTextColor: Color(0xFF2D241E),
      heroScrimTop: Color(0x00000000),
      heroScrimBottom: Color(0xFFFDFBF7),
      isGlass: false,
    ),
    nightTokens: SanctuaryColorTokens(
      background: Color(0xFF1C1917),
      surface: Color(0xFF292524),
      surfaceSecondary: Color(0xFF231F1C),
      border: Color(0xFF44403C),
      ornamentGold: Color(0xFFD4AF37),
      primaryAccent: Color(0xFFD97706),
      deepAccent: Color(0xFF92400E),
      textPrimary: Color(0xFFF5F5F4),
      textSecondary: Color(0xFFA8A29E),
      dockStart: Color(0xFF28231E),
      dockEnd: Color(0xFF191613),
      dockActivePill: Color(0x44D97706),
      dockActiveForeground: Color(0xFFFBBF24),
      heroTextColor: Color(0xFFF8FAFC),
      heroScrimTop: Color(0x66000000),
      heroScrimBottom: Color(0xFF1C1917),
      isGlass: false,
    ),
    assets: _classicAssets,
  );

  static const SanctuaryAssets _classicAssets = SanctuaryAssets(
    heroDay: 'assets/themes/classic/headers/hero_day.webp',
    heroNight: 'assets/themes/classic/headers/hero_night.webp',
    paperTextureDay: 'assets/themes/storybook/textures/parchment_tile.webp',
    paperTextureNight: 'assets/themes/storybook/textures/parchment_tile.webp',
    leatherTexture: 'assets/themes/storybook/textures/leather_tile.webp',
    moodAssets: {
      'happy': 'assets/themes/storybook/moods/happy.webp',
      'calm': 'assets/themes/storybook/moods/calm.webp',
      'sad': 'assets/themes/storybook/moods/sad.webp',
      'tired': 'assets/themes/storybook/moods/tired.webp',
      'loved': 'assets/themes/storybook/moods/loved.webp',
    },
    entryArtPool: [
      'assets/themes/classic/headers/hero_day.webp',
      'assets/themes/classic/headers/hero_night.webp',
    ],
  );

  // ── 2. STORYBOOK (Primary Illustrated Personal Sanctuary) ────────────
  static const SanctuaryAssets _storybookAssets = SanctuaryAssets(
    heroDay: 'assets/themes/storybook/headers/hero_day.webp',
    heroNight: 'assets/themes/storybook/headers/hero_night.webp',
    paperTextureDay: 'assets/themes/storybook/textures/parchment_tile.webp',
    paperTextureNight: 'assets/themes/storybook/textures/parchment_tile.webp',
    leatherTexture: 'assets/themes/storybook/textures/leather_tile.webp',
    cornerDecoration: 'assets/themes/storybook/decorations/flowering_branch.webp',
    featherDecoration: 'assets/themes/storybook/decorations/golden_feather.webp',
    quoteSketch: 'assets/themes/storybook/decorations/mountain_sketch.webp',
    safinaMascot: 'assets/themes/storybook/decorations/hanging_lantern.webp',
    moodAssets: {
      'happy': 'assets/themes/storybook/moods/happy.webp',
      'calm': 'assets/themes/storybook/moods/calm.webp',
      'sad': 'assets/themes/storybook/moods/sad.webp',
      'tired': 'assets/themes/storybook/moods/tired.webp',
      'loved': 'assets/themes/storybook/moods/loved.webp',
    },
    entryArtPool: [
      'assets/themes/storybook/entry_art/peaceful_evening.webp',
      'assets/themes/storybook/entry_art/morning_tea.webp',
      'assets/themes/storybook/entry_art/little_cottage.webp',
      'assets/themes/storybook/entry_art/quiet_forest.webp',
    ],
  );

  static const SanctuaryThemeDefinition storybook = SanctuaryThemeDefinition(
    id: SanctuaryThemeId.storybook,
    cardStyle: SanctuaryCardStyle.storybookBookRings,
    writeButtonStyle: SanctuaryWriteButtonStyle.cognacLeatherCapsule,
    headingFontFamily: 'serif',
    bodyFontFamily: null,
    quoteText: '“Every day is a new page in your story.”',
    writeCtaLabel: 'Write a new page',
    safinaSubtitle: 'Your gentle guide for reflection.',
    calendarSubtitle: 'Your Journey',
    moreSubtitle: 'Customize your diary sanctuary',
    dayTokens: SanctuaryColorTokens(
      background: Color(0xFFFDFBF7),
      surface: Color(0xFFF7F3E9),
      surfaceSecondary: Color(0xFFFFF6E4),
      border: Color(0xFFE6DEC9),
      ornamentGold: Color(0xFFD4AF37),
      primaryAccent: Color(0xFF8B4513),
      deepAccent: Color(0xFF663916),
      textPrimary: Color(0xFF2D241E),
      textSecondary: Color(0xFF6B5E54),
      dockStart: Color(0xFFFFFCF7),
      dockEnd: Color(0xFFF3EAD9),
      dockActivePill: Color(0xFFF2D6A7),
      dockActiveForeground: Color(0xFF5A3114),
      heroTextColor: Color(0xFF3E2615),
      heroScrimTop: Color(0x55FFF9EC),
      heroScrimBottom: Color(0xFFFDFBF7),
      isGlass: false,
    ),
    nightTokens: SanctuaryColorTokens(
      background: Color(0xFF1C1917),
      surface: Color(0xFF292524),
      surfaceSecondary: Color(0xFF231F1D),
      border: Color(0xFF574A3E),
      ornamentGold: Color(0xFFD4AF37),
      primaryAccent: Color(0xFFD97706),
      deepAccent: Color(0xFF92400E),
      textPrimary: Color(0xFFF8FAFC),
      textSecondary: Color(0xFFA8A29E),
      dockStart: Color(0xFF2B241E),
      dockEnd: Color(0xFF1A1613),
      dockActivePill: Color(0x4DD4AF37),
      dockActiveForeground: Color(0xFFF4C76B),
      heroTextColor: Color(0xFFFFF7E6),
      heroScrimTop: Color(0x770B0F17),
      heroScrimBottom: Color(0xFF1C1917),
      isGlass: false,
    ),
    assets: _storybookAssets,
  );

  // ── 3. THE TYPEWRITER (1940s Antique Literary Study) ─────────────────
  static const SanctuaryThemeDefinition typewriter = SanctuaryThemeDefinition(
    id: SanctuaryThemeId.typewriter,
    cardStyle: SanctuaryCardStyle.typewriterParchment,
    writeButtonStyle: SanctuaryWriteButtonStyle.brassTypewriterBar,
    headingFontFamily: 'serif',
    bodyFontFamily: 'monospace',
    quoteText: '“Some thoughts deserve to be written the old-fashioned way.”',
    writeCtaLabel: 'Load a fresh sheet',
    safinaSubtitle: 'Your gentle guide for reflection.',
    calendarSubtitle: 'Your Journey',
    moreSubtitle: 'Customize your study experience',
    dayTokens: SanctuaryColorTokens(
      background: Color(0xFFF4E8CF),
      surface: Color(0xFFEDE0C4),
      surfaceSecondary: Color(0xFFF8EFE0),
      border: Color(0xFFCBB48E),
      ornamentGold: Color(0xFFA67C45),
      primaryAccent: Color(0xFF754C32),
      deepAccent: Color(0xFF3D281A),
      textPrimary: Color(0xFF302820),
      textSecondary: Color(0xFF6B5A48),
      dockStart: Color(0xFFF7ECD6),
      dockEnd: Color(0xFFE7D6B5),
      dockActivePill: Color(0xFFD9BE91),
      dockActiveForeground: Color(0xFF302820),
      heroTextColor: Color(0xFFF8EEDB),
      heroScrimTop: Color(0x88171512),
      heroScrimBottom: Color(0xFFF4E8CF),
      isGlass: false,
    ),
    nightTokens: SanctuaryColorTokens(
      background: Color(0xFF171512),
      surface: Color(0xFF24201B),
      surfaceSecondary: Color(0xFF2D2720),
      border: Color(0xFF564736),
      ornamentGold: Color(0xFFC59B57),
      primaryAccent: Color(0xFFA67C45),
      deepAccent: Color(0xFF754C32),
      textPrimary: Color(0xFFF4E8CF),
      textSecondary: Color(0xFFA89882),
      dockStart: Color(0xFF25201A),
      dockEnd: Color(0xFF16130F),
      dockActivePill: Color(0x4DA67C45),
      dockActiveForeground: Color(0xFFE5C185),
      heroTextColor: Color(0xFFF4E8CF),
      heroScrimTop: Color(0x99120F0C),
      heroScrimBottom: Color(0xFF171512),
      isGlass: false,
    ),
    assets: SanctuaryAssets(
      heroDay: 'assets/themes/typewriter/headers/hero_day.webp',
      heroNight: 'assets/themes/typewriter/headers/hero_night.webp',
      paperTextureDay: 'assets/themes/typewriter/textures/aged_paper.webp',
      paperTextureNight: 'assets/themes/typewriter/textures/wood_dark.webp',
      leatherTexture: 'assets/themes/typewriter/textures/leather_cognac.webp',
      cornerDecoration: 'assets/themes/typewriter/decorations/wax_seal.webp',
      featherDecoration: 'assets/themes/typewriter/decorations/quill_pen.webp',
      quoteSketch: 'assets/themes/typewriter/decorations/brass_lamp.webp',
      safinaMascot: 'assets/themes/typewriter/decorations/brass_lamp.webp',
      moodAssets: {
        'happy': 'assets/themes/typewriter/moods/happy.webp',
        'calm': 'assets/themes/typewriter/moods/calm.webp',
        'sad': 'assets/themes/typewriter/moods/sad.webp',
        'tired': 'assets/themes/typewriter/moods/tired.webp',
        'loved': 'assets/themes/typewriter/moods/loved.webp',
      },
      entryArtPool: [
        'assets/themes/typewriter/entry_art/quiet_library.webp',
        'assets/themes/typewriter/entry_art/rainy_window.webp',
        'assets/themes/typewriter/entry_art/street_lantern.webp',
      ],
    ),
  );

  // ── 4. JADE SERENITY (Song-Dynasty Shan Shui & Calligraphy) ──────────
  static const SanctuaryThemeDefinition jadeSerenity = SanctuaryThemeDefinition(
    id: SanctuaryThemeId.jadeSerenity,
    cardStyle: SanctuaryCardStyle.jadeXuanScroll,
    writeButtonStyle: SanctuaryWriteButtonStyle.carvedJadeCapsule,
    headingFontFamily: 'serif',
    bodyFontFamily: null,
    quoteText: '“Like water through mountains, let your thoughts flow freely.”',
    writeCtaLabel: 'Unroll Xuan scroll',
    safinaSubtitle: 'Your gentle guide for reflection.',
    calendarSubtitle: 'Your Journey',
    moreSubtitle: 'Customize your serene sanctuary',
    dayTokens: SanctuaryColorTokens(
      background: Color(0xFFF3F6F1),
      surface: Color(0xFFFAFBF8),
      surfaceSecondary: Color(0xFFE7F0E9),
      border: Color(0xFFC3D7CB),
      ornamentGold: Color(0xFFC59B57),
      primaryAccent: Color(0xFF2E6857),
      deepAccent: Color(0xFF1F362D),
      textPrimary: Color(0xFF1F362D),
      textSecondary: Color(0xFF536E63),
      dockStart: Color(0xFFF6FAF6),
      dockEnd: Color(0xFFE4EFE7),
      dockActivePill: Color(0xFF2E6857),
      dockActiveForeground: Color(0xFFFFFFFF),
      heroTextColor: Color(0xFF1F362D),
      heroScrimTop: Color(0x44F3F6F1),
      heroScrimBottom: Color(0xFFF3F6F1),
      isGlass: false,
    ),
    nightTokens: SanctuaryColorTokens(
      background: Color(0xFF0E1915),
      surface: Color(0xFF162721),
      surfaceSecondary: Color(0xFF1D322B),
      border: Color(0xFF2E4D42),
      ornamentGold: Color(0xFFD4AF6A),
      primaryAccent: Color(0xFF5FA890),
      deepAccent: Color(0xFF2E6857),
      textPrimary: Color(0xFFF0F7F4),
      textSecondary: Color(0xFF9BB8AD),
      dockStart: Color(0xFF182A23),
      dockEnd: Color(0xFF0F1B17),
      dockActivePill: Color(0xFF2E6857),
      dockActiveForeground: Color(0xFFF0F7F4),
      heroTextColor: Color(0xFFF0F7F4),
      heroScrimTop: Color(0x770E1915),
      heroScrimBottom: Color(0xFF0E1915),
      isGlass: false,
    ),
    assets: SanctuaryAssets(
      heroDay: 'assets/themes/jade_serenity/headers/hero_day.webp',
      heroNight: 'assets/themes/jade_serenity/headers/hero_night.webp',
      paperTextureDay: 'assets/themes/jade_serenity/textures/xuan_paper.webp',
      paperTextureNight: 'assets/themes/jade_serenity/textures/dark_ink_paper.webp',
      leatherTexture: 'assets/themes/jade_serenity/textures/carved_jade.webp',
      cornerDecoration: 'assets/themes/jade_serenity/decorations/bamboo_branch.webp',
      featherDecoration: 'assets/themes/jade_serenity/decorations/lotus_flower.webp',
      quoteSketch: 'assets/themes/jade_serenity/decorations/ornamental_cloud.webp',
      safinaMascot: 'assets/themes/jade_serenity/decorations/lotus_flower.webp',
      moodAssets: {
        'happy': 'assets/themes/jade_serenity/moods/happy.webp',
        'calm': 'assets/themes/jade_serenity/moods/calm.webp',
        'sad': 'assets/themes/jade_serenity/moods/sad.webp',
        'tired': 'assets/themes/jade_serenity/moods/tired.webp',
        'loved': 'assets/themes/jade_serenity/moods/loved.webp',
      },
      entryArtPool: [
        'assets/themes/jade_serenity/entry_art/quiet_pavilion.webp',
        'assets/themes/jade_serenity/entry_art/stone_bridge.webp',
        'assets/themes/jade_serenity/entry_art/crane_landscape.webp',
      ],
    ),
  );

  // ── 5. ETHEREAL GLASS (Complete Frosted Glassmorphism — ethereal_glass.png) ──
  static const SanctuaryThemeDefinition etherealGlass =
      SanctuaryThemeDefinition(
    id: SanctuaryThemeId.etherealGlass,
    cardStyle: SanctuaryCardStyle.etherealOpticalGlass,
    writeButtonStyle: SanctuaryWriteButtonStyle.luminousGlassCapsule,
    headingFontFamily: 'serif',
    bodyFontFamily: null,
    quoteText: '“Clarity in every thought. Space for every emotion.”',
    writeCtaLabel: 'Begin a new thought',
    safinaSubtitle: 'Your gentle guide for reflection.',
    calendarSubtitle: 'Your Journey',
    moreSubtitle: 'Customize your glass sanctuary',
    dayTokens: SanctuaryColorTokens(
      background: Color(0xFFE6E4FA),
      surface: Color(0x9EF8FAFC),
      surfaceSecondary: Color(0x9CE2E8F0),
      border: Color(0xE6FFFFFF),
      ornamentGold: Color(0xFF06B6D4),
      primaryAccent: Color(0xFF885CF6),
      deepAccent: Color(0xFFEC4899),
      textPrimary: Color(0xFF0F172A),
      textSecondary: Color(0xFF475569),
      dockStart: Color(0xCCF8FAFC),
      dockEnd: Color(0xB8E2E8F0),
      dockActivePill: Color(0xFF885CF6),
      dockActiveForeground: Color(0xFFFFFFFF),
      heroTextColor: Color(0xFFFFFFFF),
      heroScrimTop: Color(0x5A2E1065),
      heroScrimBottom: Color(0xFFE6E4FA),
      isGlass: true,
    ),
    nightTokens: SanctuaryColorTokens(
      background: Color(0xFF0C0F24),
      surface: Color(0x8A1E2246),
      surfaceSecondary: Color(0x80272B56),
      border: Color(0x66E2E8F0),
      ornamentGold: Color(0xFF06B6D4),
      primaryAccent: Color(0xFF885CF6),
      deepAccent: Color(0xFFEC4899),
      textPrimary: Color(0xFFF8FAFC),
      textSecondary: Color(0xFFCBD5E1),
      dockStart: Color(0xBA1E2246),
      dockEnd: Color(0xCC121530),
      dockActivePill: Color(0xFF885CF6),
      dockActiveForeground: Color(0xFFFFFFFF),
      heroTextColor: Color(0xFFFFFFFF),
      heroScrimTop: Color(0x7A090B1A),
      heroScrimBottom: Color(0xFF0C0F24),
      isGlass: true,
    ),
    assets: SanctuaryAssets(
      heroDay: 'assets/themes/ethereal_glass/headers/hero_day.webp',
      heroNight: 'assets/themes/ethereal_glass/headers/hero_night.webp',
      paperTextureDay:
          'assets/themes/ethereal_glass/textures/frosted_glass_tile.webp',
      paperTextureNight:
          'assets/themes/ethereal_glass/textures/frosted_glass_tile.webp',
      cornerDecoration:
          'assets/themes/ethereal_glass/decorations/crystal_butterfly.webp',
      featherDecoration:
          'assets/themes/ethereal_glass/decorations/glass_lotus.webp',
      quoteSketch:
          'assets/themes/ethereal_glass/decorations/crystal_cluster.webp',
      safinaMascot:
          'assets/themes/ethereal_glass/decorations/glass_lotus.webp',
      moodAssets: {
        'happy': 'assets/themes/ethereal_glass/moods/happy.webp',
        'calm': 'assets/themes/ethereal_glass/moods/calm.webp',
        'sad': 'assets/themes/ethereal_glass/moods/sad.webp',
        'tired': 'assets/themes/ethereal_glass/moods/tired.webp',
        'loved': 'assets/themes/ethereal_glass/moods/loved.webp',
      },
      entryArtPool: [
        'assets/themes/ethereal_glass/entry_art/twilight_lake.webp',
        'assets/themes/ethereal_glass/entry_art/floating_lotus.webp',
        'assets/themes/ethereal_glass/entry_art/aurora_sky.webp',
      ],
    ),
  );

  // ── 6. MY WORLD (User-Customized Sanctuary Studio) ───────────────────
  static SanctuaryThemeDefinition buildMyWorld(MyWorldConfig cfg) {
    final primary = cfg.primaryColor;
    final accent = cfg.accentColor;
    final isGlass =
        cfg.surfaceMaterial == MyWorldSurfaceMaterial.frostedGlass;
    final moodPackDef = switch (cfg.moodPack) {
      SanctuaryThemeId.typewriter => typewriter,
      SanctuaryThemeId.jadeSerenity => jadeSerenity,
      SanctuaryThemeId.etherealGlass => etherealGlass,
      _ => storybook,
    };

    final cardStyle = switch (cfg.surfaceMaterial) {
      MyWorldSurfaceMaterial.frostedGlass =>
        SanctuaryCardStyle.etherealOpticalGlass,
      MyWorldSurfaceMaterial.parchment =>
        SanctuaryCardStyle.storybookBookRings,
      MyWorldSurfaceMaterial.marble => SanctuaryCardStyle.jadeXuanScroll,
      MyWorldSurfaceMaterial.softClay => SanctuaryCardStyle.storybookBookRings,
      MyWorldSurfaceMaterial.darkMatte =>
        SanctuaryCardStyle.typewriterParchment,
    };

    final writeBtnStyle = isGlass
        ? SanctuaryWriteButtonStyle.luminousGlassCapsule
        : SanctuaryWriteButtonStyle.carvedJadeCapsule;

    return SanctuaryThemeDefinition(
      id: SanctuaryThemeId.myWorld,
      cardStyle: cardStyle,
      writeButtonStyle: writeBtnStyle,
      headingFontFamily: cfg.typography.fontFamily,
      bodyFontFamily: cfg.typography == MyWorldTypographyStyle.typewriter
          ? 'monospace'
          : null,
      quoteText: '“Your diary. Your rules. Your little universe.”',
      writeCtaLabel: 'Write in ${cfg.name}',
      safinaSubtitle: 'Your gentle guide for reflection.',
      calendarSubtitle: 'Your Journey',
      moreSubtitle: 'Design & tune your personal world',
      myWorldConfig: cfg,
      dayTokens: SanctuaryColorTokens(
        background: Color.lerp(const Color(0xFFF7F5FC), primary, 0.06)!,
        surface: isGlass
            ? const Color(0xCCFFFFFF)
            : Color.lerp(const Color(0xFFFFFFFF), primary, 0.04)!,
        surfaceSecondary: Color.lerp(const Color(0xFFF3F0FA), accent, 0.08)!,
        border: isGlass
            ? Colors.white
            : primary.withValues(alpha: 0.28),
        ornamentGold: accent,
        primaryAccent: primary,
        deepAccent: Color.lerp(primary, Colors.black, 0.25)!,
        textPrimary: const Color(0xFF1F1B2E),
        textSecondary: const Color(0xFF5D5770),
        dockStart: const Color(0xEEFBF9FF),
        dockEnd: Color.lerp(const Color(0xEEF2ECFA), primary, 0.08)!,
        dockActivePill: primary,
        dockActiveForeground: Colors.white,
        heroTextColor: Colors.white,
        heroScrimTop: const Color(0x66120D22),
        heroScrimBottom: Color.lerp(const Color(0xFFF7F5FC), primary, 0.06)!,
        isGlass: isGlass,
      ),
      nightTokens: SanctuaryColorTokens(
        background: Color.lerp(const Color(0xFF11101C), primary, 0.08)!,
        surface: isGlass
            ? Color.lerp(const Color(0xAA1D1B30), primary, 0.10)!
            : Color.lerp(const Color(0xFF1C1A2A), primary, 0.08)!,
        surfaceSecondary: Color.lerp(const Color(0xFF232036), accent, 0.08)!,
        border: primary.withValues(alpha: 0.35),
        ornamentGold: accent,
        primaryAccent: Color.lerp(primary, Colors.white, 0.18)!,
        deepAccent: primary,
        textPrimary: const Color(0xFFF8FAFC),
        textSecondary: const Color(0xFFB8B4CC),
        dockStart: const Color(0xDD1C1A2B),
        dockEnd: const Color(0xEE12101D),
        dockActivePill: primary,
        dockActiveForeground: Colors.white,
        heroTextColor: Colors.white,
        heroScrimTop: const Color(0x77090812),
        heroScrimBottom: Color.lerp(const Color(0xFF11101C), primary, 0.08)!,
        isGlass: isGlass,
      ),
      assets: SanctuaryAssets(
        heroDay: cfg.wallpaperAsset,
        heroNight: cfg.wallpaperAsset,
        customPhotoPath: cfg.customPhotoPath,
        paperTextureDay: cfg.surfaceMaterial.textureAsset,
        paperTextureNight: cfg.surfaceMaterial.textureAsset,
        moodAssets: moodPackDef.assets.moodAssets,
        entryArtPool: moodPackDef.assets.entryArtPool,
        cornerDecoration: moodPackDef.assets.cornerDecoration,
        featherDecoration: moodPackDef.assets.featherDecoration,
        quoteSketch: moodPackDef.assets.quoteSketch,
        safinaMascot: moodPackDef.assets.safinaMascot,
      ),
    );
  }
}
