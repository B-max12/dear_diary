import 'dart:math' as math;

/// Character offset of an embed inside Delta JSON ops.
/// Embeds count as ONE character (quill semantics). -1 when absent.
int offsetOfEmbedInDeltaJson(
  List<dynamic> ops,
  String embedKey,
  String embedData,
) {
  var offset = 0;
  for (final op in ops) {
    if (op is! Map) continue;
    final insert = op['insert'];
    if (insert is Map) {
      if (insert[embedKey] == embedData) return offset;
      offset += 1;
    } else if (insert is String) {
      offset += insert.length;
    }
  }
  return -1;
}

/// Heuristic scroll position for a character offset in the notebook
/// grid (Task 10 assumption 5 — estimate, not pixel-exact).
double estimateScrollForOffset({
  required int charOffset,
  required double gap,
  required double fontSize,
  required double usableWidth,
}) {
  final avgCharWidth = fontSize * 0.55;
  final charsPerLine = math.max(10.0, usableWidth / avgCharWidth);
  return (charOffset / charsPerLine) * gap;
}
