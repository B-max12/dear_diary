import 'package:flutter/material.dart';

enum AppFontScale {
  small('Small', 0.90),
  medium('Medium', 1.00),
  large('Large', 1.12),
  extraLarge('Extra Large', 1.24);

  const AppFontScale(this.label, this.factor);
  final String label;
  final double factor;
}

enum AppFontFamilyOption {
  serif('Classic Serif', 'serif'),
  sans('Clean Sans', null),
  mono('Typewriter Mono', 'monospace'),
  cursive('Handwritten Script', 'cursive');

  const AppFontFamilyOption(this.label, this.fontFamily);
  final String label;
  final String? fontFamily;
}

enum AppFontWeightOption {
  light('Light (300)', FontWeight.w300),
  regular('Regular (400)', FontWeight.w400),
  medium('Medium (500)', FontWeight.w500),
  semiBold('Semi-Bold (600)', FontWeight.w600);

  const AppFontWeightOption(this.label, this.weight);
  final String label;
  final FontWeight weight;
}

enum AppIconStyle {
  custom01('Icon 1', '🎨', Color(0xFF8C5328), 'assets/app_icons/icon_01.png'),
  custom02('Icon 2', '🎨', Color(0xFF6B4C35), 'assets/app_icons/icon_02.png'),
  custom03('Icon 3', '🎨', Color(0xFF5A3E2B), 'assets/app_icons/icon_03.png'),
  custom04('Icon 4', '🎨', Color(0xFF7A5230), 'assets/app_icons/icon_04.png'),
  custom05('Icon 5', '🎨', Color(0xFF3E6B52), 'assets/app_icons/icon_05.png'),
  custom06('Icon 6', '🎨', Color(0xFF2D5A47), 'assets/app_icons/icon_06.png'),
  custom07('Icon 7', '🎨', Color(0xFF4A7B63), 'assets/app_icons/icon_07.png'),
  custom08('Icon 8', '🎨', Color(0xFF2E5266), 'assets/app_icons/icon_08.png'),
  custom09('Icon 9', '🎨', Color(0xFF3B4D7A), 'assets/app_icons/icon_09.png'),
  custom10('Icon 10', '🎨', Color(0xFF4C3B7A), 'assets/app_icons/icon_10.png'),
  custom11('Icon 11', '🎨', Color(0xFF6A3E7A), 'assets/app_icons/icon_11.png'),
  custom12('Icon 12', '🎨', Color(0xFF8C3B5A), 'assets/app_icons/icon_12.png'),
  custom13('Icon 13', '🎨', Color(0xFFA64B3A), 'assets/app_icons/icon_13.png'),
  custom14('Icon 14', '🎨', Color(0xFFB87333), 'assets/app_icons/icon_14.png'),
  custom15('Icon 15', '🎨', Color(0xFFC59B2B), 'assets/app_icons/icon_15.png');

  const AppIconStyle(this.label, this.emoji, this.accentColor, [this.previewAsset]);
  final String label;
  final String emoji;
  final Color accentColor;
  final String? previewAsset;
}

enum MediaSyncPolicy {
  wifiOnly('Wi-Fi Only', 'Upload photos, audio & docs only on Wi-Fi'),
  wifiAndMobile('Wi-Fi & Mobile Data', 'Sync all media over any connection'),
  textOnly('Text-Only Backup', 'Skip media uploads to save Drive quota');

  const MediaSyncPolicy(this.label, this.description);
  final String label;
  final String description;
}

enum AssetCompressionPreset {
  original('Original (100%)', 100),
  high('High (85%)', 85),
  balanced('Balanced (70%)', 70),
  compact('Compact (50%)', 50);

  const AssetCompressionPreset(this.label, this.quality);
  final String label;
  final int quality;
}

