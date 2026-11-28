import '../../../domain/entities/diary_entry.dart';
import '../../../domain/entities/diary_search_query.dart';
import '../../../domain/entities/semantic_search.dart';
import '../../../domain/repositories/diary_repository.dart';
import 'embedding_service.dart';

/// Hybrid search engine combining exact keyword retrieval with semantic vector search
/// using Reciprocal Rank Fusion (RRF).
class HybridSearch {
  const HybridSearch({
    required DiaryRepository diaryRepository,
    required EmbeddingService embeddingService,
  })  : _diaryRepo = diaryRepository,
        _embeddingService = embeddingService;

  final DiaryRepository _diaryRepo;
  final EmbeddingService _embeddingService;

  /// Executes hybrid search combining keyword and semantic ranking.
  Future<List<SemanticSearchResult>> search(
    DiarySearchQuery query, {
    int limit = 15,
    int rrfK = 60,
  }) async {
    if (!query.hasTerm) return const [];

    // 1. Run keyword search
    final keywordEntries = await _diaryRepo.search(query);

    // 2. Run semantic search if ready
    List<SemanticSearchResult> semanticResults = const [];
    if (_embeddingService.isReady) {
      try {
        semanticResults = await _embeddingService.semanticSearch(
          query.term,
          limit: limit * 2,
        );
      } catch (_) {
        semanticResults = const [];
      }
    }

    // If semantic search is unavailable, return keyword results wrapped
    if (semanticResults.isEmpty) {
      return keywordEntries.take(limit).map((entry) {
        return SemanticSearchResult(
          entryId: entry.id,
          score: 1.0,
          matchedChunk: _extractPreview(entry),
          searchType: SearchType.keyword,
          metadata: {'title': entry.title, 'date': entry.entryDate.toIso8601String()},
        );
      }).toList();
    }

    // 3. Reciprocal Rank Fusion (RRF)
    final fusedScores = <String, double>{};
    final previews = <String, String>{};
    final metadataMap = <String, Map<String, dynamic>>{};

    // Map keyword ranks (1-indexed)
    for (int i = 0; i < keywordEntries.length; i++) {
      final entry = keywordEntries[i];
      final rank = i + 1;
      fusedScores[entry.id] = (fusedScores[entry.id] ?? 0.0) + (1.0 / (rrfK + rank));
      previews[entry.id] = _extractPreview(entry);
      metadataMap[entry.id] = {
        'title': entry.title,
        'date': entry.entryDate.toIso8601String(),
        'keywordRank': rank,
      };
    }

    // Map semantic ranks (1-indexed)
    for (int i = 0; i < semanticResults.length; i++) {
      final sem = semanticResults[i];
      final rank = i + 1;
      fusedScores[sem.entryId] = (fusedScores[sem.entryId] ?? 0.0) + (1.0 / (rrfK + rank));

      // Prefer semantic matched chunk as preview if available
      if (sem.matchedChunk.isNotEmpty) {
        previews[sem.entryId] = sem.matchedChunk;
      }

      final meta = metadataMap[sem.entryId] ?? {};
      meta['semanticRank'] = rank;
      meta['semanticCosine'] = sem.score;
      metadataMap[sem.entryId] = meta;
    }

    // Max possible theoretical RRF score is rank 1 in both lists: (1 / (K + 1)) * 2
    final maxPossibleScore = (1.0 / (rrfK + 1)) * 2.0;

    final sortedEntries = fusedScores.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return sortedEntries.take(limit).map((e) {
      final normalizedScore = (e.value / maxPossibleScore).clamp(0.0, 1.0);
      return SemanticSearchResult(
        entryId: e.key,
        score: normalizedScore,
        matchedChunk: previews[e.key] ?? '',
        searchType: SearchType.hybrid,
        metadata: metadataMap[e.key],
      );
    }).toList();
  }

  String _extractPreview(DiaryEntry entry) {
    if (entry.title != null && entry.title!.isNotEmpty) {
      return entry.title!;
    }
    final content = entry.content.trim();
    if (content.length <= 150) return content;
    return '${content.substring(0, 150)}...';
  }
}
