import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dear_diary/core/theme/app_theme.dart';
import 'package:dear_diary/core/theme/app_typography.dart';

void main() {
  test('light theme is a Classic Paper light theme', () {
    final theme = AppTheme.light();
    expect(theme.brightness, Brightness.light);
    expect(theme.textTheme.bodyLarge!.fontFamily, AppTypography.fontFamily);
  });

  test('dark theme is a Dark Paper dark theme', () {
    final theme = AppTheme.dark();
    expect(theme.brightness, Brightness.dark);
    expect(theme.scaffoldBackgroundColor, isNotNull);
  });
}

