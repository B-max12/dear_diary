/// Text statistics for diary content.
abstract final class TextMetrics {
  /// Counts whitespace-separated words.
  static int countWords(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return 0;
    return trimmed.split(RegExp(r'\s+')).length;
  }
}
