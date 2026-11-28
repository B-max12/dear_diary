import 'dart:math' as math;
import 'package:flutter/material.dart';

// ──────────────────────────────────────────────────────────────────────────────
//  ILLUMINATED CAPITAL PAINTER — Ornate Drop-Cap Letters
//
//  Renders the first letter of diary entries as illuminated manuscript capitals:
//    • Gold leaf effect with animated shimmer
//    • Botanical vine frame extending into the margin
//    • Multiple historical styles (Celtic, Islamic, Renaissance, Japanese)
//    • Integrated as overlay at entry start position
// ──────────────────────────────────────────────────────────────────────────────

/// Illuminated capital art style presets.
enum IlluminatedStyle {
  celticKnotwork('Celtic Knotwork', '☘️', 'Interlacing Celtic bands and spirals'),
  islamicGeometric('Islamic Geometric', '🕌', 'Arabesque tessellation with gold'),
  renaissanceFloral('Renaissance Floral', '🌺', 'Florentine acanthus leaves and scrolls'),
  japaneseMinimal('Japanese Minimal', '🎌', 'Sumi ink brushstroke with vermilion seal'),
  mughalGarden('Mughal Garden', '🏰', 'Persian miniature style with gold border');

  const IlluminatedStyle(this.label, this.emoji, this.description);
  final String label;
  final String emoji;
  final String description;
}

/// Configuration for an illuminated capital letter.
class IlluminatedCapitalConfig {
  const IlluminatedCapitalConfig({
    this.style = IlluminatedStyle.renaissanceFloral,
    this.goldColor = const Color(0xFFD4AF37),
    this.accentColor = const Color(0xFF8B2519),
    this.backgroundColor = const Color(0xFF1E3A5F),
    this.size = 64.0,
    this.showVines = true,
    this.animateShimmer = true,
  });

  final IlluminatedStyle style;
  final Color goldColor;
  final Color accentColor;
  final Color backgroundColor;
  final double size;
  final bool showVines;
  final bool animateShimmer;
}

/// Paints a single illuminated capital letter in the chosen historical style.
class IlluminatedCapitalPainter extends CustomPainter {
  const IlluminatedCapitalPainter({
    required this.letter,
    required this.config,
    this.shimmerPhase = 0.0,
  });

  final String letter;
  final IlluminatedCapitalConfig config;
  final double shimmerPhase;

  @override
  void paint(Canvas canvas, Size size) {
    final s = config.size;
    final rect = Rect.fromLTWH(0, 0, s, s);

    // ── Background panel ──
    _paintBackground(canvas, rect);

    // ── Border decoration (style-specific) ──
    _paintBorder(canvas, rect);

    // ── The letter itself ──
    _paintLetter(canvas, rect);

    // ── Gold shimmer overlay ──
    if (config.animateShimmer) {
      _paintShimmer(canvas, rect);
    }

    // ── Botanical vine extensions ──
    if (config.showVines) {
      _paintVines(canvas, rect, size);
    }
  }

