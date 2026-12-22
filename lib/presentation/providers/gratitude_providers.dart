import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme_engine/sanctuary_theme_provider.dart';
import '../../domain/entities/gratitude_jar.dart';
import '../../domain/entities/gratitude_note.dart';
import '../../services/gratitude/gratitude_jar_theme.dart';
import '../../services/gratitude/gratitude_service.dart';
import 'diary_providers.dart' show sessionReaderProvider;

const String _kJarPalettePrefKey = 'dear_diary.gratitude_jar_palette.v1';
const String _kJarSoundPrefKey = 'dear_diary.gratitude_jar_sound_enabled.v1';

final gratitudeServiceProvider = Provider<GratitudeService>((ref) {
  return GratitudeService.instance;
});

/// Persisted explicit Gratitude Jar palette override (`null` = Automatic).
class GratitudeJarPalettePreferenceNotifier extends Notifier<String?> {
  @override
  String? build() {
    _load();
    return null;
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_kJarPalettePrefKey);
      if (saved != null && GratitudeJarThemeCatalog.isValidPaletteId(saved)) {
        state = saved;
      }
    } catch (_) {}
  }

  /// Sets an explicit palette ID, or `null` to return to Automatic Sanctuary mapping.
  Future<void> setPalette(String? paletteId) async {
    final normalized =
        GratitudeJarThemeCatalog.isValidPaletteId(paletteId) ? paletteId : null;
    state = normalized;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (normalized == null) {
        await prefs.remove(_kJarPalettePrefKey);
      } else {
        await prefs.setString(_kJarPalettePrefKey, normalized);
      }
    } catch (_) {}
  }
}

final gratitudeJarPalettePreferenceProvider =
    NotifierProvider<GratitudeJarPalettePreferenceNotifier, String?>(
  GratitudeJarPalettePreferenceNotifier.new,
);

/// Resolved active Gratitude Jar palette ID — strictly locked to the active
/// UI theme so each Personal Sanctuary keeps its own cohesive jar aesthetic.
final resolvedGratitudeJarPaletteIdProvider = Provider<String>((ref) {
  final sanctuaryId = ref.watch(activeSanctuaryIdProvider);
  return GratitudeJarThemeCatalog.defaultPaletteIdForSanctuary(sanctuaryId);
});

/// Resolved active [GratitudeJarPalette] metadata.
final resolvedGratitudeJarPaletteProvider = Provider<GratitudeJarPalette>((ref) {
  final id = ref.watch(resolvedGratitudeJarPaletteIdProvider);
  return GratitudeJarThemeCatalog.byId(id);
});

/// Persisted sound preference for Gratitude Jar motion audio.
class GratitudeJarSoundEnabledNotifier extends Notifier<bool> {
  @override
  bool build() {
    _load();
    return true;
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getBool(_kJarSoundPrefKey);
      if (saved != null) {
        state = saved;
      }
    } catch (_) {}
  }

  Future<void> setEnabled(bool enabled) async {
    state = enabled;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kJarSoundPrefKey, enabled);
    } catch (_) {}
  }

  Future<void> toggle() => setEnabled(!state);
}

final gratitudeJarSoundEnabledProvider =
    NotifierProvider<GratitudeJarSoundEnabledNotifier, bool>(
  GratitudeJarSoundEnabledNotifier.new,
);

class GratitudeJarsNotifier extends AsyncNotifier<List<GratitudeJar>> {
  @override
  Future<List<GratitudeJar>> build() async {
    return ref.watch(gratitudeServiceProvider).loadJars();
  }

  Future<void> renameJar(String jarId, String newName) async {
    await ref.read(gratitudeServiceProvider).renameJar(jarId, newName);
    ref.invalidateSelf();
  }
}

final gratitudeJarsProvider =
    AsyncNotifierProvider<GratitudeJarsNotifier, List<GratitudeJar>>(
  GratitudeJarsNotifier.new,
);

class SelectedGratitudeJarIdNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void select(String? jarId) => state = jarId;
}

final selectedGratitudeJarIdProvider =
    NotifierProvider<SelectedGratitudeJarIdNotifier, String?>(
  SelectedGratitudeJarIdNotifier.new,
);

class GratitudeNotesNotifier extends AsyncNotifier<List<GratitudeNote>> {
  @override
  Future<List<GratitudeNote>> build() async {
    final userId = ref.watch(sessionReaderProvider).currentUserId ?? 'local_user';
    return ref.watch(gratitudeServiceProvider).loadNotes(userId);
  }

  /// Durably saves a new gratitude note and returns the committed record
  /// (including its stable [GratitudeNote.id] and [GratitudeNote.jarId]).
  Future<GratitudeNote> addNote({
    required String text,
    int colorCode = 0xFFE5A93C,
  }) async {
    final userId = ref.read(sessionReaderProvider).currentUserId ?? 'local_user';
    final committed = await ref.read(gratitudeServiceProvider).addNote(
          userId: userId,
          text: text,
          colorCode: colorCode,
        );
    ref.invalidateSelf();
    ref.invalidate(gratitudeJarsProvider);
    return committed;
  }

  Future<void> markOpened(String id, bool isOpened) async {
    final userId = ref.read(sessionReaderProvider).currentUserId ?? 'local_user';
    await ref.read(gratitudeServiceProvider).markOpened(id, userId, isOpened);
    ref.invalidateSelf();
  }

  Future<void> deleteNote(String id) async {
    final userId = ref.read(sessionReaderProvider).currentUserId ?? 'local_user';
    await ref.read(gratitudeServiceProvider).deleteNote(id, userId);
    ref.invalidateSelf();
  }
}

final gratitudeNotesProvider =
    AsyncNotifierProvider<GratitudeNotesNotifier, List<GratitudeNote>>(
  GratitudeNotesNotifier.new,
);
