import 'package:flutter/foundation.dart';

import '../../domain/entities/sync_conflict.dart';

/// In-memory conflict store (observed by the UI — spec §75).
/// Conflicts exist only during a sync session; resolved conflicts
/// are removed.
class ConflictStore extends ChangeNotifier {
  final List<SyncConflict> _conflicts = [];

  List<SyncConflict> get conflicts => List.unmodifiable(_conflicts);
  bool get hasConflicts => _conflicts.isNotEmpty;

  void add(SyncConflict conflict) {
    // Replace existing conflict for the same record.
    _conflicts.removeWhere(
        (c) => c.tableName == conflict.tableName && c.recordId == conflict.recordId);
    _conflicts.add(conflict);
    notifyListeners();
  }

  void resolve(String tableName, String recordId) {
    _conflicts.removeWhere(
        (c) => c.tableName == tableName && c.recordId == recordId);
    notifyListeners();
  }

  void clear() {
    _conflicts.clear();
    notifyListeners();
  }
}
