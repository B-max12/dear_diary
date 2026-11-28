/// One content-resolved reflection for the history timeline (spec Task 16).
class ResolvedReflection {
  const ResolvedReflection({
    required this.date,
    required this.type,
    required this.response,
    required this.contentId,
    this.quote,
    this.quoteAuthor,
    this.puzzle,
    this.verseReference,
    this.verseTranslation,
  });

  final DateTime date;

  /// 'philosopher' | 'puzzle' | 'quran'
  final String type;

  final String? response;
  final String contentId;

  // Resolved content (null when lookup fails — graceful degradation).
  final String? quote;
  final String? quoteAuthor;
  final String? puzzle;
  final String? verseReference;
  final String? verseTranslation;

  /// Searchable text (response + content, lowercase).
  String get searchText => [
        response ?? '',
        quote ?? '',
        quoteAuthor ?? '',
        puzzle ?? '',
        verseReference ?? '',
        verseTranslation ?? '',
      ].join(' ').toLowerCase();
}
