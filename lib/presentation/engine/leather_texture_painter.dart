import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Cover material types for the vintage bookbinding tome.
enum CoverMaterial {
  fullGrainLeather('Full-Grain Leather', 'Rich oiled saddle leather with deep pores'),
  moroccanGoatskin('Moroccan Goatskin', 'Fine pebble grain with rich color depth'),
  linenCloth('Antiquarian Linen', 'Textured woven canvas cloth binding'),
  silkBrocade('Silk Brocade', 'Opulent damask floral weave with golden threads'),
  antiqueWood('Aged Walnut Boards', 'Solid polished timber with rustic grain');

  final String label;
  final String description;
  const CoverMaterial(this.label, this.description);
}

/// Metal hardware corner style.
enum CornerStyle {
  brass,
  silverFiligree,
  goldLeaf,
  leatherWrapped,
  none,
}

/// Spine raised band styling.
enum SpineStyle {
  raisedBands, // 5 distinct horizontal ribs
  flatSpine,
  exposedCordBinding,
}

/// Procedural Book Cover / Leather Texture Painter.
/// Renders authentic leather grain, stitching, gilded debossed tooling,
/// raised spine bands, brass corner brackets, and antique edge wear.
class LeatherTexturePainter extends CustomPainter {
  final CoverMaterial material;
  final Color baseColor;
  final CornerStyle cornerStyle;
  final SpineStyle spineStyle;
  final bool hasGilding;
  final double spineWidth; // Width reserved on the left for the spine
  final double agingWear; // 0.0 to 1.0

  const LeatherTexturePainter({
    this.material = CoverMaterial.fullGrainLeather,
    this.baseColor = const Color(0xFF3E2723), // Deep saddle brown
    this.cornerStyle = CornerStyle.brass,
    this.spineStyle = SpineStyle.raisedBands,
    this.hasGilding = true,
    this.spineWidth = 42.0,
    this.agingWear = 0.35,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(0, 0, size.width, size.height);

    // 1. Base material background and texture
    _drawBaseMaterial(canvas, rect);

    // 2. Aging wear & edge vignette
    _drawVignetteAndAging(canvas, rect);

    // 3. Spine hinge & raised bands
    if (spineWidth > 0) {
      _drawSpine(canvas, size);
    }

    // 4. Perimeter debossed tooling & gilded frame
    _drawToolingAndGilding(canvas, size);

    // 5. Metal / Leather Corners
    if (cornerStyle != CornerStyle.none) {
      _drawCorners(canvas, size);
    }
  }

  void _drawBaseMaterial(Canvas canvas, Rect rect) {
    final baseGradient = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color.lerp(baseColor, Colors.white, 0.08)!,
        baseColor,
        Color.lerp(baseColor, Colors.black, 0.25)!,
      ],
      stops: const [0.0, 0.45, 1.0],
    );

    final bgPaint = Paint()..shader = baseGradient.createShader(rect);
    canvas.drawRect(rect, bgPaint);

