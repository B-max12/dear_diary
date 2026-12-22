import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_colors.dart';
import 'app_typography.dart';
import 'text_overflow_fix.dart';
import 'vintage_theme.dart';
import '../theme_engine/sanctuary_theme_id.dart';
import '../theme_engine/sanctuary_theme_tokens.dart';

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

  /// Builds a complete Material 3 [ThemeData] directly from any Personal
  /// Sanctuary UI theme so EVERY secondary screen (Settings, Diary List,
  /// Categories, Dreams, Letters, Vault, Backup, Search, Rituals, Statistics,
  /// etc.) visually transforms to match the selected UI instead of falling
  /// back to Classic styling.
  static ThemeData fromSanctuary(
    SanctuaryThemeDefinition def, {
    required Brightness brightness,
  }) {
    final isNight = brightness == Brightness.dark;
    final tokens = def.tokensFor(isNight);
    final baseText = isNight ? AppTypography.dark() : AppTypography.light();
    final themedText = baseText
        .apply(
          bodyColor: tokens.textPrimary,
          displayColor: tokens.textPrimary,
          fontFamily: def.bodyFontFamily,
        )
        .copyWith(
          displayLarge: baseText.displayLarge?.copyWith(
            fontFamily: def.headingFontFamily ?? 'serif',
            color: tokens.textPrimary,
          ),
          headlineMedium: baseText.headlineMedium?.copyWith(
            fontFamily: def.headingFontFamily ?? 'serif',
            color: tokens.textPrimary,
          ),
          headlineSmall: baseText.headlineSmall?.copyWith(
            fontFamily: def.headingFontFamily ?? 'serif',
            color: tokens.textPrimary,
          ),
          titleLarge: baseText.titleLarge?.copyWith(
            fontFamily: def.headingFontFamily ?? 'serif',
            color: tokens.textPrimary,
          ),
          titleMedium: baseText.titleMedium?.copyWith(
            fontFamily: def.headingFontFamily ?? 'serif',
            color: tokens.textPrimary,
          ),
          bodySmall: baseText.bodySmall?.copyWith(color: tokens.textSecondary),
          labelSmall: baseText.labelSmall?.copyWith(color: tokens.textSecondary),
        );

    final accent = tokens.primaryAccent;
    final isAccentDark =
        ThemeData.estimateBrightnessForColor(accent) == Brightness.dark;
    final onPrimary = isAccentDark ? Colors.white : const Color(0xFF0F172A);
    final isGlass = tokens.isGlass;
    final cardBg = isGlass
        ? tokens.surface.withValues(alpha: isNight ? 0.68 : 0.72)
        : tokens.surface;
    final containerBg = isGlass
        ? tokens.surfaceSecondary.withValues(alpha: isNight ? 0.62 : 0.68)
        : tokens.surfaceSecondary;

    final colorScheme = ColorScheme.fromSeed(
      seedColor: accent,
      brightness: brightness,
    ).copyWith(
      primary: accent,
      onPrimary: onPrimary,
      secondary: tokens.ornamentGold,
      tertiary: tokens.deepAccent,
      surface: cardBg,
      surfaceContainerLowest: tokens.background,
      surfaceContainerLow: cardBg,
      surfaceContainer: containerBg,
      surfaceContainerHigh: containerBg,
      surfaceContainerHighest: containerBg,
      onSurface: tokens.textPrimary,
      onSurfaceVariant: tokens.textSecondary,
      outline: tokens.border,
      outlineVariant: tokens.border.withValues(alpha: 0.55),
      primaryContainer: accent.withValues(alpha: isNight ? 0.28 : 0.16),
      onPrimaryContainer: isNight ? Colors.white : tokens.textPrimary,
    );

    final systemOverlay = isNight
        ? SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent)
        : SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.transparent);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: tokens.background,
      textTheme: hardenTextTheme(themedText),
      dividerTheme: DividerThemeData(
        color: tokens.border.withValues(alpha: 0.55),
        thickness: 1,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: isGlass
            ? tokens.surface.withValues(alpha: isNight ? 0.78 : 0.74)
            : tokens.background,
        foregroundColor: tokens.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        centerTitle: false,
        systemOverlayStyle: systemOverlay,
        titleTextStyle: themedText.titleLarge?.copyWith(
          color: tokens.textPrimary,
          fontWeight: FontWeight.w700,
        ),
        iconTheme: IconThemeData(color: tokens.textPrimary),
      ),
      cardTheme: CardThemeData(
        color: cardBg,
        elevation: isGlass ? 0 : (isNight ? 0 : 1),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(isGlass ? 20 : 16),
          side: BorderSide(
            color: tokens.border.withValues(alpha: isGlass ? 0.85 : 0.7),
            width: isGlass ? 1.2 : 1.0,
          ),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: accent,
        textColor: tokens.textPrimary,
        subtitleTextStyle:
            themedText.bodySmall?.copyWith(color: tokens.textSecondary),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: isGlass
            ? (isNight ? const Color(0xF01C2042) : const Color(0xF5F8FAFC))
            : tokens.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: tokens.border.withValues(alpha: 0.7)),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: isGlass
            ? (isNight ? const Color(0xF01C2042) : const Color(0xF5F8FAFC))
            : tokens.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: containerBg,
        selectedColor: accent.withValues(alpha: 0.22),
        side: BorderSide(color: tokens.border.withValues(alpha: 0.65)),
        labelStyle: TextStyle(color: tokens.textPrimary),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return onPrimary;
          return tokens.textSecondary;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return accent;
          return tokens.border.withValues(alpha: 0.45);
        }),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: containerBg,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: tokens.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: tokens.border.withValues(alpha: 0.75)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: accent, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: accent,
          foregroundColor: onPrimary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(
              def.id == SanctuaryThemeId.etherealGlass ? 18 : 12,
            ),
          ),
          textStyle: themedText.labelLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: accent,
          side: BorderSide(color: accent.withValues(alpha: 0.6)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(
              def.id == SanctuaryThemeId.etherealGlass ? 18 : 12,
            ),
          ),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: accent,
          foregroundColor: onPrimary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(
              def.id == SanctuaryThemeId.etherealGlass ? 18 : 12,
            ),
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: accent,
        foregroundColor: onPrimary,
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: accent,
        unselectedLabelColor: tokens.textSecondary,
        indicatorColor: accent,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: isNight ? tokens.surfaceSecondary : tokens.textPrimary,
        contentTextStyle: themedText.bodyMedium?.copyWith(color: Colors.white),
        behavior: SnackBarBehavior.floating,
      ),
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
