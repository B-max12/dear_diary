import 'package:flutter/material.dart';

/// Industrial Braun / Dieter Rams dark-mode palette and typography for the
/// vintage illuminated mechanical typewriter app.
class TypewriterTheme {
  TypewriterTheme._();

  // Studio & outer chrome
  static const Color studioBgTop = Color(0xFF141412);
  static const Color studioBgBottom = Color(0xFF181816);

  // Paper surfaces
  static const Color paperUnlit = Color(0xFF2C2B28);
  static const Color paperTopShadow = Color(0xFF1B1B19);
  static const Color paperDaylight = Color(0xFFDFD5C3);

  // Spotlight warm tungsten glow
  static const Color emitterCore = Color(0xFFFFB347);
  static const Color emitterHotCore = Color(0xFFFFD180);
  static const Color spotlightHotspot = Color(0xFFF2D4A7);
  static const Color spotlightMid = Color(0xFFD9B382);
  static const Color spotlightOuter = Color(0xFF8A7254);

  // Typewriter ink
  static const Color inkCarbon = Color(0xFF181614);
  static const Color inkGhost = Color(0x661A1815);

  // Hardware guide rail & sliding carriage
  static const Color railBody = Color(0xFF121211);
  static const Color railSpecular = Color(0xFF3A3A38);
  static const Color carriageBody = Color(0xFF33322F);
  static const Color carriageBevel = Color(0xFF454440);
  static const Color carriageShadow = Color(0xFF0A0A09);

  // T-bar hammer striker
  static const Color strikerSteel = Color(0xFF121210);
  static const Color strikerRim = Color(0xFF42413D);

  // Control labels, sliders & chrome
  static const Color chromeMuted = Color(0xFF8E8B82);
  static const Color chromeLight = Color(0xFFB8B5AD);
  static const Color rulerTick = Color(0xFF6B6860);
  static const Color sliderThumb = Color(0xFFD8D6D0);
  static const Color sliderThumbGroove = Color(0xFF4A4844);

  // Hardware status LEDs
  static const Color ledGreen = Color(0xFF5ED46A);
  static const Color ledAmber = Color(0xFFFF9E3D);
  static const Color ledWarning = Color(0xFFFF5E3A);
  static const Color ledOff = Color(0xFF232220);

  // Library cards & dividers
  static const Color cardSurface = Color(0xFF1F1E1C);
  static const Color cardBorder = Color(0xFF2E2D29);

  static const int maxCharacters = 3000;

  /// Formats an integer with dot thousands separators, e.g. 3000 -> "3.000".
  static String formatDotThousands(int value) {
    final String raw = value.toString();
    if (raw.length <= 3) return raw;
    final StringBuffer buffer = StringBuffer();
    for (int i = 0; i < raw.length; i++) {
      final int remaining = raw.length - i;
      if (i > 0 && remaining % 3 == 0) {
        buffer.write('.');
      }
      buffer.write(raw[i]);
    }
    return buffer.toString();
  }

  /// Formats the live character counter like `47 / 3.000`.
  static String formatCharCounter(int count, {int max = maxCharacters}) {
    return '${formatDotThousands(count)} / ${formatDotThousands(max)}';
  }

  /// Classic monospace serif typewriter text style (`Courier Prime` with
  /// safe local fallback to `Courier`).
  static TextStyle typewriterStyle({
    double fontSize = 15.5,
    Color color = inkCarbon,
    FontWeight fontWeight = FontWeight.w400,
    double height = 1.48,
    double letterSpacing = 0.2,
    bool tabularFigures = false,
  }) {
    final List<FontFeature>? features =
        tabularFigures ? const <FontFeature>[FontFeature.tabularFigures()] : null;

    return TextStyle(
      fontFamily: 'Courier',
      fontFamilyFallback: const <String>['Courier New', 'monospace'],
      fontSize: fontSize,
      color: color,
      fontWeight: fontWeight,
      height: height,
      letterSpacing: letterSpacing,
      fontFeatures: features,
    );
  }

  static ThemeData buildTheme() {
    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: studioBgTop,
      colorScheme: const ColorScheme.dark(
        surface: studioBgTop,
        primary: emitterCore,
        secondary: spotlightMid,
        onSurface: chromeLight,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: carriageBody,
        contentTextStyle: typewriterStyle(
          fontSize: 12.5,
          color: chromeLight,
          height: 1.3,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: const BorderSide(color: cardBorder),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: const Color(0xFF1D1C1A),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: cardBorder),
        ),
      ),
    );
  }
}

