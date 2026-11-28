/// A diary search request: keyword term + filters (spec §65, §66).
///
/// Immutable value object. The search term is split into words (AND
/// semantics) and each word is LIKE-escaped so user input containing
/// '%' or '_' is matched literally, never as a wildcard.
class DiarySearchQuery {
  const DiarySearchQuery({
    this.term = '',
    this.categoryId,
    this.moodId,
    this.dateFrom,
    this.dateTo,
    this.hasPhoto,
    this.hasAudio,
    this.minWords,
    this.maxWords,
  });

  final String term;
  final String? categoryId;
  final String? moodId;

  /// Inclusive date range (date-only).
  final DateTime? dateFrom;
  final DateTime? dateTo;

  /// Tri-state media filters: null = any, true = must have, false = must
  /// NOT have.
  final bool? hasPhoto;
  final bool? hasAudio;

  /// Word-count filter (spec §66) — query-layer capability; surfaced in
  /// the UI with Statistics (Task 13).
  final int? minWords;
  final int? maxWords;

  bool get hasTerm => term.trim().isNotEmpty;

  bool get hasFilters =>
      categoryId != null ||
      moodId != null ||
      dateFrom != null ||
      dateTo != null ||
      hasPhoto != null ||
      hasAudio != null ||
      minWords != null ||
      maxWords != null;

  /// True when nothing is requested — repositories return nothing and
  /// never full-scan the diary for an empty query.
  bool get isEmpty => !hasTerm && !hasFilters;

  /// Pre-split, LIKE-escaped search words (multi-word = AND semantics).
  /// Each '%' / '_' / '\' is escaped so it matches literally.
  List<String> get searchWords {
    final trimmed = term.trim();
    if (trimmed.isEmpty) return const [];
    return trimmed
        .split(RegExp(r'\s+'))
        .map((word) => word
            .replaceAll('\\', r'\\')
            .replaceAll('%', r'\%')
            .replaceAll('_', r'\_'))
        .toList();
  }

  /// Sentinel for "leave this field unchanged" in [withValues] — lets
  /// callers SET a nullable field to null explicitly.
  static const Object _keep = Object();

  /// Returns a copy with the given fields REPLACED (unlike copyWith,
  /// passing null actually clears nullable fields).
  DiarySearchQuery withValues({
    String? term,
    Object? categoryId = _keep,
    Object? moodId = _keep,
    Object? dateFrom = _keep,
    Object? dateTo = _keep,
    Object? hasPhoto = _keep,
    Object? hasAudio = _keep,
    Object? minWords = _keep,
    Object? maxWords = _keep,
  }) {
    return DiarySearchQuery(
      term: term ?? this.term,
      categoryId: _take(categoryId, this.categoryId),
      moodId: _take(moodId, this.moodId),
      dateFrom: _take(dateFrom, this.dateFrom),
      dateTo: _take(dateTo, this.dateTo),
      hasPhoto: _take(hasPhoto, this.hasPhoto),
      hasAudio: _take(hasAudio, this.hasAudio),
      minWords: _take(minWords, this.minWords),
      maxWords: _take(maxWords, this.maxWords),
    );
  }

  static T? _take<T>(Object? value, T? current) =>
      identical(value, _keep) ? current : value as T?;
}
