import 'dart:math' as math;
import 'package:flutter/material.dart';

// ──────────────────────────────────────────────────────────────────────────────
//  PAPER TEXTURE PAINTER — Authentic Tactile Paper Backgrounds
//
//  Renders procedural paper textures with per-pixel grain, aging effects,
//  and fiber/weave patterns for museum-grade realism.
// ──────────────────────────────────────────────────────────────────────────────

/// Premium paper texture types beyond the basic paper colors.
enum PaperTexture {
  none('None', 'Standard flat paper'),
  japaneseMulberryWashi('Japanese Mulberry Washi', 'Warm cream with visible fiber strands'),
  egyptianPapyrus('Egyptian Papyrus', 'Sandy gold with woven reed texture'),
  blackObsidianVelvet('Black Obsidian Velvet', 'Deep matte black with micro-shimmer'),
  pressedRosePetal('Pressed Rose Petal', 'Blush pink with botanical vein overlay'),
  agedVellum('Aged Vellum', 'Weathered ivory with foxing spots');

  const PaperTexture(this.label, this.description);
  final String label;
  final String description;

  /// The base color for this texture.
  Color get baseColor => switch (this) {
        PaperTexture.none => const Color(0xFFF7F1E5),
        PaperTexture.japaneseMulberryWashi => const Color(0xFFF5ECD7),
        PaperTexture.egyptianPapyrus => const Color(0xFFE8D5A3),
        PaperTexture.blackObsidianVelvet => const Color(0xFF0A0A0A),
        PaperTexture.pressedRosePetal => const Color(0xFFF4E1E1),
        PaperTexture.agedVellum => const Color(0xFFF0E6D0),
      };

  /// Whether this texture uses light-colored ink (for dark paper backgrounds).
  bool get usesLightInk => this == PaperTexture.blackObsidianVelvet;

  /// The default ink color for this texture.
  Color get defaultInkColor => switch (this) {
        PaperTexture.blackObsidianVelvet => const Color(0xFFE8E0D0), // Silver
        _ => const Color(0xFF3A2E2A), // Dark brown
      };

  /// Ink bleed intensity — how much ink spreads on this surface.
  double get bleedIntensity => switch (this) {
        PaperTexture.none => 0.0,
        PaperTexture.japaneseMulberryWashi => 0.7,
        PaperTexture.egyptianPapyrus => 0.5,
        PaperTexture.blackObsidianVelvet => 0.1,
        PaperTexture.pressedRosePetal => 0.3,
        PaperTexture.agedVellum => 0.4,
      };
}

/// Paints the procedural paper texture behind the editor content.
/// Uses seeded pseudo-random noise for deterministic rendering
/// (same seed → same texture) to prevent flicker on rebuild.
class PaperTexturePainter extends CustomPainter {
  const PaperTexturePainter({
    required this.texture,
    this.seed = 42,
    this.grainOpacity = 0.08,
    this.agingIntensity = 0.3,
  });

  final PaperTexture texture;
  final int seed;

  /// Opacity of the grain noise overlay (0.0 = none, 0.2 = heavy).
  final double grainOpacity;

  /// How aged/worn the paper appears (0.0 = new, 1.0 = ancient).
  final double agingIntensity;

  @override
  void paint(Canvas canvas, Size size) {
    if (texture == PaperTexture.none) return;

    // 1. Base color fill
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = texture.baseColor,
    );

    // 2. Texture-specific overlays
    switch (texture) {
      case PaperTexture.japaneseMulberryWashi:
        _paintWashiFibers(canvas, size);
      case PaperTexture.egyptianPapyrus:
        _paintPapyrusWeave(canvas, size);
      case PaperTexture.blackObsidianVelvet:
        _paintObsidianShimmer(canvas, size);
      case PaperTexture.pressedRosePetal:
        _paintRoseVeins(canvas, size);
      case PaperTexture.agedVellum:
        _paintVellumAging(canvas, size);
      case PaperTexture.none:
        break;
    }

