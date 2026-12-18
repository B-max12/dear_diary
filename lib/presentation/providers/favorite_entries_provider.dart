import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _kFavoriteEntriesKey = 'dear_diary.favorite_entries.v1';

/// Persistent local favorites store for diary entries (safe, non-invasive to SQLite).
final favoriteEntriesProvider =
    NotifierProvider<FavoriteEntriesNotifier, Set<String>>(
  FavoriteEntriesNotifier.new,
);

class FavoriteEntriesNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() {
    _load();
    return const <String>{};
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_kFavoriteEntriesKey);
      if (list != null) {
        state = list.toSet();
      }
    } catch (_) {}
  }

  Future<void> toggle(String entryId) async {
    final next = Set<String>.from(state);
    if (next.contains(entryId)) {
      next.remove(entryId);
    } else {
      next.add(entryId);
    }
    state = next;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_kFavoriteEntriesKey, next.toList());
    } catch (_) {}
  }
}
