import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme/vintage_theme.dart';

/// Provider managing the user's selected theme mode (Light, Dark, System).
final themeModeProvider =
    NotifierProvider<ThemeModeNotifier, ThemeMode>(ThemeModeNotifier.new);

/// Provider managing the user's selected vintage collectible theme.
final vintageThemeProvider =
    NotifierProvider<VintageThemeNotifier, VintageThemeType>(
        VintageThemeNotifier.new);

/// Notifier that loads and persists ThemeMode (Light, Dark, System) via SharedPreferences.
class ThemeModeNotifier extends Notifier<ThemeMode> {
  static const String prefKey = 'app_theme_mode';

  @override
  ThemeMode build() {
    _loadThemeMode();
    return ThemeMode.system;
  }

  Future<void> _loadThemeMode() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(prefKey);
      if (saved == 'light') {
        state = ThemeMode.light;
      } else if (saved == 'dark') {
        state = ThemeMode.dark;
      } else {
        state = ThemeMode.system;
      }
    } catch (_) {}
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = mode;
    try {
      final prefs = await SharedPreferences.getInstance();
      final val = switch (mode) {
        ThemeMode.light => 'light',
        ThemeMode.dark => 'dark',
        ThemeMode.system => 'system',
      };
      await prefs.setString(prefKey, val);
    } catch (_) {}
  }
}

/// Notifier that loads and persists the active VintageThemeType.
class VintageThemeNotifier extends Notifier<VintageThemeType> {
  static const String prefKey = 'app_vintage_theme_type';

  @override
  VintageThemeType build() {
    _loadTheme();
    return VintageThemeType.antiqueLeather;
  }

  Future<void> _loadTheme() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(prefKey);
      if (saved != null) {
        for (final t in VintageThemeType.values) {
          if (t.name == saved) {
            state = t;
            break;
          }
        }
      }
    } catch (_) {}
  }

  Future<void> setTheme(VintageThemeType theme) async {
    state = theme;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(prefKey, theme.name);
    } catch (_) {}
  }
}
