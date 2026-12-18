import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/app_customizations.dart';
import '../../presentation/providers/customization_providers.dart';
import 'my_world_config.dart';
import 'sanctuary_theme_id.dart';
import 'sanctuary_theme_tokens.dart';

const String _kMyWorldPrefsKey = 'dear_diary.my_world_config.v1';
const String _kAtmospherePrefsKey = 'dear_diary.sanctuary_atmosphere.v1';

/// Maps persisted [AppUiStyle] to the canonical [SanctuaryThemeId].
extension AppUiStyleToSanctuaryX on AppUiStyle {
  SanctuaryThemeId get sanctuaryId => switch (this) {
        AppUiStyle.classicDearDiary => SanctuaryThemeId.classic,
        AppUiStyle.villageCartoon => SanctuaryThemeId.storybook,
        AppUiStyle.oldTypewriter => SanctuaryThemeId.typewriter,
        AppUiStyle.chineseLook => SanctuaryThemeId.jadeSerenity,
        AppUiStyle.glassmorphism => SanctuaryThemeId.etherealGlass,
        AppUiStyle.polymorphism => SanctuaryThemeId.myWorld,
      };
}

extension SanctuaryToAppUiStyleX on SanctuaryThemeId {
  AppUiStyle get uiStyle => switch (this) {
        SanctuaryThemeId.classic => AppUiStyle.classicDearDiary,
        SanctuaryThemeId.storybook => AppUiStyle.villageCartoon,
        SanctuaryThemeId.typewriter => AppUiStyle.oldTypewriter,
        SanctuaryThemeId.jadeSerenity => AppUiStyle.chineseLook,
        SanctuaryThemeId.etherealGlass => AppUiStyle.glassmorphism,
        SanctuaryThemeId.myWorld => AppUiStyle.polymorphism,
      };
}

final myWorldConfigProvider =
    NotifierProvider<MyWorldConfigNotifier, MyWorldConfig>(
  MyWorldConfigNotifier.new,
);

class MyWorldConfigNotifier extends Notifier<MyWorldConfig> {
  @override
  MyWorldConfig build() {
    _load();
    return const MyWorldConfig();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kMyWorldPrefsKey);
      if (raw == null || raw.trim().isEmpty) return;
      final map = jsonDecode(raw) as Map<String, dynamic>;
      state = MyWorldConfig.fromJson(map);
    } catch (_) {}
  }

  Future<void> update(MyWorldConfig next) async {
    state = next;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kMyWorldPrefsKey, jsonEncode(next.toJson()));
    } catch (_) {}
  }

  Future<void> reset() => update(const MyWorldConfig());
}

final sanctuaryAtmosphereProvider =
    NotifierProvider<SanctuaryAtmosphereNotifier, SanctuaryAtmosphere>(
  SanctuaryAtmosphereNotifier.new,
);

class SanctuaryAtmosphereNotifier extends Notifier<SanctuaryAtmosphere> {
  @override
  SanctuaryAtmosphere build() {
    _load();
    return SanctuaryAtmosphere.auto;
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kAtmospherePrefsKey);
      if (raw == null) return;
      state = SanctuaryAtmosphere.values.byName(raw);
    } catch (_) {}
  }

  Future<void> setAtmosphere(SanctuaryAtmosphere next) async {
    state = next;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kAtmospherePrefsKey, next.name);
    } catch (_) {}
  }
}

/// Active [SanctuaryThemeId] synced seamlessly with [appCustomizationsProvider].
final activeSanctuaryIdProvider = Provider<SanctuaryThemeId>((ref) {
  final uiStyle = ref.watch(appCustomizationsProvider.select((c) => c.uiStyle));
  return uiStyle.sanctuaryId;
});

/// Active full [SanctuaryThemeDefinition] (reacts live to My World Studio edits).
final activeSanctuaryThemeProvider = Provider<SanctuaryThemeDefinition>((ref) {
  final id = ref.watch(activeSanctuaryIdProvider);
  final myWorld = ref.watch(myWorldConfigProvider);
  return SanctuaryThemeRegistry.resolve(id, myWorld: myWorld);
});
