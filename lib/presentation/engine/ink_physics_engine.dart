import 'package:flutter/material.dart';

// ──────────────────────────────────────────────────────────────────────────────
//  INK PHYSICS ENGINE — Master Scribe's Ink Simulation
//
//  Simulates realistic fountain pen ink with:
//    • Wet-to-dry transitions (shine → set → dry)
//    • Pressure-sensitive stroke width variation
//    • Natural bleed on textured papers
//    • Ink color aging over time
// ──────────────────────────────────────────────────────────────────────────────

/// The style of writing instrument, each with unique rendering characteristics.
enum InkStyle {
  fountain('Fountain Pen', '🖋️', 'Classic nib with wet ink flow'),
  ballpoint('Ballpoint', '🖊️', 'Smooth and consistent'),
  brush('Brush Pen', '🖌️', 'Expressive wide strokes'),
  quill('Quill', '🪶', 'Historic dip pen with natural variation'),
  pencil('Pencil', '✏️', 'Graphite with soft edges');

  const InkStyle(this.label, this.emoji, this.description);
  final String label;
  final String emoji;
  final String description;
}

/// A single point in an ink stroke with pressure and timing metadata.
class InkPoint {
  const InkPoint({
    required this.x,
    required this.y,
    this.pressure = 0.5,
    required this.timestamp,
    this.velocity = 0.0,
  });

  final double x;
  final double y;
  final double pressure;
  final int timestamp; // milliseconds since epoch
  final double velocity;
}

/// A complete ink stroke containing multiple points and rendering metadata.
class InkStroke {
  InkStroke({
    required this.points,
    required this.color,
    required this.style,
    required this.createdAt,
    this.baseWidth = 2.0,
  });

  final List<InkPoint> points;
  final Color color;
  final InkStyle style;
  final DateTime createdAt;
  final double baseWidth;

  /// Age of the stroke in seconds since creation.
  double get ageSeconds =>
      DateTime.now().difference(createdAt).inMilliseconds / 1000.0;

  /// Drying phase: 0.0 = wet, 1.0 = fully dry
  double get dryness => (ageSeconds / 8.0).clamp(0.0, 1.0);

  /// Whether the ink is still in the wet "sheen" phase (first 3 seconds).
  bool get isWet => ageSeconds < 3.0;

  /// Whether the ink is in the drying transition (3-8 seconds).
  bool get isDrying => ageSeconds >= 3.0 && ageSeconds < 8.0;
}

/// Drying animation controller that periodically triggers repaint
/// during the wet and drying phases of newly added strokes.
class InkDryingController extends ChangeNotifier {
  final List<InkStroke> _activeStrokes = [];
  bool _isRunning = false;

  void addStroke(InkStroke stroke) {
    _activeStrokes.add(stroke);
    _startDryingLoop();
  }

  void _startDryingLoop() {
    if (_isRunning) return;
    _isRunning = true;
    _tick();
  }

  void _tick() {
    // Remove fully dried strokes
    _activeStrokes.removeWhere((s) => s.dryness >= 1.0);

    if (_activeStrokes.isEmpty) {
      _isRunning = false;
      return;
    }

    // Notify listeners to trigger repaint
    notifyListeners();

    // Schedule next tick at ~30fps for drying animation
    Future.delayed(const Duration(milliseconds: 33), () {
      if (_activeStrokes.isNotEmpty) _tick();
    });
  }

  @override
  void dispose() {
    _activeStrokes.clear();
    _isRunning = false;
    super.dispose();
  }
}

/// The main ink rendering painter. Draws strokes with realistic
/// wet-to-dry transitions, pressure variation, and optional bleed.
class InkPhysicsPainter extends CustomPainter {
  const InkPhysicsPainter({
    required this.strokes,
    this.bleedIntensity = 0.0,
    this.showSheen = true,
  });

  final List<InkStroke> strokes;

  /// How much the ink bleeds on the paper surface (0.0 = none, 1.0 = max).
  /// Higher values for textured papers like Washi or Papyrus.
  final double bleedIntensity;

  /// Whether to render the wet sheen highlight on fresh ink.
  final bool showSheen;

  @override
  void paint(Canvas canvas, Size size) {
    for (final stroke in strokes) {
      if (stroke.points.length < 2) continue;
      _drawStroke(canvas, size, stroke);
    }
  }