    // 3. Edge darkening (vignette) for aging effect
    if (agingIntensity > 0) {
      _paintEdgeAging(canvas, size);
    }
  }

  /// Japanese Washi: visible mulberry fiber strands scattered across the surface.
  void _paintWashiFibers(Canvas canvas, Size size) {
    final rng = math.Random(seed);
    final fiberPaint = Paint()
      ..color = const Color(0xFFD4C9A8).withValues(alpha: 0.15)
      ..strokeWidth = 0.6
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    // Draw ~80 random fiber strands
    final fiberCount = (size.width * size.height / 3000).round().clamp(40, 120);
    for (var i = 0; i < fiberCount; i++) {
      final startX = rng.nextDouble() * size.width;
      final startY = rng.nextDouble() * size.height;
      final length = 15 + rng.nextDouble() * 40;
      final angle = rng.nextDouble() * math.pi;

      final endX = startX + math.cos(angle) * length;
      final endY = startY + math.sin(angle) * length;

      // Vary opacity per fiber
      fiberPaint.color = Color(0xFFD4C9A8).withValues(
        alpha: 0.08 + rng.nextDouble() * 0.12,
      );
      fiberPaint.strokeWidth = 0.3 + rng.nextDouble() * 0.8;

      canvas.drawLine(Offset(startX, startY), Offset(endX, endY), fiberPaint);
    }

    // Subtle translucency patches
    final patchPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.04);
    for (var i = 0; i < 8; i++) {
      final cx = rng.nextDouble() * size.width;
      final cy = rng.nextDouble() * size.height;
      final r = 20 + rng.nextDouble() * 60;
      canvas.drawCircle(Offset(cx, cy), r, patchPaint);
    }
  }

  /// Egyptian Papyrus: horizontal and vertical reed weave pattern.
  void _paintPapyrusWeave(Canvas canvas, Size size) {
    final rng = math.Random(seed);
    final reedPaint = Paint()
      ..color = const Color(0xFFCDB88A).withValues(alpha: 0.12)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;

    // Horizontal reed strips
    const stripGap = 6.0;
    for (var y = 0.0; y < size.height; y += stripGap) {
      final wobble = rng.nextDouble() * 1.5 - 0.75;
      reedPaint.color = Color(0xFFCDB88A).withValues(
        alpha: 0.06 + rng.nextDouble() * 0.10,
      );
      canvas.drawLine(
        Offset(0, y + wobble),
        Offset(size.width, y + wobble + rng.nextDouble() * 0.8),
        reedPaint,
      );
    }

    // Vertical reed strips (less prominent — papyrus is mostly horizontal)
    final vertPaint = Paint()
      ..color = const Color(0xFFC4A870).withValues(alpha: 0.06)
      ..strokeWidth = 0.8
      ..style = PaintingStyle.stroke;

    for (var x = 0.0; x < size.width; x += stripGap * 2) {
      final wobble = rng.nextDouble() * 2 - 1;
      canvas.drawLine(
        Offset(x + wobble, 0),
        Offset(x + wobble + rng.nextDouble(), size.height),
        vertPaint,
      );
    }
  }

  /// Black Obsidian Velvet: deep black with micro-shimmer noise particles.
  void _paintObsidianShimmer(Canvas canvas, Size size) {
    final rng = math.Random(seed);
    final shimmerPaint = Paint()..style = PaintingStyle.fill;

    // Sparse shimmer particles
    final particleCount =
        (size.width * size.height / 800).round().clamp(100, 600);
    for (var i = 0; i < particleCount; i++) {
      final x = rng.nextDouble() * size.width;
      final y = rng.nextDouble() * size.height;
      final brightness = rng.nextDouble();

      // Most particles are barely visible, a few are brighter
      final alpha = brightness > 0.95
          ? 0.25 + rng.nextDouble() * 0.15
          : 0.02 + rng.nextDouble() * 0.06;

      shimmerPaint.color = Colors.white.withValues(alpha: alpha);
      canvas.drawCircle(
        Offset(x, y),
        0.3 + rng.nextDouble() * 0.5,
        shimmerPaint,
      );
    }
  }

  /// Pressed Rose Petal: faint botanical vein network.
  void _paintRoseVeins(Canvas canvas, Size size) {
    final rng = math.Random(seed);
    final veinPaint = Paint()
      ..color = const Color(0xFFD4A0A0).withValues(alpha: 0.10)
      ..strokeWidth = 0.5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    // Draw branching vein structures
    final veinCount = (size.width * size.height / 8000).round().clamp(5, 20);
    for (var v = 0; v < veinCount; v++) {
      _drawBranchingVein(
        canvas,
        size,
        rng,
        veinPaint,
        startX: rng.nextDouble() * size.width,
        startY: rng.nextDouble() * size.height,
        angle: rng.nextDouble() * math.pi * 2,
        length: 40 + rng.nextDouble() * 80,
        depth: 3,
      );
    }

    // Subtle petal color variation patches
    final patchPaint = Paint()
      ..color = const Color(0xFFEBC8C8).withValues(alpha: 0.08);
    for (var i = 0; i < 6; i++) {
      final cx = rng.nextDouble() * size.width;
      final cy = rng.nextDouble() * size.height;
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(cx, cy),
          width: 40 + rng.nextDouble() * 80,
          height: 30 + rng.nextDouble() * 50,
        ),
        patchPaint,
      );
    }
  }

  void _drawBranchingVein(
    Canvas canvas,
    Size size,
    math.Random rng,
    Paint paint, {
    required double startX,
    required double startY,
    required double angle,
    required double length,
    required int depth,
  }) {
    if (depth <= 0 || length < 5) return;

    final endX = startX + math.cos(angle) * length;
    final endY = startY + math.sin(angle) * length;

    paint.strokeWidth = 0.3 + depth * 0.2;
    canvas.drawLine(Offset(startX, startY), Offset(endX, endY), paint);

    // Branch off
    if (depth > 1) {
      final branchAngle1 = angle + 0.3 + rng.nextDouble() * 0.4;
      final branchAngle2 = angle - 0.3 - rng.nextDouble() * 0.4;
      _drawBranchingVein(canvas, size, rng, paint,
          startX: endX,
          startY: endY,
          angle: branchAngle1,
          length: length * 0.6,
          depth: depth - 1);
      if (rng.nextBool()) {
        _drawBranchingVein(canvas, size, rng, paint,
            startX: endX,
            startY: endY,
            angle: branchAngle2,
            length: length * 0.5,
            depth: depth - 1);
      }
    }
  }

  /// Aged Vellum: foxing spots, edge darkening, age discoloration.
  void _paintVellumAging(Canvas canvas, Size size) {
    final rng = math.Random(seed);

    // Foxing spots (brown dots from age/mold)
    final spotPaint = Paint()..style = PaintingStyle.fill;
    final spotCount =
        (agingIntensity * 30).round().clamp(5, 40);
    for (var i = 0; i < spotCount; i++) {
      final x = rng.nextDouble() * size.width;
      final y = rng.nextDouble() * size.height;
      final r = 1.0 + rng.nextDouble() * 4.0;
      spotPaint.color = Color(0xFF8B7355).withValues(
        alpha: 0.05 + rng.nextDouble() * 0.08 * agingIntensity,
      );
      canvas.drawCircle(Offset(x, y), r, spotPaint);
    }

    // Age discoloration patches (darker warm patches)
    final agePaint = Paint()
      ..color = const Color(0xFFD4B896).withValues(alpha: 0.06 * agingIntensity);
    for (var i = 0; i < 5; i++) {
      final cx = rng.nextDouble() * size.width;
      final cy = rng.nextDouble() * size.height;
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(cx, cy),
          width: 60 + rng.nextDouble() * 120,
          height: 40 + rng.nextDouble() * 80,
        ),
        agePaint,
      );
    }
  }

  /// Darkens the edges and corners of the paper for an aged appearance.
  void _paintEdgeAging(Canvas canvas, Size size) {
    final edgePaint = Paint()
      ..shader = RadialGradient(
        center: Alignment.center,
        radius: 0.85,
        colors: [
          Colors.transparent,
          Colors.black.withValues(alpha: 0.04 * agingIntensity),
          Colors.black.withValues(alpha: 0.10 * agingIntensity),
        ],
        stops: const [0.5, 0.8, 1.0],
      ).createShader(Offset.zero & size);

    canvas.drawRect(Offset.zero & size, edgePaint);
  }

  @override
  bool shouldRepaint(PaperTexturePainter oldDelegate) =>
      oldDelegate.texture != texture ||
      oldDelegate.seed != seed ||
      oldDelegate.grainOpacity != grainOpacity ||
      oldDelegate.agingIntensity != agingIntensity;
}

/// A widget that renders the paper texture behind editor content.
class PaperTextureBackground extends StatelessWidget {
  const PaperTextureBackground({
    super.key,
    required this.texture,
    this.seed = 42,
    this.agingIntensity = 0.3,
    required this.child,
  });

  final PaperTexture texture;
  final int seed;
  final double agingIntensity;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (texture == PaperTexture.none) return child;

    return Stack(
      children: [
        Positioned.fill(
          child: CustomPaint(
            painter: PaperTexturePainter(
              texture: texture,
              seed: seed,
              agingIntensity: agingIntensity,
            ),
          ),
        ),
        child,
      ],
    );
  }
}
