import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_colors.dart';
import 'app_typography.dart';
import 'text_overflow_fix.dart';
import 'vintage_theme.dart';

/// Theme system: supports Light and Dark modes across all 5 Vintage Themes.
abstract final class AppTheme {
  static ThemeData light([VintageThemeType type = VintageThemeType.antiqueLeather]) {
    final palette = VintagePalette.palettes[type] ??
        VintagePalette.palettes[VintageThemeType.antiqueLeather]!;

    return _build(
      brightness: Brightness.light,
      scaffold: palette.lightScaffold,
      surface: palette.lightSurface,
      accent: palette.lightAccent,
      textTheme: AppTypography.light(),
      appBarForeground: palette.lightInk,
      divider: palette.lightDivider,
    );
  }

  static ThemeData dark([VintageThemeType type = VintageThemeType.antiqueLeather]) {
    final palette = VintagePalette.palettes[type] ??
        VintagePalette.palettes[VintageThemeType.antiqueLeather]!;

    return _build(
      brightness: Brightness.dark,
      scaffold: palette.darkScaffold,
      surface: palette.darkSurface,
      accent: palette.darkAccent,
      textTheme: AppTypography.dark(),
      appBarForeground: palette.darkInk,
      divider: palette.darkDivider,
    );
  }

  static ThemeData _build({
    required Brightness brightness,
    required Color scaffold,
    required Color surface,
    required Color accent,
    required TextTheme textTheme,
    required Color appBarForeground,
    required Color divider,
  }) {
    final isAccentDark =
        ThemeData.estimateBrightnessForColor(accent) == Brightness.dark;
    final onPrimary = isAccentDark ? Colors.white : const Color(0xFF18181B);

    final colorScheme = ColorScheme.fromSeed(seedColor: accent, brightness: brightness).copyWith(
      surface: surface,
      onSurface: textTheme.bodyLarge!.color,
      primary: accent,
      onPrimary: onPrimary,
      outline: divider,
      error: brightness == Brightness.light ? AppColors.error : AppColors.waxBright,
    );

    final systemOverlay = brightness == Brightness.light
        ? SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.transparent)
        : SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: scaffold,
      textTheme: hardenTextTheme(textTheme),
      dividerTheme: DividerThemeData(color: divider, thickness: 1),
      appBarTheme: AppBarTheme(
        backgroundColor: scaffold,
        foregroundColor: appBarForeground,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        centerTitle: false,
        systemOverlayStyle: systemOverlay,
        titleTextStyle: textTheme.titleLarge,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        indicatorColor: accent.withValues(alpha: 0.18),
        labelTextStyle: WidgetStatePropertyAll(textTheme.labelSmall),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: surface,
        indicatorColor: accent.withValues(alpha: 0.18),
        selectedIconTheme: IconThemeData(color: accent),
        unselectedIconTheme: IconThemeData(color: textTheme.bodySmall!.color),
        selectedLabelTextStyle: textTheme.labelLarge!.copyWith(color: accent),
        unselectedLabelTextStyle: textTheme.labelSmall,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: divider),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: divider),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: accent, width: 1.4),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: accent,
          foregroundColor: onPrimary,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          textStyle: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: accent,
          foregroundColor: onPrimary,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          textStyle: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: accent,
        foregroundColor: onPrimary,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor:
            brightness == Brightness.light ? AppColors.leatherDark : AppColors.darkPaperRaised,
        contentTextStyle: textTheme.bodyMedium!.copyWith(color: Colors.white),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
