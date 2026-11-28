/// Builds a one-line preview of diary content for search results,
/// anchored on the first matching word (spec §65 "relevant preview").
abstract final class SearchSnippet {
  /// Whitespace is collapsed so the preview is a single line. The window
  /// is centered-ish on the first term word found in the content; '…'
  /// marks truncation on either side.
  static String build({
    required String content,
    required String term,
    int maxLength = 120,
  }) {
    final normalized = content.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (normalized.isEmpty) return '';

    final limit = maxLength < 12 ? 12 : maxLength;

    var index = _anchorIndex(normalized, term);
    if (index < 0) index = 0;

    var start = index - (limit ~/ 3);
    if (start < 0) start = 0;
    if (start > normalized.length - limit) {
      start = (normalized.length - limit).clamp(0, normalized.length);
    }

    var end = start + limit;
    if (end > normalized.length) end = normalized.length;

    final prefix = start > 0 ? '… ' : '';
    final suffix = end < normalized.length ? ' …' : '';
    return '$prefix${normalized.substring(start, end)}$suffix';
  }

  /// Index of the FIRST term word that actually appears in the content
  /// (case-insensitive); -1 when no word matches.
  static int _anchorIndex(String normalized, String term) {
    final trimmed = term.trim();
    if (trimmed.isEmpty) return -1;
    final lowered = normalized.toLowerCase();
    for (final word in trimmed.split(RegExp(r'\s+'))) {
      if (word.isEmpty) continue;
      final index = lowered.indexOf(word.toLowerCase());
      if (index >= 0) return index;
    }
    return -1;
  }
}
