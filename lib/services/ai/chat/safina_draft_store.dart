import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Persistent per-conversation unsent draft store for Safina.
///
/// Guarantees (v2 Safina spec):
/// - Preserves unsent drafts per conversation across navigation, app lock,
///   restart, and failed or cancelled sends.
/// - Clears ONLY on explicit deletion or confirmed send.
/// - On confirmed send, removes ONLY the submitted text so any extra text the
///   user typed while the response was generating is preserved!
class SafinaDraftStore {
  SafinaDraftStore._();
  static final SafinaDraftStore instance = SafinaDraftStore._();

  static const String _prefsKey = 'dear_diary.safina_drafts.v1';
  static const String newConversationKey = '__new__';

  String _keyFor(String? conversationId) =>
      (conversationId == null || conversationId.trim().isEmpty)
          ? newConversationKey
          : conversationId.trim();

  Future<Map<String, String>> _loadAll() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null || raw.isEmpty) return <String, String>{};
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return <String, String>{};
      return {
        for (final e in decoded.entries)
          if (e.value is String && (e.value as String).isNotEmpty)
            e.key.toString(): e.value as String,
      };
    } catch (_) {
      return <String, String>{};
    }
  }

  Future<void> _saveAll(Map<String, String> map) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, jsonEncode(map));
    } catch (_) {}
  }

  Future<String> loadDraft(String? conversationId) async {
    final map = await _loadAll();
    return map[_keyFor(conversationId)] ?? '';
  }

  Future<void> saveDraft(String? conversationId, String text) async {
    final map = await _loadAll();
    final key = _keyFor(conversationId);
    if (text.isEmpty) {
      map.remove(key);
    } else {
      map[key] = text;
    }
    await _saveAll(map);
  }

  /// Explicitly deletes a saved draft (e.g. user clears field or deletes chat).
  Future<void> deleteDraft(String? conversationId) async {
    final map = await _loadAll();
    map.remove(_keyFor(conversationId));
    await _saveAll(map);
  }

  /// Moves a draft created before a conversation ID existed to [newId].
  Future<void> migrateNewDraft(String newId) async {
    final map = await _loadAll();
    final pending = map.remove(newConversationKey);
    if (pending != null && pending.isNotEmpty) {
      map[newId] = pending;
      await _saveAll(map);
    }
  }

  /// Pure reconciliation logic invoked ONLY after a send succeeds:
  /// returns the exact remaining text that should stay in the composer & store.
  static String reconcileAfterConfirmedSend({
    required String submittedText,
    required String currentComposerText,
  }) {
    final trimmedSubmitted = submittedText.trim();
    final trimmedCurrent = currentComposerText.trim();
    if (trimmedCurrent.isEmpty || trimmedCurrent == trimmedSubmitted) {
      return '';
    }
    if (currentComposerText.startsWith(submittedText)) {
      return currentComposerText.substring(submittedText.length).trimLeft();
    }
    if (trimmedCurrent.startsWith(trimmedSubmitted)) {
      return trimmedCurrent.substring(trimmedSubmitted.length).trimLeft();
    }
    // User already typed a brand-new message while the previous send completed
    return currentComposerText;
  }

  /// Clears ONLY the submitted text after a confirmed send, preserving any
  /// newer draft text the user typed in the meantime.
  Future<String> clearSubmittedOnly({
    required String? conversationId,
    required String submittedText,
    required String currentComposerText,
  }) async {
    final remaining = reconcileAfterConfirmedSend(
      submittedText: submittedText,
      currentComposerText: currentComposerText,
    );
    await saveDraft(conversationId, remaining);
    return remaining;
  }
}
