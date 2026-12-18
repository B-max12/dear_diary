import 'package:flutter/material.dart';

/// Canonical IDs for the Personal Sanctuaries Theme Engine.
enum SanctuaryThemeId {
  classic(
    id: 'classic',
    title: 'Dear Diary Classic',
    shortLabel: 'Classic',
    slogan: 'Timeless vintage journaling.',
    description:
        'Your familiar Dear Diary layout with warm parchment, glass dock & quick shortcuts.',
    emoji: '📖',
    accentColor: Color(0xFF8B5E3C),
  ),
  storybook(
    id: 'storybook',
    title: 'Storybook',
    shortLabel: 'Storybook',
    slogan: 'Every day is a new page in your story.',
    description:
        'A warm illustrated world for memories, moods, and gentle daily reflection.',
    emoji: '🏡',
    accentColor: Color(0xFF8B4513),
  ),
  typewriter(
    id: 'typewriter',
    title: 'The Typewriter',
    shortLabel: 'Typewriter',
    slogan: 'Some thoughts deserve to be written the old-fashioned way.',
    description:
        'A 1940s literary study with moving carriage, brass lighting & mechanical keys.',
    emoji: '⌨️',
    accentColor: Color(0xFF754C32),
  ),
  jadeSerenity(
    id: 'jade_serenity',
    title: 'Jade Serenity',
    shortLabel: 'Jade Serenity',
    slogan: 'Like water through mountains, let your thoughts flow freely.',
    description:
        'Song-dynasty ink-wash mountains, carved jade & animated brush/quill writing.',
    emoji: '🏮',
    accentColor: Color(0xFF2E6857),
  ),
  etherealGlass(
    id: 'ethereal_glass',
    title: 'Ethereal Glass',
    shortLabel: 'Ethereal Glass',
    slogan: 'Clarity in every thought. Space for every emotion.',
    description:
        'Luminous pearl-lavender optical glass panels, crystal accents & twilight calm.',
    emoji: '✨',
    accentColor: Color(0xFF8B5CF6),
  ),
  myWorld(
    id: 'custom',
    title: 'My World',
    shortLabel: 'My World',
    slogan: 'Your diary. Your rules. Your little universe.',
    description:
        'Design your own sanctuary with custom wallpapers, colors, textures & sounds.',
    emoji: '🎨',
    accentColor: Color(0xFF7C3AED),
  );

  const SanctuaryThemeId({
    required this.id,
    required this.title,
    required this.shortLabel,
    required this.slogan,
    required this.description,
    required this.emoji,
    required this.accentColor,
  });

  final String id;
  final String title;
  final String shortLabel;
  final String slogan;
  final String description;
  final String emoji;
  final Color accentColor;

  /// True for the 5 full Personal Sanctuaries (non-Classic) that render the
  /// illustrated sanctuary chrome (hero header, greeting card, mood row, chapters).
  bool get usesSanctuaryChrome => this != SanctuaryThemeId.classic;

  static SanctuaryThemeId fromString(String? raw) {
    if (raw == null || raw.isEmpty) return SanctuaryThemeId.classic;
    for (final v in values) {
      if (v.id == raw || v.name == raw) return v;
    }
    return switch (raw) {
      'classicDearDiary' => SanctuaryThemeId.classic,
      'villageCartoon' => SanctuaryThemeId.storybook,
      'oldTypewriter' => SanctuaryThemeId.typewriter,
      'chineseLook' => SanctuaryThemeId.jadeSerenity,
      'glassmorphism' => SanctuaryThemeId.etherealGlass,
      'polymorphism' => SanctuaryThemeId.myWorld,
      _ => SanctuaryThemeId.classic,
    };
  }
}

/// Optional living atmosphere override for illustrated sanctuaries.
enum SanctuaryAtmosphere {
  auto('Auto (Local Time)', Icons.schedule_rounded),
  morning('Golden Morning', Icons.wb_sunny_outlined),
  afternoon('Peaceful Afternoon', Icons.wb_cloudy_outlined),
  evening('Amber Evening', Icons.wb_twilight_rounded),
  night('Moonlit Night', Icons.nightlight_outlined);

  const SanctuaryAtmosphere(this.label, this.icon);
  final String label;
  final IconData icon;

  bool resolveIsNight(Brightness platformBrightness, DateTime now) {
    return switch (this) {
      SanctuaryAtmosphere.night => true,
      SanctuaryAtmosphere.morning || SanctuaryAtmosphere.afternoon => false,
      SanctuaryAtmosphere.evening => platformBrightness == Brightness.dark,
      SanctuaryAtmosphere.auto =>
        platformBrightness == Brightness.dark || now.hour >= 20 || now.hour < 6,
    };
  }
}
