import 'dart:convert';

/// Splits diary content into overlapping semantic chunks for embedding generation.
abstract final class TextChunker {
  /// Extracts plain text from content (handling plain strings or Quill Delta JSON).
  static String extractPlainText(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';

    // Check if it's a Quill Delta JSON array: [{"insert": "hello"}, ...]
    if (trimmed.startsWith('[') && trimmed.endsWith(']')) {
      try {
        final parsed = jsonDecode(trimmed);
        if (parsed is List) {
          final buffer = StringBuffer();
          for (final op in parsed) {
            if (op is Map && op['insert'] is String) {
              buffer.write(op['insert']);
            }
          }
          final extracted = buffer.toString().trim();
          if (extracted.isNotEmpty) return extracted;
        }
      } catch (_) {
        // Fall back to raw string
      }
    }

    return trimmed;
  }

  /// Chunks [content] into segments of ~[targetWords] words with [overlapWords] overlap.
  /// Preserves paragraph structure where possible.
  /// Returns `['']` if empty.
  static List<String> chunk(
    String content, {
    int targetWords = 100,
    int overlapWords = 20,
    int maxWords = 500,
  }) {
    final plainText = extractPlainText(content);
    if (plainText.isEmpty) return const [''];

    final paragraphs = plainText.split(RegExp(r'\n\s*\n'));
    final allWords = <String>[];

    for (final p in paragraphs) {
      final pWords = p.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
      allWords.addAll(pWords);
    }

    if (allWords.isEmpty) return const [''];
    if (allWords.length <= targetWords) return [allWords.join(' ')];

    final effectiveTarget = targetWords.clamp(20, maxWords);
    final effectiveOverlap = overlapWords.clamp(0, effectiveTarget ~/ 2);
    final step = effectiveTarget - effectiveOverlap;

    final chunks = <String>[];
    int start = 0;

    while (start < allWords.length) {
      final end = (start + effectiveTarget).clamp(0, allWords.length);
      final segment = allWords.sublist(start, end).join(' ');

      // If this is a small remainder chunk (< 1/3 of target) and we already have chunks,
      // append to the last chunk instead of making a tiny separate chunk.
      if (chunks.isNotEmpty && (end - start) < (effectiveTarget ~/ 3)) {
        chunks[chunks.length - 1] = '${chunks.last} $segment';
        break;
      }

      chunks.add(segment);
      start += step;

      // Avoid infinite loop if step <= 0
      if (step <= 0) break;
    }

    return chunks;
  }
}