enum HomeQuickShortcut {
  gratitudeJar('gratitude_jar', 'Gratitude Jar', 'assets/custom_icons/jar.png', Color(0xFFE5A93C)),
  timeCapsules('time_capsules', 'Time Capsules', 'assets/custom_icons/letter.png', Color(0xFFD97757)),
  aiInsights('ai_insights', 'AI Insights', 'assets/custom_icons/dawn_ai.png', Color(0xFF9C6B3C)),
  visitedMap('visited_map', 'Visited Places Map', 'assets/custom_icons/location.png', Color(0xFF4CA96E)),
  studyBuddy('study_buddy', 'BunBun Study Buddy', 'assets/custom_icons/music_box.png', Color(0xFF6B8E55)),
  templates('templates', 'Guided Templates', 'assets/custom_icons/letter.png', Color(0xFF7C3AED)),
  voiceJournal('voice_journal', 'Voice Journal', 'assets/custom_icons/music.png', Color(0xFF5B7DB1)),
  waxSeal('wax_seal', 'Wax Seal Carver', 'assets/custom_icons/campfire.png', Color(0xFFA8383B)),
  relaxSounds('relax_sounds', 'Relaxing Sounds', 'assets/custom_icons/music_box.png', Color(0xFF6B8E78));

  const HomeQuickShortcut(this.id, this.label, this.iconAsset, this.accentColor);
  final String id;
  final String label;
  final String iconAsset;
  final Color accentColor;

  static const int maxActive = 4;

  static const List<String> defaultIds = [
    'gratitude_jar',
    'study_buddy',
    'time_capsules',
    'ai_insights',
  ];

  /// Legacy v6 default set used to detect untouched upgrades to v7.0.0.
  static const List<String> legacyV6DefaultIds = [
    'gratitude_jar',
    'time_capsules',
    'ai_insights',
    'visited_map',
  ];

  static HomeQuickShortcut? byId(String id) {
    for (final s in values) {
      if (s.id == id) return s;
    }
    return null;
  }
}

/// Selectable Personal Sanctuaries UI themes — all 6 are live & ready!
enum AppUiStyle {
  classicDearDiary(
    'Dear Diary Classic',
    'Your signature vintage journal with glassmorphic dock & warm parchment.',
    '📖',
    Color(0xFF8B5E3C),
    Color(0xFF2C1E14),
    isReady: true,
  ),
  villageCartoon(
    'Storybook',
    'A warm illustrated world for memories, moods, and gentle daily reflection.',
    '🏡',
    Color(0xFF8B4513),
    Color(0xFF3E2615),
    isReady: true,
  ),
  oldTypewriter(
    'The Typewriter',
    '1940s writer\'s study with GLSL curved platen paper, moving carriage & hammer.',
    '⌨️',
    Color(0xFF754C32),
    Color(0xFF24201B),
    isReady: true,
  ),
  chineseLook(
    'Jade Serenity',
    'Song-dynasty ink-wash mountains, carved jade & animated brush/quill writing.',
    '🏮',
    Color(0xFF2E6857),
    Color(0xFF142A22),
    isReady: true,
  ),
  glassmorphism(
    'Ethereal Glass',
    'Pearl-lavender optical glass panels, crystal accents & twilight calm.',
    '✨',
    Color(0xFF8B5CF6),
    Color(0xFF1E1B4B),
    isReady: true,
  ),
  polymorphism(
    'My World',
    'Design your own personal sanctuary with custom wallpapers, colors & textures.',
    '🎨',
    Color(0xFF7C3AED),
    Color(0xFF22143A),
    isReady: true,
  );

  const AppUiStyle(
    this.label,
    this.description,
    this.emoji,
    this.accentColor,
    this.surfaceTint, {
    required this.isReady,
  });

  final String label;
  final String description;
  final String emoji;
  final Color accentColor;
  final Color surfaceTint;
  final bool isReady;
}

enum LiquidGlassStyle {
  clear('Clear', 'Crisp transparent glass with bright edge highlights'),
  frost('Frosted', 'Soft luminous frosted glass'),
  smoke('Smoke', 'Smoky translucent tint for strong text legibility'),
  tinted('Tinted', 'Theme-accented translucent glass');

  const LiquidGlassStyle(this.label, this.description);
  final String label;
  final String description;
}

enum LiteModeSetting {
  off('Off', 'Full blur, glow, and ambient animations'),
  auto('Automatic', 'Simplifies blur and motion during sustained frame drops'),
  manual('On (Lite)', 'Always use crisp solid surfaces and reduced motion');

  const LiteModeSetting(this.label, this.description);
  final String label;
  final String description;
}

