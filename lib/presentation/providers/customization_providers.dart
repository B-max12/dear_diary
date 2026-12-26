import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/app_customizations.dart';
import '../../services/platform/app_logo_service.dart';

const String _kCustomizationsPrefsKey = 'dear_diary.customizations.v1';
const String _kV7BunBunShortcutMigratedKey =
    'dear_diary.v7_bunbun_shortcut_migrated';

final appCustomizationsProvider =
    NotifierProvider<AppCustomizationsNotifier, AppCustomizations>(
  AppCustomizationsNotifier.new,
);

class AppCustomizationsNotifier extends Notifier<AppCustomizations> {
  bool _hasExplicitUpdate = false;

  @override
  AppCustomizations build() {
    _hasExplicitUpdate = false;
    _loadFromPrefs();
    return const AppCustomizations();
  }

  bool _listEquals(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  Future<void> _loadFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_hasExplicitUpdate) return;
      final raw = prefs.getString(_kCustomizationsPrefsKey);
      if (raw == null || raw.trim().isEmpty || _hasExplicitUpdate) return;
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      var loaded = AppCustomizations.fromJson(decoded);

      // One-time v7.0.0 migration: if the user had the untouched legacy v6
      // shortcut defaults, upgrade cleanly so BunBun Study Buddy appears on the
      // Home shortcut rail by default without overwriting custom choices.
      final alreadyMigrated =
          prefs.getBool(_kV7BunBunShortcutMigratedKey) ?? false;
      if (!alreadyMigrated) {
        await prefs.setBool(_kV7BunBunShortcutMigratedKey, true);
        if (_listEquals(loaded.homeShortcuts, HomeQuickShortcut.legacyV6DefaultIds)) {
          loaded = loaded.copyWith(homeShortcuts: HomeQuickShortcut.defaultIds);
          await prefs.setString(
            _kCustomizationsPrefsKey,
            jsonEncode(loaded.toJson()),
          );
        }
      }

      if (!_hasExplicitUpdate) {
        state = loaded;
      }
    } catch (_) {}
  }

  Future<void> _save(AppCustomizations next) async {
    _hasExplicitUpdate = true;
    state = next;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kCustomizationsPrefsKey, jsonEncode(next.toJson()));
    } catch (_) {}
  }

  Future<void> setColorSeed(int? value) => _save(
        value == null
            ? state.copyWith(clearColorSeed: true)
            : state.copyWith(colorSeedValue: value),
      );

  Future<void> setAppIcon(AppIconStyle icon) async {
    await _save(state.copyWith(appIcon: icon));
    await AppLogoService.instance.setAppIcon(icon);
  }

  Future<void> setCustomAppName(String name) =>
      _save(state.copyWith(customAppName: name));

  Future<void> setFontScale(AppFontScale scale) =>
      _save(state.copyWith(fontScale: scale));

  Future<void> setFontFamily(AppFontFamilyOption family) =>
      _save(state.copyWith(fontFamily: family));

  Future<void> setFontWeight(AppFontWeightOption weight) =>
      _save(state.copyWith(fontWeight: weight));

  Future<void> setDayColor(int weekday, int colorValue) {
    final nextMap = Map<int, int>.from(state.dayColors);
    nextMap[weekday] = colorValue;
    return _save(state.copyWith(dayColors: nextMap));
  }

  Future<void> resetDayColors() =>
      _save(state.copyWith(dayColors: AppCustomizations.defaultDayColors));

  Future<void> setListStyle({
    bool? showTime,
    bool? showWordCount,
    bool? showMood,
    bool? showCategory,
    int? previewLines,
  }) =>
      _save(state.copyWith(
        listShowTime: showTime,
        listShowWordCount: showWordCount,
        listShowMood: showMood,
        listShowCategory: showCategory,
        listPreviewLines: previewLines,
      ));

  Future<void> toggleHomeShortcut(String id) {
    final list = List<String>.from(state.homeShortcuts);
    if (list.contains(id)) {
      list.remove(id);
    } else {
      if (list.length >= HomeQuickShortcut.maxActive) {
        list.removeLast();
      }
      list.add(id);
    }
    return _save(state.copyWith(homeShortcuts: list));
  }

  Future<void> reorderHomeShortcuts(int oldIndex, int newIndex) {
    final list = List<String>.from(state.homeShortcuts);
    if (oldIndex < 0 || oldIndex >= list.length) return Future.value();
    var target = newIndex;
    if (target > oldIndex) target -= 1;
    target = target.clamp(0, list.length - 1);
    final item = list.removeAt(oldIndex);
    list.insert(target, item);
    return _save(state.copyWith(homeShortcuts: list));
  }

  Future<void> moveHomeShortcut(String id, int delta) {
    final list = List<String>.from(state.homeShortcuts);
    final idx = list.indexOf(id);
    if (idx < 0) return Future.value();
    final next = (idx + delta).clamp(0, list.length - 1);
    if (next == idx) return Future.value();
    final item = list.removeAt(idx);
    list.insert(next, item);
    return _save(state.copyWith(homeShortcuts: list));
  }

  Future<void> setMediaSyncPolicy(MediaSyncPolicy policy) =>
      _save(state.copyWith(mediaSyncPolicy: policy));

  Future<void> setCompression(AssetCompressionPreset preset) =>
      _save(state.copyWith(compression: preset));

  Future<void> setLocaleCode(String code) =>
      _save(state.copyWith(localeCode: code));

  Future<void> setUiStyle(AppUiStyle style) =>
      _save(state.copyWith(uiStyle: style));

  Future<void> setLiquidGlassFloatingBars(bool enabled) =>
      _save(state.copyWith(liquidGlassFloatingBars: enabled));

  Future<void> setGlassStyle(LiquidGlassStyle style) =>
      _save(state.copyWith(glassStyle: style));

  Future<void> setFrostedTopEdgeOnScroll(bool enabled) =>
      _save(state.copyWith(frostedTopEdgeOnScroll: enabled));

  Future<void> setReduceDynamicBlur(bool enabled) =>
      _save(state.copyWith(reduceDynamicBlur: enabled));

  Future<void> setLighterLiquidGlass(bool enabled) =>
      _save(state.copyWith(lighterLiquidGlass: enabled));

  Future<void> setLiteMode(LiteModeSetting mode) =>
      _save(state.copyWith(liteMode: mode));

  void reportAutoLiteEngaged(bool engaged) {
    if (state.autoLiteEngaged != engaged) {
      state = state.copyWith(autoLiteEngaged: engaged);
    }
  }

  Future<void> setOnboardingCompleted(bool completed) =>
      _save(state.copyWith(onboardingCompleted: completed));

  /// Checks SharedPreferences directly so splash routing never races async load.
  static Future<bool> readOnboardingCompleted() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kCustomizationsPrefsKey);
      if (raw == null || raw.trim().isEmpty) return false;
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return (decoded['onboardingCompleted'] as bool?) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> resetAppearance() => _save(
        state.copyWith(
          clearColorSeed: true,
          appIcon: AppIconStyle.custom01,
          customAppName: 'Dear Diary',
          fontScale: AppFontScale.medium,
          fontFamily: AppFontFamilyOption.serif,
          fontWeight: AppFontWeightOption.regular,
          dayColors: AppCustomizations.defaultDayColors,
          listShowTime: true,
          listShowWordCount: true,
          listShowMood: true,
          listShowCategory: true,
          listPreviewLines: 2,
          homeShortcuts: HomeQuickShortcut.defaultIds,
        ),
      );
}

