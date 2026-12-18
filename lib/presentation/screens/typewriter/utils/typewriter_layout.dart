/// A single visual line on the typewriter platen after word wrapping.
class WrappedLine {
  const WrappedLine({
    required this.text,
    required this.startOffset,
    required this.endOffset,
    required this.endedWithNewline,
  });

  final String text;
  final int startOffset;
  final int endOffset;
  final bool endedWithNewline;
}

/// Complete layout snapshot for the active typewriter sheet.
class TypewriterLayoutResult {
  const TypewriterLayoutResult({
    required this.lines,
    required this.cursorLineIndex,
    required this.cursorColumn,
    required this.maxCharsPerLine,
  });

  final List<WrappedLine> lines;
  final int cursorLineIndex;
  final int cursorColumn;
  final int maxCharsPerLine;

  int get lineCount => lines.length;

  /// True when the cursor is within the last 4 columns of the line width.
  bool get isNearRightMargin =>
      cursorColumn >= (maxCharsPerLine - 4).clamp(1, maxCharsPerLine);

  /// True when the cursor crosses ~85% of the line width (classic margin bell).
  bool get hasCrossedBellMargin =>
      cursorColumn >= (maxCharsPerLine * 0.85).floor();
}

/// Deterministic monospace word-wrapping & cursor mapping engine for the
/// mechanical typewriter sheet.
class TypewriterLayoutEngine {
  const TypewriterLayoutEngine._();

  static TypewriterLayoutResult compute({
    required String text,
    required int maxCharsPerLine,
    int? cursorOffset,
  }) {
    final int safeMax = maxCharsPerLine.clamp(12, 80);
    final int clampedCursor =
        (cursorOffset ?? text.length).clamp(0, text.length);

    final List<WrappedLine> lines = <WrappedLine>[];
    int pos = 0;

    while (pos <= text.length) {
      final int newlineIdx = text.indexOf('\n', pos);
      final bool hasNewline = newlineIdx != -1;
      final int paraEnd = hasNewline ? newlineIdx : text.length;

      if (pos == paraEnd) {
        lines.add(
          WrappedLine(
            text: '',
            startOffset: pos,
            endOffset: pos,
            endedWithNewline: hasNewline,
          ),
        );
      } else {
        int lineStart = pos;
        while (lineStart < paraEnd) {
          final int remaining = paraEnd - lineStart;
          if (remaining <= safeMax) {
            lines.add(
              WrappedLine(
                text: text.substring(lineStart, paraEnd),
                startOffset: lineStart,
                endOffset: paraEnd,
                endedWithNewline: hasNewline,
              ),
            );
            lineStart = paraEnd;
          } else {
            // Find the last space within the allowed line width to word-wrap cleanly.
            final int searchLimit = lineStart + safeMax;
            int breakAt = -1;
            for (int i = searchLimit; i > lineStart; i--) {
              if (text.codeUnitAt(i - 1) == 0x20) {
                breakAt = i;
                break;
              }
            }

            if (breakAt <= lineStart) {
              // Single word longer than a line: hard-wrap at safeMax.
              breakAt = searchLimit;
            }

            lines.add(
              WrappedLine(
                text: text.substring(lineStart, breakAt),
                startOffset: lineStart,
                endOffset: breakAt,
                endedWithNewline: false,
              ),
            );
            lineStart = breakAt;
          }
        }
      }

      if (!hasNewline) {
        break;
      }
      pos = paraEnd + 1;
      // Note: if text ends with '\n', pos == text.length, so one final empty
      // line is added on the next iteration (carriage sits at left margin of new line).
    }

    if (lines.isEmpty) {
      lines.add(
        const WrappedLine(
          text: '',
          startOffset: 0,
          endOffset: 0,
          endedWithNewline: false,
        ),
      );
    }

    int cursorLine = lines.length - 1;
    int cursorCol = lines.last.text.length;

    for (int i = 0; i < lines.length; i++) {
      final WrappedLine line = lines[i];
      if (clampedCursor >= line.startOffset && clampedCursor <= line.endOffset) {
        // If this line soft-wrapped right at clampedCursor, prefer placing
        // the carriage on the start of the next line when the current line is full.
        final bool hasSoftNext =
            !line.endedWithNewline &&
            i + 1 < lines.length &&
            lines[i + 1].startOffset == clampedCursor;
        if (hasSoftNext && line.text.length >= safeMax) {
          cursorLine = i + 1;
          cursorCol = 0;
        } else {
          cursorLine = i;
          cursorCol = clampedCursor - line.startOffset;
        }
        break;
      }
    }

    return TypewriterLayoutResult(
      lines: lines,
      cursorLineIndex: cursorLine,
      cursorColumn: cursorCol.clamp(0, safeMax),
      maxCharsPerLine: safeMax,
    );
  }
}

