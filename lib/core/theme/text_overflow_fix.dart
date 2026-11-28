import 'package:flutter/material.dart';

/// Applied to AppTheme to ensure titles and headlines never overflow unexpectedly on narrow devices.
TextTheme hardenTextTheme(TextTheme base) {
  return base.copyWith(
    displayLarge: base.displayLarge?.copyWith(overflow: TextOverflow.ellipsis),
    displayMedium: base.displayMedium?.copyWith(overflow: TextOverflow.ellipsis),
    displaySmall: base.displaySmall?.copyWith(overflow: TextOverflow.ellipsis),
    headlineLarge: base.headlineLarge?.copyWith(overflow: TextOverflow.ellipsis),
    headlineMedium: base.headlineMedium?.copyWith(overflow: TextOverflow.ellipsis),
    headlineSmall: base.headlineSmall?.copyWith(overflow: TextOverflow.ellipsis),
    titleLarge: base.titleLarge?.copyWith(overflow: TextOverflow.ellipsis),
    titleMedium: base.titleMedium?.copyWith(overflow: TextOverflow.ellipsis),
    titleSmall: base.titleSmall?.copyWith(overflow: TextOverflow.ellipsis),
  );
}
