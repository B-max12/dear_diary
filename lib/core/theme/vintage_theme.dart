import 'package:flutter/material.dart';

/// The 5 collectible vintage themes for Dear Diary (Phase 3).
enum VintageThemeType {
  antiqueLeather,
  midnightNoir,
  botanicalHerbarium,
  royalArabesque,
  minimalistManuscript,
}

extension VintageThemeTypeX on VintageThemeType {
  String get displayName => switch (this) {
        VintageThemeType.antiqueLeather => 'Antique Leather',
        VintageThemeType.midnightNoir => 'Midnight Noir',
        VintageThemeType.botanicalHerbarium => 'Botanical Herbarium',
        VintageThemeType.royalArabesque => 'Royal Arabesque',
        VintageThemeType.minimalistManuscript => 'Minimalist Manuscript',
      };

  String get subtitle => switch (this) {
        VintageThemeType.antiqueLeather => 'Warm Cognac & Gold Foil',
        VintageThemeType.midnightNoir => 'Obsidian, Charcoal & Silver',
        VintageThemeType.botanicalHerbarium => 'Forest Sage & Pressed Florals',
        VintageThemeType.royalArabesque => 'Lapis Lazuli & Damascus Filigree',
        VintageThemeType.minimalistManuscript => 'Sumi Ink & Japanese Washi',
      };

  String get iconEmoji => switch (this) {
        VintageThemeType.antiqueLeather => '📜',
        VintageThemeType.midnightNoir => '🌒',
        VintageThemeType.botanicalHerbarium => '🌿',
        VintageThemeType.royalArabesque => '🏺',
        VintageThemeType.minimalistManuscript => '🖋️',
      };

  Color get primaryAccent => switch (this) {
        VintageThemeType.antiqueLeather => const Color(0xFF8B4513),
        VintageThemeType.midnightNoir => const Color(0xFF6366F1),
        VintageThemeType.botanicalHerbarium => const Color(0xFF2E6F40),
        VintageThemeType.royalArabesque => const Color(0xFFD97706),
        VintageThemeType.minimalistManuscript => const Color(0xFFDC2626),
      };

  Color get foilColor => switch (this) {
        VintageThemeType.antiqueLeather => const Color(0xFFD4AF37),
        VintageThemeType.midnightNoir => const Color(0xFFE2E8F0),
        VintageThemeType.botanicalHerbarium => const Color(0xFFA3E635),
        VintageThemeType.royalArabesque => const Color(0xFFFBBF24),
        VintageThemeType.minimalistManuscript => const Color(0xFFEF4444),
      };
}

/// Color specification for each vintage theme variant.
class VintagePalette {
  const VintagePalette({
    required this.lightScaffold,
    required this.lightSurface,
    required this.lightAccent,
    required this.lightInk,
    required this.lightDivider,
    required this.darkScaffold,
    required this.darkSurface,
    required this.darkAccent,
    required this.darkInk,
    required this.darkDivider,
  });

  final Color lightScaffold;
  final Color lightSurface;
  final Color lightAccent;
  final Color lightInk;
  final Color lightDivider;

  final Color darkScaffold;
  final Color darkSurface;
  final Color darkAccent;
  final Color darkInk;
  final Color darkDivider;

  static const Map<VintageThemeType, VintagePalette> palettes = {
    // 1. Signature Antique Leather
    VintageThemeType.antiqueLeather: VintagePalette(
      lightScaffold: Color(0xFFFDFBF7),
      lightSurface: Color(0xFFF7F3E9),
      lightAccent: Color(0xFF8B4513),
      lightInk: Color(0xFF2D241E),
      lightDivider: Color(0xFFE6DEC9),
      darkScaffold: Color(0xFF1C1917),
      darkSurface: Color(0xFF292524),
      darkAccent: Color(0xFFD97706),
      darkInk: Color(0xFFF5F5F4),
      darkDivider: Color(0xFF44403C),
    ),

    // 2. Midnight Noir
    VintageThemeType.midnightNoir: VintagePalette(
      lightScaffold: Color(0xFFF8FAFC),
      lightSurface: Color(0xFFF1F5F9),
      lightAccent: Color(0xFF475569),
      lightInk: Color(0xFF0F172A),
      lightDivider: Color(0xFFE2E8F0),
      darkScaffold: Color(0xFF0B0F17),
      darkSurface: Color(0xFF131B29),
      darkAccent: Color(0xFF818CF8),
      darkInk: Color(0xFFF8FAFC),
      darkDivider: Color(0xFF1E293B),
    ),

    // 3. Botanical Herbarium
    VintageThemeType.botanicalHerbarium: VintagePalette(
      lightScaffold: Color(0xFFF9FAF6),
      lightSurface: Color(0xFFF0F4EC),
      lightAccent: Color(0xFF2E6F40),
      lightInk: Color(0xFF1B2E1E),
      lightDivider: Color(0xFFD8E2D1),
      darkScaffold: Color(0xFF111C14),
      darkSurface: Color(0xFF192B1F),
      darkAccent: Color(0xFF4ADE80),
      darkInk: Color(0xFFF0FDF4),
      darkDivider: Color(0xFF26402E),
    ),

    // 4. Royal Arabesque
    VintageThemeType.royalArabesque: VintagePalette(
      lightScaffold: Color(0xFFFAF7F2),
      lightSurface: Color(0xFFF3ECE0),
      lightAccent: Color(0xFF1E3A8A),
      lightInk: Color(0xFF1E293B),
      lightDivider: Color(0xFFE2D6C0),
      darkScaffold: Color(0xFF0F172A),
      darkSurface: Color(0xFF1E293B),
      darkAccent: Color(0xFFF59E0B),
      darkInk: Color(0xFFFEF3C7),
      darkDivider: Color(0xFF334155),
    ),

    // 5. Minimalist Manuscript
    VintageThemeType.minimalistManuscript: VintagePalette(
      lightScaffold: Color(0xFFFFFFFF),
      lightSurface: Color(0xFFF9FAFB),
      lightAccent: Color(0xFF111827),
      lightInk: Color(0xFF111827),
      lightDivider: Color(0xFFE5E7EB),
      darkScaffold: Color(0xFF09090B),
      darkSurface: Color(0xFF18181B),
      darkAccent: Color(0xFFDC2626), // Japanese Hanko cinnabar vermilion seal
      darkInk: Color(0xFFFAFAFA),
      darkDivider: Color(0xFF27272A),
    ),
  };
}
