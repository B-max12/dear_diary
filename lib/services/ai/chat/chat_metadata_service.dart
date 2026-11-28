import 'package:shared_preferences/shared_preferences.dart';

/// Manages local UI metadata for chat conversations such as:
/// - Starred / Favorite status
/// - Locked status (PIN protected)
class ChatMetadataService {
  const ChatMetadataService();

  static const String _starredKey = 'dear_diary.chat.starred_ids';
  static const String _lockedKey = 'dear_diary.chat.locked_ids';

  /// Returns the set of starred conversation IDs.
  Future<Set<String>> getStarredIds() async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList(_starredKey) ?? [];
    return list.toSet();
  }

  /// Toggles star status for [conversationId]. Returns new starred state.
  Future<bool> toggleStar(String conversationId) async {
    final prefs = await SharedPreferences.getInstance();
    final set = (prefs.getStringList(_starredKey) ?? []).toSet();
    final newState = !set.contains(conversationId);
    if (newState) {
      set.add(conversationId);
    } else {
      set.remove(conversationId);
    }
    await prefs.setStringList(_starredKey, set.toList());
    return newState;
  }

  /// Returns the set of locked conversation IDs.
  Future<Set<String>> getLockedIds() async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList(_lockedKey) ?? [];
    return list.toSet();
  }

  /// Toggles lock status for [conversationId]. Returns new locked state.
  Future<bool> toggleLock(String conversationId) async {
    final prefs = await SharedPreferences.getInstance();
    final set = (prefs.getStringList(_lockedKey) ?? []).toSet();
    final newState = !set.contains(conversationId);
    if (newState) {
      set.add(conversationId);
    } else {
      set.remove(conversationId);
    }
    await prefs.setStringList(_lockedKey, set.toList());
    return newState;
  }
}