class AppCustomizations {
  const AppCustomizations({
    this.colorSeedValue,
    this.appIcon = AppIconStyle.custom01,
    this.customAppName = 'Dear Diary',
    this.fontScale = AppFontScale.medium,
    this.fontFamily = AppFontFamilyOption.serif,
    this.fontWeight = AppFontWeightOption.regular,
    this.dayColors = defaultDayColors,
    this.listShowTime = true,
    this.listShowWordCount = true,
    this.listShowMood = true,
    this.listShowCategory = true,
    this.listPreviewLines = 2,
    this.homeShortcuts = HomeQuickShortcut.defaultIds,
    this.mediaSyncPolicy = MediaSyncPolicy.wifiOnly,
    this.compression = AssetCompressionPreset.high,
    this.localeCode = 'system',
    this.uiStyle = AppUiStyle.classicDearDiary,
    this.onboardingCompleted = false,
    this.liquidGlassFloatingBars = true,
    this.glassStyle = LiquidGlassStyle.frost,
    this.frostedTopEdgeOnScroll = true,
    this.reduceDynamicBlur = false,
    this.lighterLiquidGlass = false,
    this.liteMode = LiteModeSetting.auto,
    this.autoLiteEngaged = false,
  });

  final int? colorSeedValue;
  final AppIconStyle appIcon;
  final String customAppName;
  final AppFontScale fontScale;
  final AppFontFamilyOption fontFamily;
  final AppFontWeightOption fontWeight;
  final Map<int, int> dayColors;
  final bool listShowTime;
  final bool listShowWordCount;
  final bool listShowMood;
  final bool listShowCategory;
  final int listPreviewLines;
  final List<String> homeShortcuts;
  final MediaSyncPolicy mediaSyncPolicy;
  final AssetCompressionPreset compression;
  final String localeCode;
  final AppUiStyle uiStyle;
  final bool onboardingCompleted;
  final bool liquidGlassFloatingBars;
  final LiquidGlassStyle glassStyle;
  final bool frostedTopEdgeOnScroll;
  final bool reduceDynamicBlur;
  final bool lighterLiquidGlass;
  final LiteModeSetting liteMode;
  final bool autoLiteEngaged;

  bool get effectiveLiteMode =>
      liteMode == LiteModeSetting.manual ||
      (liteMode == LiteModeSetting.auto && autoLiteEngaged);

  bool get shouldUseBlur =>
      liquidGlassFloatingBars && !reduceDynamicBlur && !effectiveLiteMode;

  static const List<int> colorSeedPalette = [
    0xFF8B5E3C, // Warm Leather (Default)
    0xFF4F6D7A, // Slate Blue
    0xFF3E7B52, // Botanical Sage
    0xFF9C4A3C, // Terracotta Rose
    0xFF6B4E71, // Royal Plum
    0xFFC58B2B, // Aurelia Gold
    0xFF2B6CB0, // Cobalt Ink
    0xFF0D9488, // Teal Ocean
    0xFFD97706, // Amber Autumn
    0xFFBE185D, // Berry Crimson
    0xFF4338CA, // Indigo Night
    0xFF475569, // Charcoal Slate
  ];

  /// StoryPad-inspired 7-weekday color palette (1 = Monday .. 7 = Sunday).
  static const Map<int, int> defaultDayColors = {
    1: 0xFFE5A93C, // Mon - Amber
    2: 0xFFEC4899, // Tue - Rose
    3: 0xFF22C55E, // Wed - Emerald
    4: 0xFFF97316, // Thu - Terracotta
    5: 0xFF3B82F6, // Fri - Sky
    6: 0xFF8B5CF6, // Sat - Lavender
    7: 0xFFEF4444, // Sun - Crimson
  };

  String get effectiveAppName =>
      customAppName.trim().isEmpty ? 'Dear Diary' : customAppName.trim();

  Color? get colorSeed =>
      colorSeedValue != null ? Color(colorSeedValue!) : null;

  Color dayColorFor(DateTime date) {
    final hex = dayColors[date.weekday] ?? defaultDayColors[date.weekday]!;
    return Color(hex);
  }

