import 'dart:async';
import '../../../core/utils/text_chunker.dart';
import '../../../core/utils/vector_math.dart';
import '../../../data/local/datasources/embedding_local_data_source.dart';
import '../../../domain/entities/diary_entry.dart';
import '../../../domain/entities/semantic_search.dart';
import '../core/ai_errors.dart';
import '../core/ai_service.dart';
import '../core/ai_types.dart';

/// Semantic search engine managing chunking, embedding generation, local storage,
/// and vector cosine similarity matching.
class EmbeddingService {
  EmbeddingService({
    required AIService aiService,
    EmbeddingLocalDataSource? local,
    required String? Function() currentUserId,
  })  : _aiService = aiService,
        _local = local,
        _currentUserId = currentUserId;

  final AIService _aiService;
  final EmbeddingLocalDataSource? _local;
  final String? Function() _currentUserId;

  /// Whether embeddings can be generated and queried.
  bool get isReady {
    final uid = _currentUserId();
    if (uid == null || uid.isEmpty) return false;

    final primary = _aiService.primaryProvider;
    if (primary.isConfigured && primary.capabilities.contains(AICapability.embedding)) {
      return true;
    }

    final fallback = _aiService.fallbackProvider;
    return fallback != null &&
        fallback.isConfigured &&
        fallback.capabilities.contains(AICapability.embedding);
  }

  /// Re-chunks and re-embeds the content for a diary entry.
  /// Replaces any existing embeddings for this entry atomically.
  Future<void> updateEntryEmbeddings({
    required String entryId,
    required String content,
  }) async {
    final uid = _currentUserId();
    if (uid == null || uid.isEmpty || !isReady) return;

    final chunks = TextChunker.chunk(content);
    if (chunks.isEmpty || (chunks.length == 1 && chunks.first.isEmpty)) {
      await _local?.deleteForEntry(entryId);
      return;
    }

    final embeddingsList = <({int chunkId, String chunkText, List<double> vector, String model})>[];

    for (int i = 0; i < chunks.length; i++) {
      final chunkText = chunks[i];
      if (chunkText.trim().isEmpty) continue;

      try {
        final res = await _aiService.embed(AIEmbedRequest(text: chunkText));
        embeddingsList.add((
          chunkId: i,
          chunkText: chunkText,
          vector: res.embedding,
          model: res.model,
        ));
      } on AIError catch (_) {
        // Individual chunk failure should not crash editor save
        continue;
      } catch (_) {
        continue;
      }
    }

    if (embeddingsList.isNotEmpty && _local != null) {
      await _local.replaceAll(
        userId: uid,
        entryId: entryId,
        embeddings: embeddingsList,
      );
    }
  }

  /// Cleans up vector embeddings when an entry is deleted.
  Future<void> deleteEntryEmbeddings(String entryId) async {
    await _local?.deleteForEntry(entryId);
  }

  /// Performs semantic search: embeds the query and computes cosine similarity
  /// across all local embeddings for the current user.
  Future<List<SemanticSearchResult>> semanticSearch(
    String query, {
    int limit = 10,
    double threshold = 0.25,
  }) async {
    final uid = _currentUserId();
    if (uid == null || uid.isEmpty || !isReady || query.trim().isEmpty || _local == null) {
      return const [];
    }

    AIEmbedResponse queryEmbedding;
    try {
      queryEmbedding = await _aiService.embed(AIEmbedRequest(text: query.trim()));
    } catch (_) {
      return const [];
    }

    final rows = await _local.getAllForUser(uid);
    if (rows.isEmpty) return const [];

    // Map entryId -> best match result
    final bestMatches = <String, SemanticSearchResult>{};

    for (final row in rows) {
      if (row.vector.isEmpty) continue;

      final similarity = VectorMath.cosineSimilarity(queryEmbedding.embedding, row.vector);
      if (similarity < threshold) continue;

      final existing = bestMatches[row.entryId];
      if (existing == null || similarity > existing.score) {
        bestMatches[row.entryId] = SemanticSearchResult(
          entryId: row.entryId,
          score: similarity,
          matchedChunk: row.chunkText,
          searchType: SearchType.semantic,
        );
      }
    }

    final results = bestMatches.values.toList()
      ..sort((a, b) => b.score.compareTo(a.score));

    return results.take(limit).toList();
  }

  /// Indexes any existing entries that do not yet have vector embeddings.
  Future<int> backfill({
    required Future<List<DiaryEntry>> Function() fetchAllEntries,
    void Function(int processed, int total)? onProgress,
  }) async {
    final uid = _currentUserId();
    if (uid == null || !isReady || _local == null) return 0;

    final entries = await fetchAllEntries();
    final embeddedIds = await _local.embeddedEntryIds(uid);

    final unindexed = entries.where((e) => !embeddedIds.contains(e.id)).toList();
    int count = 0;

    for (int i = 0; i < unindexed.length; i++) {
      final entry = unindexed[i];
      await updateEntryEmbeddings(entryId: entry.id, content: entry.content);
      count++;
      onProgress?.call(i + 1, unindexed.length);
    }

    return count;
  }

  /// Total count of embeddings stored for current user.
  Future<int> count() async {
    final uid = _currentUserId();
    if (uid == null || _local == null) return 0;
    return _local.count(uid);
  }
}
