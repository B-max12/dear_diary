import 'package:flutter/material.dart';

import '../../domain/entities/notebook_settings.dart';

/// Draws: page color → continuous horizontal ruling → vertical margin
/// line. Cheap (≈ height/gap lines) and repaints only on scroll/resize.
class NotebookLinesPainter extends CustomPainter {
  const NotebookLinesPainter({
    required this.paper,
    required this.gap,
    required this.marginX,
    required this.paddingTop,
    required this.offset,
    this.baselineOffset,
    this.showLines = false,
  });

  final NotebookPaperColors paper;
  final bool showLines;

  /// Distance between ruling lines = one body line box.
  final double gap;

  /// X position of the vertical margin line.
  final double marginX;

  /// Editor's top padding (phase anchor).
  final double paddingTop;

  /// Current editor scroll offset.
  final double offset;

  /// Baseline measured from the editor's line box, rather than a guessed
  /// fraction of the line gap.  The old fractional approach was the source of
  /// the visibly drifting rules when font size or glyph metrics changed.
  final double? baselineOffset;

  /// Dart's % is non-negative for a positive divisor → always in
  /// [0, gap) — safe for negative (scrolled past) values.
  static double normalizePhase(double value, double gap) => value % gap;

  /// Y positions of the ruling lines for a viewport of [height].
  /// Pure — unit-testable.
  static List<double> linePositions({
    required double height,
    required double gap,
    required double startPhase,
  }) {
    final positions = <double>[];
    for (var y = startPhase; y < height; y += gap) {
      positions.add(y);
    }
    return positions;
  }

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Page
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = paper.page,
    );

    if (!showLines) return;

    // 2. Ruling — phase keeps lines glued to the content while scrolling.
    final phase = normalizePhase(
      paddingTop + (baselineOffset ?? gap * .65) - offset,
      gap,
    );
    final linePaint = Paint()
      ..color = paper.line
      ..strokeWidth = 1;
    for (final y in linePositions(
      height: size.height,
      gap: gap,
      startPhase: phase,
    )) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), linePaint);
    }

    // 3. Margin line
    final marginPaint = Paint()
      ..color = paper.margin
      ..strokeWidth = 1.2;
    canvas.drawLine(
      Offset(marginX, 0),
      Offset(marginX, size.height),
      marginPaint,
    );
  }

  @override
  bool shouldRepaint(NotebookLinesPainter oldDelegate) =>
      oldDelegate.paper != paper ||
      oldDelegate.gap != gap ||
      oldDelegate.marginX != marginX ||
      oldDelegate.paddingTop != paddingTop ||
      oldDelegate.offset != offset ||
      oldDelegate.baselineOffset != baselineOffset;
}

/// Keeps the paper painter and Quill's serif body style on the same measured
/// baseline. TextPainter uses the platform's real font metrics.
abstract final class NotebookLineMetrics {
  static double baselineOffset({
    required BuildContext context,
    required double fontSize,
    required double lineGap,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: 'Ag',
        style: TextStyle(
          fontFamily: 'serif',
          fontSize: fontSize,
          height: lineGap / fontSize,
        ),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context).clamp(
        minScaleFactor: 1,
        maxScaleFactor: 1,
      ),
    )..layout();
    return (lineGap - painter.height) / 2 + painter.computeDistanceToActualBaseline(TextBaseline.alphabetic);
  }
}

/// The vintage notebook page (spec §16, §17):
///  - ruling lines ALWAYS visible (painted behind the editor)
///  - lines scroll WITH the content (scroll-listener phase)
///  - fixed 2-slot page header keeps the grid phase intact below it
class NotebookPaper extends StatelessWidget {
  const NotebookPaper({
    super.key,
    required this.child,
    required this.paper,
    required this.gap,
    required this.marginX,
    this.paddingTop = 20,
    this.scrollController,
    this.header,
    this.baselineOffset,
    this.showLines = false,
    this.paperTemplate = VintagePaperTemplate.none,
  });

  final Widget child;
  final NotebookPaperColors paper;
  final double gap;
  final double marginX;
  final double paddingTop;
  final ScrollController? scrollController;
  final Widget? header;
  final double? baselineOffset;
  final bool showLines;
  final VintagePaperTemplate paperTemplate;

  @override
  Widget build(BuildContext context) {
    final hasTemplate = paperTemplate.assetOrUrl != null;

    Widget buildPainter() {
      return CustomPaint(
        painter: NotebookLinesPainter(
          paper: hasTemplate
              ? NotebookPaperColors(
                  page: Colors.transparent,
                  line: paper.line.withValues(alpha: 0.45),
                  margin: paper.margin.withValues(alpha: 0.45),
                )
              : paper,
          gap: gap,
          marginX: marginX,
          paddingTop: paddingTop,
          offset: scrollController?.hasClients == true
              ? scrollController!.offset
              : 0.0,
          baselineOffset: baselineOffset,
          showLines: showLines,
        ),
      );
    }

    return Stack(
      children: [
        if (hasTemplate)
          Positioned.fill(
            child: DecoratedBox(
              decoration: const BoxDecoration(color: Color(0xFFF5EBD6)),
              child: Opacity(
                opacity: 0.96,
                child: paperTemplate.isNetwork
                    ? Image.network(
                        paperTemplate.assetOrUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) =>
                            const ColoredBox(color: Color(0xFFF5EBD6)),
                      )
                    : Image.asset(
                        paperTemplate.assetOrUrl!,
                        fit: BoxFit.cover,
                      ),
              ),
            ),
          ),
        Positioned.fill(
          child: scrollController == null
              ? buildPainter()
              : AnimatedBuilder(
                  animation: scrollController!,
                  builder: (context, _) => buildPainter(),
                ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (header != null)
              // Fixed 2-slot header with solid/translucent background → prevents bleed-through on scroll.
              Container(
                color: hasTemplate
                    ? paper.page.withValues(alpha: 0.72)
                    : paper.page,
                height: gap * 2,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(marginX + 12, 14, 20, 0),
                  child: header,
                ),
              ),
            Expanded(child: child),
          ],
        ),
      ],
    );
  }
}
