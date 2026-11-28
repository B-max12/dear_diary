import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/notebook_settings.dart';
import '../../domain/repositories/notebook_settings_repository.dart';

/// SharedPreferences-backed store. Per-device by design (assumption 1);
/// corrupt data degrades to defaults — never crashes the editor.
class SharedPreferencesNotebookSettingsRepository
    implements NotebookSettingsRepository {
  const SharedPreferencesNotebookSettingsRepository();

  static const String storageKey = 'dear_diary.notebook_settings';

  @override
  Future<NotebookSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(storageKey);
    if (raw == null) return const NotebookSettings();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return NotebookSettings.fromJson(decoded);
      }
    } catch (_) {
      // Corrupt payload → defaults (documented, non-fatal).
    }
    return const NotebookSettings();
  }

  @override
  Future<void> save(NotebookSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(storageKey, jsonEncode(settings.toJson()));
  }
}