  void _drawStroke(Canvas canvas, Size size, InkStroke stroke) {
    final dryness = stroke.dryness;
    final wetFactor = 1.0 - dryness;

    // ── Base ink paint ──
    final basePaint = Paint()
      ..color = _computeInkColor(stroke.color, dryness)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    // ── Wet phase: slight blur for ink spread ──
    if (stroke.isWet && bleedIntensity > 0) {
      basePaint.maskFilter = MaskFilter.blur(
        BlurStyle.normal,
        1.5 * wetFactor * bleedIntensity,
      );
    }

    // Build the path with pressure-sensitive width variation
    final path = Path();
    final points = stroke.points;

    for (var i = 0; i < points.length - 1; i++) {
      final p0 = points[i];
      final p1 = points[i + 1];

      // Pressure-dependent width
      final width = _computeWidth(stroke, p0.pressure, wetFactor);
      basePaint.strokeWidth = width;

      if (i == 0) {
        path.moveTo(p0.x, p0.y);
      }

      // Smooth cubic interpolation for natural curves
      if (i < points.length - 2) {
        final p2 = points[i + 2];
        final midX1 = (p0.x + p1.x) / 2;
        final midY1 = (p0.y + p1.y) / 2;
        final midX2 = (p1.x + p2.x) / 2;
        final midY2 = (p1.y + p2.y) / 2;
        path.cubicTo(midX1, midY1, p1.x, p1.y, midX2, midY2);
      } else {
        path.lineTo(p1.x, p1.y);
      }
    }

    canvas.drawPath(path, basePaint);

    // ── Wet sheen highlight ──
    if (showSheen && stroke.isWet) {
      _drawSheen(canvas, path, stroke, wetFactor);
    }

    // ── Ink bleed on textured paper ──
    if (bleedIntensity > 0 && stroke.isWet) {
      _drawBleed(canvas, path, stroke, wetFactor);
    }
  }

  /// Computes stroke width based on ink style and pressure.
  double _computeWidth(InkStroke stroke, double pressure, double wetFactor) {
    final base = stroke.baseWidth;
    final pressureScale = switch (stroke.style) {
      InkStyle.fountain => 0.5 + pressure * 1.0,
      InkStyle.ballpoint => 0.8 + pressure * 0.4,
      InkStyle.brush => 0.3 + pressure * 2.0,
      InkStyle.quill => 0.4 + pressure * 1.5,
      InkStyle.pencil => 0.6 + pressure * 0.8,
    };

    // Wet ink is slightly wider
    final wetExpansion = 1.0 + (wetFactor * 0.15);
    return base * pressureScale * wetExpansion;
  }

  /// Ink color transitions: wet = saturated, dry = slightly faded.
  Color _computeInkColor(Color base, double dryness) {
    // As ink dries, it loses a tiny bit of saturation and gains warmth
    final hsl = HSLColor.fromColor(base);
    final drySaturation = hsl.saturation * (1.0 - dryness * 0.1);
    final dryLightness = hsl.lightness + (dryness * 0.03);
    return hsl
        .withSaturation(drySaturation.clamp(0.0, 1.0))
        .withLightness(dryLightness.clamp(0.0, 1.0))
        .toColor();
  }

  /// Draws a subtle specular highlight along wet ink strokes.
  void _drawSheen(
      Canvas canvas, Path path, InkStroke stroke, double wetFactor) {
    final sheenPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.12 * wetFactor)
      ..strokeWidth = stroke.baseWidth * 0.4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.0);

    canvas.drawPath(path, sheenPaint);
  }

  /// Simulates ink bleeding into paper fibers on textured surfaces.
  void _drawBleed(
      Canvas canvas, Path path, InkStroke stroke, double wetFactor) {
    final bleedPaint = Paint()
      ..color = stroke.color.withValues(alpha: 0.06 * wetFactor * bleedIntensity)
      ..strokeWidth = stroke.baseWidth * 2.5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke
      ..maskFilter = MaskFilter.blur(
        BlurStyle.normal,
        3.0 * bleedIntensity,
      );

    canvas.drawPath(path, bleedPaint);
  }

  @override
  bool shouldRepaint(InkPhysicsPainter oldDelegate) =>
      oldDelegate.strokes != strokes ||
      oldDelegate.bleedIntensity != bleedIntensity;
}

/// A widget that hosts the ink physics rendering layer.
/// Designed to be overlaid on top of the text editor.
class InkPhysicsOverlay extends StatelessWidget {
  const InkPhysicsOverlay({
    super.key,
    required this.strokes,
    this.bleedIntensity = 0.0,
    this.showSheen = true,
    this.dryingController,
  });

  final List<InkStroke> strokes;
  final double bleedIntensity;
  final bool showSheen;
  final InkDryingController? dryingController;

  @override
  Widget build(BuildContext context) {
    final painter = InkPhysicsPainter(
      strokes: strokes,
      bleedIntensity: bleedIntensity,
      showSheen: showSheen,
    );

    if (dryingController != null) {
      return AnimatedBuilder(
        animation: dryingController!,
        builder: (context, _) => CustomPaint(
          painter: painter,
          size: Size.infinite,
        ),
      );
    }

    return CustomPaint(
      painter: painter,
      size: Size.infinite,
    );
  }
}