  AppCustomizations copyWith({
    int? colorSeedValue,
    bool clearColorSeed = false,
    AppIconStyle? appIcon,
    String? customAppName,
    AppFontScale? fontScale,
    AppFontFamilyOption? fontFamily,
    AppFontWeightOption? fontWeight,
    Map<int, int>? dayColors,
    bool? listShowTime,
    bool? listShowWordCount,
    bool? listShowMood,
    bool? listShowCategory,
    int? listPreviewLines,
    List<String>? homeShortcuts,
    MediaSyncPolicy? mediaSyncPolicy,
    AssetCompressionPreset? compression,
    String? localeCode,
    AppUiStyle? uiStyle,
    bool? onboardingCompleted,
    bool? liquidGlassFloatingBars,
    LiquidGlassStyle? glassStyle,
    bool? frostedTopEdgeOnScroll,
    bool? reduceDynamicBlur,
    bool? lighterLiquidGlass,
    LiteModeSetting? liteMode,
    bool? autoLiteEngaged,
  }) {
    return AppCustomizations(
      colorSeedValue:
          clearColorSeed ? null : (colorSeedValue ?? this.colorSeedValue),
      appIcon: appIcon ?? this.appIcon,
      customAppName: customAppName ?? this.customAppName,
      fontScale: fontScale ?? this.fontScale,
      fontFamily: fontFamily ?? this.fontFamily,
      fontWeight: fontWeight ?? this.fontWeight,
      dayColors: dayColors ?? this.dayColors,
      listShowTime: listShowTime ?? this.listShowTime,
      listShowWordCount: listShowWordCount ?? this.listShowWordCount,
      listShowMood: listShowMood ?? this.listShowMood,
      listShowCategory: listShowCategory ?? this.listShowCategory,
      listPreviewLines: listPreviewLines ?? this.listPreviewLines,
      homeShortcuts: homeShortcuts ?? this.homeShortcuts,
      mediaSyncPolicy: mediaSyncPolicy ?? this.mediaSyncPolicy,
      compression: compression ?? this.compression,
      localeCode: localeCode ?? this.localeCode,
      uiStyle: uiStyle ?? this.uiStyle,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
      liquidGlassFloatingBars:
          liquidGlassFloatingBars ?? this.liquidGlassFloatingBars,
      glassStyle: glassStyle ?? this.glassStyle,
      frostedTopEdgeOnScroll:
          frostedTopEdgeOnScroll ?? this.frostedTopEdgeOnScroll,
      reduceDynamicBlur: reduceDynamicBlur ?? this.reduceDynamicBlur,
      lighterLiquidGlass: lighterLiquidGlass ?? this.lighterLiquidGlass,
      liteMode: liteMode ?? this.liteMode,
      autoLiteEngaged: autoLiteEngaged ?? this.autoLiteEngaged,
    );
  }

  Map<String, dynamic> toJson() => {
        'colorSeedValue': colorSeedValue,
        'appIcon': appIcon.name,
        'customAppName': customAppName,
        'fontScale': fontScale.name,
        'fontFamily': fontFamily.name,
        'fontWeight': fontWeight.name,
        'dayColors': dayColors.map((k, v) => MapEntry(k.toString(), v)),
        'listShowTime': listShowTime,
        'listShowWordCount': listShowWordCount,
        'listShowMood': listShowMood,
        'listShowCategory': listShowCategory,
        'listPreviewLines': listPreviewLines,
        'homeShortcuts': homeShortcuts,
        'mediaSyncPolicy': mediaSyncPolicy.name,
        'compression': compression.name,
        'localeCode': localeCode,
        'uiStyle': uiStyle.name,
        'onboardingCompleted': onboardingCompleted,
        'liquidGlassFloatingBars': liquidGlassFloatingBars,
        'glassStyle': glassStyle.name,
        'frostedTopEdgeOnScroll': frostedTopEdgeOnScroll,
        'reduceDynamicBlur': reduceDynamicBlur,
        'lighterLiquidGlass': lighterLiquidGlass,
        'liteMode': liteMode.name,
      };