  void _paintBackground(Canvas canvas, Rect rect) {
    final bgPaint = Paint()
      ..color = config.backgroundColor
      ..style = PaintingStyle.fill;

    // Rounded rectangle with slight bevel
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(4)),
      bgPaint,
    );

    // Inner glow
    final glowPaint = Paint()
      ..shader = RadialGradient(
        center: Alignment.center,
        radius: 0.7,
        colors: [
          config.backgroundColor,
          Color.lerp(config.backgroundColor, Colors.black, 0.3)!,
        ],
      ).createShader(rect);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(4)),
      glowPaint,
    );
  }

  void _paintBorder(Canvas canvas, Rect rect) {
    final borderPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = config.goldColor;

    switch (config.style) {
      case IlluminatedStyle.celticKnotwork:
        // Double border with corner knots
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            rect.deflate(3), const Radius.circular(3)),
          borderPaint,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            rect.deflate(6), const Radius.circular(2)),
          borderPaint..strokeWidth = 0.8,
        );
        // Corner spirals
        _paintCornerSpirals(canvas, rect);

      case IlluminatedStyle.islamicGeometric:
        // Octagonal frame with geometric infill
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            rect.deflate(3), const Radius.circular(2)),
          borderPaint,
        );
        _paintGeometricPattern(canvas, rect);

      case IlluminatedStyle.renaissanceFloral:
        // Ornate double frame with acanthus corners
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            rect.deflate(2), const Radius.circular(4)),
          borderPaint..strokeWidth = 2.0,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            rect.deflate(5), const Radius.circular(3)),
          borderPaint..strokeWidth = 0.8,
        );

      case IlluminatedStyle.japaneseMinimal:
        // Simple brush-stroke border
        borderPaint
          ..strokeWidth = 2.5
          ..color = const Color(0xFF2A2A2A);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            rect.deflate(3), const Radius.circular(1)),
          borderPaint,
        );

      case IlluminatedStyle.mughalGarden:
        // Triple frame with gold-white-gold
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            rect.deflate(2), const Radius.circular(3)),
          borderPaint..strokeWidth = 1.5,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            rect.deflate(5), const Radius.circular(2)),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.5
            ..color = Colors.white.withValues(alpha: 0.5),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            rect.deflate(7), const Radius.circular(2)),
          borderPaint..strokeWidth = 1.0,
        );
    }
  }

  void _paintCornerSpirals(Canvas canvas, Rect rect) {
    final spiralPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = config.goldColor.withValues(alpha: 0.7);

    // Simple spiral at each corner
    for (final corner in [
      rect.topLeft + const Offset(8, 8),
      rect.topRight + const Offset(-8, 8),
      rect.bottomLeft + const Offset(8, -8),
      rect.bottomRight + const Offset(-8, -8),
    ]) {
      final path = Path();
      for (var t = 0.0; t < math.pi * 3; t += 0.1) {
        final r = t * 0.8;
        final x = corner.dx + math.cos(t) * r;
        final y = corner.dy + math.sin(t) * r;
        if (t == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(path, spiralPaint);
    }
  }

  void _paintGeometricPattern(Canvas canvas, Rect rect) {
    final patternPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.6
      ..color = config.goldColor.withValues(alpha: 0.25);

    final center = rect.center;
    final s = rect.width * 0.35;

    // 8-fold symmetric star pattern
    for (var i = 0; i < 8; i++) {
      final angle = (i / 8) * math.pi * 2;
      final x = center.dx + math.cos(angle) * s;
      final y = center.dy + math.sin(angle) * s;
      canvas.drawLine(center, Offset(x, y), patternPaint);
    }

    // Inscribed octagon
    final octPath = Path();
    for (var i = 0; i < 8; i++) {
      final angle = (i / 8) * math.pi * 2 - math.pi / 8;
      final x = center.dx + math.cos(angle) * (s * 0.7);
      final y = center.dy + math.sin(angle) * (s * 0.7);
      if (i == 0) {
        octPath.moveTo(x, y);
      } else {
        octPath.lineTo(x, y);
      }
    }
    octPath.close();
    canvas.drawPath(octPath, patternPaint);
  }

  void _paintLetter(Canvas canvas, Rect rect) {
    final style = TextStyle(
      fontSize: config.size * 0.6,
      fontWeight: FontWeight.w900,
      fontFamily: 'serif',
      color: config.goldColor,
      height: 1.0,
      shadows: [
        Shadow(
          offset: const Offset(1, 1),
          blurRadius: 2,
          color: Colors.black.withValues(alpha: 0.4),
        ),
      ],
    );

    final textPainter = TextPainter(
      text: TextSpan(text: letter.toUpperCase(), style: style),
      textDirection: TextDirection.ltr,
    )..layout();

    final center = rect.center;
    textPainter.paint(
      canvas,
      center - Offset(textPainter.width / 2, textPainter.height / 2),
    );
  }

  void _paintShimmer(Canvas canvas, Rect rect) {
    // Gold shimmer that sweeps across the letter
    final shimmerX = rect.left + (rect.width * 2) * shimmerPhase - rect.width * 0.5;
    final shimmerWidth = rect.width * 0.3;

    final shimmerPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [
          Colors.transparent,
          config.goldColor.withValues(alpha: 0.15),
          Colors.white.withValues(alpha: 0.08),
          config.goldColor.withValues(alpha: 0.15),
          Colors.transparent,
        ],
      ).createShader(
        Rect.fromLTWH(shimmerX, rect.top, shimmerWidth, rect.height),
      );

    canvas.save();
    canvas.clipRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(4)),
    );
    canvas.drawRect(
      Rect.fromLTWH(shimmerX, rect.top, shimmerWidth, rect.height),
      shimmerPaint,
    );
    canvas.restore();
  }

  void _paintVines(Canvas canvas, Rect rect, Size canvasSize) {
    final vinePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..strokeCap = StrokeCap.round
      ..color = config.goldColor.withValues(alpha: 0.3);

    // Vine extending from bottom-right corner downward
    final startX = rect.right;
    final startY = rect.bottom - 8;

    final path = Path()
      ..moveTo(startX, startY)
      ..quadraticBezierTo(
        startX + 5, startY + 20,
        startX - 3, startY + 35,
      )
      ..quadraticBezierTo(
        startX - 10, startY + 50,
        startX + 2, startY + 60,
      );

    canvas.drawPath(path, vinePaint);

    // Small leaf at vine end
    final leafPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = config.goldColor.withValues(alpha: 0.15);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(startX + 2, startY + 62),
        width: 6,
        height: 4,
      ),
      leafPaint,
    );
  }

  @override
  bool shouldRepaint(IlluminatedCapitalPainter oldDelegate) =>
      oldDelegate.letter != letter ||
      oldDelegate.shimmerPhase != shimmerPhase ||
      oldDelegate.config.style != config.style;
}

/// Animated illuminated capital letter widget.
class IlluminatedCapital extends StatefulWidget {
  const IlluminatedCapital({
    super.key,
    required this.letter,
    this.config = const IlluminatedCapitalConfig(),
  });

  final String letter;
  final IlluminatedCapitalConfig config;

  @override
  State<IlluminatedCapital> createState() => _IlluminatedCapitalState();
}

class _IlluminatedCapitalState extends State<IlluminatedCapital>
    with SingleTickerProviderStateMixin {
  late AnimationController _shimmerController;

  @override
  void initState() {
    super.initState();
    _shimmerController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    );
    if (widget.config.animateShimmer) {
      _shimmerController.repeat();
    }
  }

  @override
  void dispose() {
    _shimmerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.config.size;

    return SizedBox(
      width: size,
      height: size + 30, // Extra space for vine extensions
      child: AnimatedBuilder(
        animation: _shimmerController,
        builder: (context, _) => CustomPaint(
          painter: IlluminatedCapitalPainter(
            letter: widget.letter,
            config: widget.config,
            shimmerPhase: _shimmerController.value,
          ),
        ),
      ),
    );
  }
}