    // Procedural grain based on material
    final rnd = math.Random(1337);
    switch (material) {
      case CoverMaterial.fullGrainLeather:
        _drawPebbleGrain(canvas, rect, rnd, count: 1800, maxRadius: 1.4, opacity: 0.06);
        break;
      case CoverMaterial.moroccanGoatskin:
        _drawPebbleGrain(canvas, rect, rnd, count: 3200, maxRadius: 0.9, opacity: 0.08);
        break;
      case CoverMaterial.linenCloth:
        _drawLinenWeave(canvas, rect, opacity: 0.07);
        break;
      case CoverMaterial.silkBrocade:
        _drawDamaskFloralWeave(canvas, rect, rnd);
        break;
      case CoverMaterial.antiqueWood:
        _drawWoodPlanks(canvas, rect, rnd);
        break;
    }
  }

  void _drawPebbleGrain(Canvas canvas, Rect rect, math.Random rnd, {required int count, required double maxRadius, required double opacity}) {
    final lightDot = Paint()..color = Colors.white.withValues(alpha: opacity);
    final darkDot = Paint()..color = Colors.black.withValues(alpha: opacity * 1.5);

    for (int i = 0; i < count; i++) {
      final x = rnd.nextDouble() * rect.width;
      final y = rnd.nextDouble() * rect.height;
      final r = (rnd.nextDouble() * 0.7 + 0.3) * maxRadius;

      canvas.drawCircle(Offset(x, y), r, darkDot);
      canvas.drawCircle(Offset(x + 0.5, y + 0.5), r * 0.6, lightDot);
    }
  }

  void _drawLinenWeave(Canvas canvas, Rect rect, {required double opacity}) {
    final paintH = Paint()
      ..color = Colors.white.withValues(alpha: opacity)
      ..strokeWidth = 1.0;
    final paintV = Paint()
      ..color = Colors.black.withValues(alpha: opacity * 1.2)
      ..strokeWidth = 1.0;

    const step = 4.0;
    for (double y = 0; y < rect.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(rect.width, y), paintH);
    }
    for (double x = 0; x < rect.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, rect.height), paintV);
    }
  }

  void _drawDamaskFloralWeave(Canvas canvas, Rect rect, math.Random rnd) {
    final goldThread = Paint()
      ..color = const Color(0xFFD4AF37).withValues(alpha: 0.12)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;

    const tileSize = 36.0;
    for (double y = 0; y < rect.height; y += tileSize) {
      for (double x = 0; x < rect.width; x += tileSize) {
        final center = Offset(x + tileSize / 2, y + tileSize / 2);
        canvas.drawCircle(center, tileSize * 0.28, goldThread);
        canvas.drawCircle(center, tileSize * 0.42, goldThread);
      }
    }
  }

  void _drawWoodPlanks(Canvas canvas, Rect rect, math.Random rnd) {
    final darkGrain = Paint()
      ..color = Colors.black.withValues(alpha: 0.14)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;

    for (int i = 0; i < 28; i++) {
      final yStart = rnd.nextDouble() * rect.height;
      final path = Path()..moveTo(0, yStart);
      for (double x = 0; x < rect.width; x += 40) {
        path.quadraticBezierTo(
          x + 20,
          yStart + (rnd.nextDouble() - 0.5) * 16,
          x + 40,
          yStart + (rnd.nextDouble() - 0.5) * 8,
        );
      }
      canvas.drawPath(path, darkGrain);
    }
  }

  void _drawVignetteAndAging(Canvas canvas, Rect rect) {
    // Outer edge darkening (antique patina)
    final vignette = RadialGradient(
      center: Alignment.center,
      radius: 0.85,
      colors: [
        Colors.transparent,
        Colors.black.withValues(alpha: (0.35 + agingWear * 0.35).clamp(0.0, 0.8)),
      ],
      stops: const [0.55, 1.0],
    );

    final vPaint = Paint()..shader = vignette.createShader(rect);
    canvas.drawRect(rect, vPaint);
  }

  void _drawSpine(Canvas canvas, Size size) {
    final spineRect = Rect.fromLTWH(0, 0, spineWidth, size.height);

    // Spine 3D curved shadow
    final spineGrad = LinearGradient(
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
      colors: [
        Colors.black.withValues(alpha: 0.5),
        Colors.transparent,
        Colors.white.withValues(alpha: 0.1),
        Colors.black.withValues(alpha: 0.65),
      ],
      stops: const [0.0, 0.45, 0.8, 1.0],
    );
    canvas.drawRect(spineRect, Paint()..shader = spineGrad.createShader(spineRect));

    // Spine Hinge Groove (Indent where book opens)
    final hingePaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.7)
      ..strokeWidth = 3.0;
    canvas.drawLine(Offset(spineWidth, 0), Offset(spineWidth, size.height), hingePaint);

    final highlightPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.2)
      ..strokeWidth = 1.0;
    canvas.drawLine(Offset(spineWidth + 2, 0), Offset(spineWidth + 2, size.height), highlightPaint);

    if (spineStyle == SpineStyle.raisedBands) {
      _drawRaisedBands(canvas, size);
    }
  }

  void _drawRaisedBands(Canvas canvas, Size size) {
    // 5 Raised horizontal ribs across spine
    final bandPositions = [0.15, 0.32, 0.50, 0.68, 0.85];
    final bandHeight = 10.0;

    for (final pos in bandPositions) {
      final y = size.height * pos;
      final ribRect = Rect.fromLTWH(0, y - bandHeight / 2, spineWidth, bandHeight);

      // Rib highlight on top, shadow on bottom
      final ribGrad = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.white.withValues(alpha: 0.25),
          Colors.transparent,
          Colors.black.withValues(alpha: 0.55),
        ],
      );
      canvas.drawRect(ribRect, Paint()..shader = ribGrad.createShader(ribRect));

      // Gold filament line across each rib if gilded
      if (hasGilding) {
        final goldLine = Paint()
          ..color = const Color(0xFFD4AF37).withValues(alpha: 0.7)
          ..strokeWidth = 1.0;
        canvas.drawLine(Offset(2, y), Offset(spineWidth - 2, y), goldLine);
      }
    }
  }

  void _drawToolingAndGilding(Canvas canvas, Size size) {
    final leftMargin = spineWidth > 0 ? spineWidth + 14.0 : 16.0;
    final frameRect = Rect.fromLTRB(leftMargin, 16.0, size.width - 16.0, size.height - 16.0);
    if (frameRect.width <= 0 || frameRect.height <= 0) return;

    // Debossed blind tooling (inner groove)
    final debossDark = Paint()
      ..color = Colors.black.withValues(alpha: 0.45)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    final debossLight = Paint()
      ..color = Colors.white.withValues(alpha: 0.12)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    canvas.drawRect(frameRect, debossDark);
    canvas.drawRect(frameRect.deflate(1.0), debossLight);

    if (hasGilding) {
      final goldPaint = Paint()
        ..color = const Color(0xFFD4AF37).withValues(alpha: 0.8)
        ..strokeWidth = 1.2
        ..style = PaintingStyle.stroke;

      final innerGoldRect = frameRect.deflate(6.0);
      canvas.drawRect(innerGoldRect, goldPaint);

      // Ornate corner florets on the gilded inner frame
      _drawFloretCorner(canvas, innerGoldRect.topLeft, 0, goldPaint);
      _drawFloretCorner(canvas, innerGoldRect.topRight, math.pi / 2, goldPaint);
      _drawFloretCorner(canvas, innerGoldRect.bottomRight, math.pi, goldPaint);
      _drawFloretCorner(canvas, innerGoldRect.bottomLeft, -math.pi / 2, goldPaint);
    }
  }

  void _drawFloretCorner(Canvas canvas, Offset corner, double angle, Paint paint) {
    canvas.save();
    canvas.translate(corner.dx, corner.dy);
    canvas.rotate(angle);

    final path = Path()
      ..moveTo(0, 8)
      ..quadraticBezierTo(4, 4, 8, 0)
      ..moveTo(0, 12)
      ..quadraticBezierTo(6, 6, 12, 0);
    canvas.drawPath(path, paint);

    canvas.restore();
  }

  void _drawCorners(Canvas canvas, Size size) {
    final corners = [
      Offset(spineWidth > 0 ? spineWidth : 0, 0),
      Offset(size.width, 0),
      Offset(size.width, size.height),
      Offset(spineWidth > 0 ? spineWidth : 0, size.height),
    ];
    final rotations = [0.0, math.pi / 2, math.pi, -math.pi / 2];

    for (int i = 0; i < 4; i++) {
      canvas.save();
      canvas.translate(corners[i].dx, corners[i].dy);
      canvas.rotate(rotations[i]);

      switch (cornerStyle) {
        case CornerStyle.brass:
          _drawMetalCorner(canvas, const Color(0xFFC5A059), const Color(0xFF7A5813));
          break;
        case CornerStyle.silverFiligree:
          _drawMetalCorner(canvas, const Color(0xFFD1D5DB), const Color(0xFF4B5563));
          break;
        case CornerStyle.goldLeaf:
          _drawMetalCorner(canvas, const Color(0xFFFFDF73), const Color(0xFFB4831B));
          break;
        case CornerStyle.leatherWrapped:
          _drawLeatherCorner(canvas);
          break;
        case CornerStyle.none:
          break;
      }

      canvas.restore();
    }
  }

  void _drawMetalCorner(Canvas canvas, Color metalLight, Color metalDark) {
    const cSize = 36.0;
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(cSize, 0)
      ..lineTo(cSize * 0.7, cSize * 0.3)
      ..lineTo(cSize * 0.3, cSize * 0.7)
      ..lineTo(0, cSize)
      ..close();

    final grad = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [metalLight, metalDark],
    );
    canvas.drawPath(path, Paint()..shader = grad.createShader(Rect.fromLTWH(0, 0, cSize, cSize)));

    // Outline & rivet
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.4)
        ..strokeWidth = 1.0
        ..style = PaintingStyle.stroke,
    );

    // Brass screw/rivet
    final rivetCenter = const Offset(cSize * 0.35, cSize * 0.35);
    canvas.drawCircle(rivetCenter, 2.5, Paint()..color = metalDark);
    canvas.drawCircle(rivetCenter, 1.8, Paint()..color = metalLight);
  }

  void _drawLeatherCorner(Canvas canvas) {
    const cSize = 32.0;
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(cSize, 0)
      ..lineTo(0, cSize)
      ..close();

    // Darker reinforcing leather patch
    canvas.drawPath(path, Paint()..color = Colors.black.withValues(alpha: 0.35));

    // Stitched edge
    final stitchPaint = Paint()
      ..color = const Color(0xFFD4AF37).withValues(alpha: 0.7)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;

    final stitchPath = Path()
      ..moveTo(cSize * 0.85, 4)
      ..lineTo(4, cSize * 0.85);
    canvas.drawPath(stitchPath, stitchPaint);
  }

  @override
  bool shouldRepaint(covariant LeatherTexturePainter oldDelegate) {
    return oldDelegate.material != material ||
        oldDelegate.baseColor != baseColor ||
        oldDelegate.cornerStyle != cornerStyle ||
        oldDelegate.spineStyle != spineStyle ||
        oldDelegate.hasGilding != hasGilding ||
        oldDelegate.agingWear != agingWear ||
        oldDelegate.spineWidth != spineWidth;
  }
}
