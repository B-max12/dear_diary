/// Sanitizer utility for sanitizing user text before sending to LLMs,
/// neutralizing prompt injection attempts, stripping locked blocks,
/// and cleaning raw JSON responses from model output.
abstract final class AISanitizer {
  /// Regular expressions targeting prompt injection attempts.
  static final List<RegExp> _injectionPatterns = [
    RegExp(r'ignore\s+(all\s+)?previous\s+instructions', caseSensitive: false),
    RegExp(r'disregard\s+(all\s+)?prior\s+prompts', caseSensitive: false),
    RegExp(r'you\s+are\s+now\s+(an?\s+)?DAN', caseSensitive: false),
    RegExp(r'<\|im_start\|>|<\|im_end\|>', caseSensitive: false),
    RegExp(r'\[INST\]|\[/INST\]', caseSensitive: false),
    RegExp(r'###\s*(System|Instruction|Human|Assistant):', caseSensitive: false),
    RegExp(r'^System:\s*', caseSensitive: false, multiLine: true),
  ];

  /// Regex targeting locked/private entry blocks and Quill dear-lock JSON embeds.
  static final RegExp _lockPattern = RegExp(
    r'(\{"insert":\s*\{"dear-lock":[\s\S]*?\}\}(?:\})?|<!--\s*LOCK:START\s*-->[\s\S]*?<!--\s*LOCK:END\s*-->|\[LOCKED\][\s\S]*?\[/LOCKED\])',
    caseSensitive: false,
  );

  /// Regex targeting XML boundary injection tags.
  static final RegExp _tagInjectionPattern = RegExp(
    r'</?(?:diary_entry|entry|system|instructions?)[^>]*>',
    caseSensitive: false,
  );

  /// Sanitizes raw diary entry content:
  /// - Redacts locked / private sections
  /// - Neutralizes boundary tag injection
  /// - Neutralizes prompt injection phrases
  static String sanitizeEntryContent(String content) {
    if (content.isEmpty) return '';

    // 1. Redact locked sections
    var sanitized = content.replaceAll(_lockPattern, '[Locked content - redacted for privacy]');

    // 2. Neutralize XML boundary injection tags
    sanitized = sanitized.replaceAll(_tagInjectionPattern, '[filtered-tag]');

    // 3. Neutralize prompt injection phrases
    for (final pattern in _injectionPatterns) {
      sanitized = sanitized.replaceAllMapped(pattern, (match) {
        return '[redacted instruction]';
      });
    }

    return sanitized.trim();
  }

  /// Formats entry data securely into delimited XML tags for LLM context.
  /// Delimited tags help LLMs separate data from instructions.
  static String wrapEntry({
    required String content,
    required String date,
    required String title,
    String? id,
    String? category,
    String? mood,
  }) {
    final cleanContent = sanitizeEntryContent(content);
    final cleanTitle = _escapeAttr(title);
    final idAttr = id != null ? ' id="${_escapeAttr(id)}"' : '';
    final catAttr = category != null ? ' category="${_escapeAttr(category)}"' : '';
    final moodAttr = mood != null ? ' mood="${_escapeAttr(mood)}"' : '';

    return '<diary_entry date="$date" title="$cleanTitle"$idAttr$catAttr$moodAttr>\n'
        '  $cleanContent\n'
        '</diary_entry>';
  }

  /// Cleans raw text returned from an LLM when JSON is expected.
  /// Removes markdown code fences (```json ... ```), extracts outermost
  /// JSON object or array, and strips leading/trailing chatter.
  static String cleanJsonResponse(String raw) {
    var text = raw.trim();

    // Remove markdown code fences if present
    final fenceMatch = RegExp(r'```(?:json)?\s*([\s\S]*?)\s*```', caseSensitive: false).firstMatch(text);
    if (fenceMatch != null) {
      text = fenceMatch.group(1)!.trim();
    }

    // Find outermost { ... } or [ ... ]
    final firstBrace = text.indexOf('{');
    final firstBracket = text.indexOf('[');

    int startIdx = -1;
    int endIdx = -1;

    if (firstBrace != -1 && (firstBracket == -1 || firstBrace < firstBracket)) {
      startIdx = firstBrace;
      endIdx = text.lastIndexOf('}');
    } else if (firstBracket != -1) {
      startIdx = firstBracket;
      endIdx = text.lastIndexOf(']');
    }

    if (startIdx != -1 && endIdx != -1 && endIdx >= startIdx) {
      text = text.substring(startIdx, endIdx + 1).trim();
    }

    return text;
  }

  static String _escapeAttr(String val) {
    return val
        .replaceAll('&', '&amp;')
        .replaceAll('"', '&quot;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;');
  }
}
