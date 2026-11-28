import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Vintage serif typography. A custom handwriting font will be
/// bundled in Task 09 (Vintage Notebook UI).
abstract final class AppTypography {
  static const String fontFamily = 'serif';

  static TextTheme light() => _build(ink: AppColors.ink, inkSoft: AppColors.inkSoft);

  static TextTheme dark() => _build(ink: AppColors.darkInk, inkSoft: AppColors.darkInkSoft);

  static TextTheme _build({
    required Color ink,
    required Color inkSoft,
  }) {
    final base = TextStyle(
      color: ink,
      fontFamily: fontFamily,
      height: 1.55,
    );

    return TextTheme(
      displayLarge: base.copyWith(fontSize: 32, fontWeight: FontWeight.w600, letterSpacing: -0.5),
      displaySmall: base.copyWith(fontSize: 24, fontWeight: FontWeight.w600),
      headlineMedium: base.copyWith(fontSize: 22, fontWeight: FontWeight.w600),
      headlineSmall: base.copyWith(fontSize: 19, fontWeight: FontWeight.w600),
      titleLarge: base.copyWith(fontSize: 17, fontWeight: FontWeight.w600),
      titleMedium: base.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
      titleSmall: base.copyWith(fontSize: 13.5, fontWeight: FontWeight.w500, color: inkSoft),
      bodyLarge: base.copyWith(fontSize: 16),
      bodyMedium: base.copyWith(fontSize: 14.5),
      bodySmall: base.copyWith(fontSize: 12.5, color: inkSoft),
      labelLarge: base.copyWith(fontSize: 14, fontWeight: FontWeight.w600),
      labelSmall: base.copyWith(fontSize: 11.5, color: inkSoft, letterSpacing: 0.3),
    );
  }
}

