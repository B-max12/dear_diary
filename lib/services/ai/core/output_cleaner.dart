/// Universal output cleaner that strips ALL markdown formatting artifacts
/// from Safina's AI-generated text. Applied everywhere AI text is displayed.
///
/// This is a critical, safety-first class — it must NEVER allow raw markdown
/// symbols (#, *, **, _, __, `, ---) to reach the UI.
abstract final class OutputCleaner {
  /// Strips all markdown formatting from [raw] text, returning clean
  /// conversational prose suitable for display.
  static String clean(String raw) {
    if (raw.isEmpty) return raw;

    var text = raw;

    // 1. Strip heading hashes: "## Heading" → "Heading"
    text = text.replaceAll(RegExp(r'^#{1,6}\s*', multiLine: true), '');

    // 2. Convert bold-italic (***text***) → text
    text = text.replaceAllMapped(
      RegExp(r'\*{3}(.+?)\*{3}'),
      (m) => m.group(1)!,
    );

    // 3. Convert bold (**text** or __text__) → text
    text = text.replaceAllMapped(
      RegExp(r'\*{2}(.+?)\*{2}'),
      (m) => m.group(1)!,
    );
    text = text.replaceAllMapped(
      RegExp(r'__(.+?)__'),
      (m) => m.group(1)!,
    );

    // 4. Convert italic (*text* or _text_) → text
    //    Careful: don't strip underscores inside_words or contractions (don't)
    text = text.replaceAllMapped(
      RegExp(r'(?<!\w)\*(.+?)\*(?!\w)'),
      (m) => m.group(1)!,
    );
    text = text.replaceAllMapped(
      RegExp(r'(?<!\w)_(.+?)_(?!\w)'),
      (m) => m.group(1)!,
    );

    // 5. Strip code backticks: `code` → code
    text = text.replaceAllMapped(
      RegExp(r'`(.+?)`'),
      (m) => m.group(1)!,
    );

    // 6. Convert markdown bullet points to clean bullets
    //    "- item" or "* item" → "• item"
    text = text.replaceAll(RegExp(r'^\*\s+', multiLine: true), '• ');
    text = text.replaceAll(RegExp(r'^-\s+', multiLine: true), '• ');

    // 7. Strip horizontal rules (--- or ***)
    text = text.replaceAll(RegExp(r'^[-*]{3,}\s*$', multiLine: true), '');

    // 8. Strip blockquote markers
    text = text.replaceAll(RegExp(r'^>\s?', multiLine: true), '');

    // 9. Strip numbered list formatting but keep content
    // "1. item" → "item"  (keep the text, strip the number prefix)
    // Actually preserve numbered lists as they're useful for readability

    // 10. Strip stray asterisks that might remain
    text = text.replaceAll(RegExp(r'^\*{1,3}\s*$', multiLine: true), '');

    // 11. Collapse 3+ consecutive newlines → 2 (max one blank line)
    text = text.replaceAll(RegExp(r'\n{3,}'), '\n\n');

    // 12. Trim trailing whitespace per line
    text = text.replaceAll(RegExp(r'[ \t]+$', multiLine: true), '');

    // 13. Final trim
    text = text.trim();

    return text;
  }

  /// Returns true if the text contains any raw markdown formatting that
  /// should have been cleaned. Useful for debug assertions.
  static bool containsMarkdown(String text) {
    if (text.isEmpty) return false;
    // Check for heading hashes at line starts
    if (RegExp(r'^#{1,6}\s', multiLine: true).hasMatch(text)) return true;
    // Check for bold/italic markers
    if (text.contains('**') || text.contains('__')) return true;
    // Check for code backticks
    if (text.contains('`')) return true;
    return false;
  }
}