  factory AppCustomizations.fromJson(Map<String, dynamic> json) {
    AppIconStyle icon = AppIconStyle.custom01;
    AppFontScale scale = AppFontScale.medium;
    AppFontFamilyOption family = AppFontFamilyOption.serif;
    AppFontWeightOption weight = AppFontWeightOption.regular;
    MediaSyncPolicy mediaPolicy = MediaSyncPolicy.wifiOnly;
    AssetCompressionPreset comp = AssetCompressionPreset.high;
    AppUiStyle uiStyle = AppUiStyle.classicDearDiary;
    LiquidGlassStyle glassStyle = LiquidGlassStyle.frost;
    LiteModeSetting liteMode = LiteModeSetting.auto;

    try {
      if (json['appIcon'] != null) {
        icon = AppIconStyle.values.byName(json['appIcon'] as String);
      }
    } catch (_) {}
    try {
      if (json['fontScale'] != null) {
        scale = AppFontScale.values.byName(json['fontScale'] as String);
      }
    } catch (_) {}
    try {
      if (json['fontFamily'] != null) {
        family = AppFontFamilyOption.values.byName(json['fontFamily'] as String);
      }
    } catch (_) {}
    try {
      if (json['fontWeight'] != null) {
        weight = AppFontWeightOption.values.byName(json['fontWeight'] as String);
      }
    } catch (_) {}
    try {
      if (json['mediaSyncPolicy'] != null) {
        mediaPolicy =
            MediaSyncPolicy.values.byName(json['mediaSyncPolicy'] as String);
      }
    } catch (_) {}
    try {
      if (json['compression'] != null) {
        comp = AssetCompressionPreset.values
            .byName(json['compression'] as String);
      }
    } catch (_) {}
    try {
      if (json['uiStyle'] != null) {
        uiStyle = AppUiStyle.values.byName(json['uiStyle'] as String);
      }
    } catch (_) {}
    try {
      if (json['glassStyle'] != null) {
        glassStyle = LiquidGlassStyle.values.byName(json['glassStyle'] as String);
      }
    } catch (_) {}
    try {
      if (json['liteMode'] != null) {
        liteMode = LiteModeSetting.values.byName(json['liteMode'] as String);
      }
    } catch (_) {}

    final parsedDayColors = Map<int, int>.from(defaultDayColors);
    if (json['dayColors'] is Map) {
      for (final entry in (json['dayColors'] as Map).entries) {
        final day = int.tryParse(entry.key.toString());
        final color = (entry.value as num?)?.toInt();
        if (day != null && day >= 1 && day <= 7 && color != null) {
          parsedDayColors[day] = color;
        }
      }
    }

    final rawShortcuts = json['homeShortcuts'];
    final shortcuts = rawShortcuts is List
        ? rawShortcuts.map((e) => e.toString()).toList()
        : HomeQuickShortcut.defaultIds;

    return AppCustomizations(
      colorSeedValue: (json['colorSeedValue'] as num?)?.toInt(),
      appIcon: icon,
      customAppName: (json['customAppName'] as String?) ?? 'Dear Diary',
      fontScale: scale,
      fontFamily: family,
      fontWeight: weight,
      dayColors: parsedDayColors,
      listShowTime: (json['listShowTime'] as bool?) ?? true,
      listShowWordCount: (json['listShowWordCount'] as bool?) ?? true,
      listShowMood: (json['listShowMood'] as bool?) ?? true,
      listShowCategory: (json['listShowCategory'] as bool?) ?? true,
      listPreviewLines: (json['listPreviewLines'] as num?)?.toInt() ?? 2,
      homeShortcuts: shortcuts,
      mediaSyncPolicy: mediaPolicy,
      compression: comp,
      localeCode: (json['localeCode'] as String?) ?? 'system',
      uiStyle: uiStyle,
      onboardingCompleted: (json['onboardingCompleted'] as bool?) ?? false,
      liquidGlassFloatingBars:
          (json['liquidGlassFloatingBars'] as bool?) ?? true,
      glassStyle: glassStyle,
      frostedTopEdgeOnScroll:
          (json['frostedTopEdgeOnScroll'] as bool?) ?? true,
      reduceDynamicBlur: (json['reduceDynamicBlur'] as bool?) ?? false,
      lighterLiquidGlass: (json['lighterLiquidGlass'] as bool?) ?? false,
      liteMode: liteMode,
    );
  }
}

