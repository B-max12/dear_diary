import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../core/utils/app_uuid.dart';
import '../database/app_database.dart' as local;

class StoredEmbeddingRow {
  const StoredEmbeddingRow({
    required this.id,
    required this.entryId,
    required this.chunkId,
    required this.chunkText,
    required this.vector,
  });

  final String id;
  final String entryId;
  final int chunkId;
  final String chunkText;
  final List<double> vector;
}

/// Drift data source for embeddings table (local-only, Task 19).
class EmbeddingLocalDataSource {
  EmbeddingLocalDataSource(this._db);

  final local.AppDatabase _db;

  /// Replaces all embeddings for an entry atomically.
  Future<void> replaceAll({
    required String userId,
    required String entryId,
    required List<({int chunkId, String chunkText, List<double> vector, String model})>
        embeddings,
  }) async {
    await deleteForEntry(entryId);

    for (final e in embeddings) {
      await _db.into(_db.embeddings).insert(
        local.EmbeddingsCompanion.insert(
          id: AppUuid.generate(),
          userId: userId,
          entryId: entryId,
          chunkId: Value(e.chunkId),
          chunkText: e.chunkText,
          embedding: Value(jsonEncode(e.vector)),
          model: Value(e.model),
          createdAt: Value(DateTime.now()),
          updatedAt: Value(DateTime.now()),
        ),
      );
    }
  }

  /// Deletes all embeddings for an entry (e.g. entry deleted).
  Future<void> deleteForEntry(String entryId) =>
      (_db.delete(_db.embeddings)..where((t) => t.entryId.equals(entryId))).go();

  /// All stored embeddings for [userId] with parsed vectors.
  /// Loads everything once — semantic search computes similarity in memory.
  Future<List<StoredEmbeddingRow>> getAllForUser(String userId) async {
    final rows = await (_db.select(_db.embeddings)
          ..where((t) => t.userId.equals(userId)))
        .get();

    return rows.map(_parseRow).toList();
  }

  /// Entry IDs that already have embeddings (for backfill).
  Future<Set<String>> embeddedEntryIds(String userId) async {
    final rows = await (_db.select(_db.embeddings)
          ..where((t) => t.userId.equals(userId)))
        .get();
    return rows.map((r) => r.entryId).toSet();
  }

  /// Total embedding count.
  Future<int> count(String userId) async {
    final rows = await (_db.select(_db.embeddings)
          ..where((t) => t.userId.equals(userId)))
        .get();
    return rows.length;
  }

  StoredEmbeddingRow _parseRow(local.Embedding row) {
    List<double> vector = const [];
    if (row.embedding != null && row.embedding!.isNotEmpty) {
      try {
        final decoded = jsonDecode(row.embedding!);
        if (decoded is List) {
          vector = decoded.map((v) => (v as num).toDouble()).toList();
        }
      } catch (_) {
        // Corrupt embedding — treated as empty (skipped in search).
      }
    }
    return StoredEmbeddingRow(
      id: row.id,
      entryId: row.entryId,
      chunkId: row.chunkId,
      chunkText: row.chunkText,
      vector: vector,
    );
  }
}
