/// The mode used to produce search results.
enum SearchType {
  semantic,
  keyword,
  hybrid,
}

/// One semantic search result (spec §46, §64).
class SemanticSearchResult {
  const SemanticSearchResult({
    required this.entryId,
    required this.score,
    required this.matchedChunk,
    this.searchType = SearchType.semantic,
    this.metadata,
  });

  final String entryId;

  /// Relevance score (0.0–1.0). Higher = more relevant.
  final double score;

  /// The chunk text or excerpt that produced the best match (for preview).
  final String matchedChunk;

  /// Search method that retrieved this item.
  final SearchType searchType;

  /// Optional metadata (entry title, date, matched keywords, etc.).
  final Map<String, dynamic>? metadata;

  @override
  bool operator ==(Object other) =>
      other is SemanticSearchResult && other.entryId == entryId;

  @override
  int get hashCode => entryId.hashCode;
}
