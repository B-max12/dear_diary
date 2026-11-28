import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Style variants for Tazhib (illumination) and antique border ornamentation.
enum TazhibStyle {
  islamicGeometric,
  persianFloral,
  ottomanTulip,
  mughalJali,
  celticBorder,
}

/// Procedural Tazhib (Islamic illumination & historical gilding) Border Painter.
/// Renders intricate borders, corner medallions, arabesque vines, and geometric
/// gold/lapis motifs with zero bitmap dependencies.
class TazhibBorderPainter extends CustomPainter {
  final TazhibStyle style;
  final Color primaryGold;
  final Color lapisBlue;
  final Color rubyRed;
  final double borderWidth;
  final double cornerSize;
  final double shimmerPhase; // 0.0 to 1.0 for gold leaf shimmer

  const TazhibBorderPainter({
    this.style = TazhibStyle.islamicGeometric,
    this.primaryGold = const Color(0xFFD4AF37),
    this.lapisBlue = const Color(0xFF1E3A8A),
    this.rubyRed = const Color(0xFF881337),
    this.borderWidth = 14.0,
    this.cornerSize = 44.0,
    this.shimmerPhase = 0.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= borderWidth * 2 || size.height <= borderWidth * 2) return;

    final outerRect = Rect.fromLTWH(0, 0, size.width, size.height);
    final innerRect = Rect.fromLTWH(
      borderWidth,
      borderWidth,
      size.width - borderWidth * 2,
      size.height - borderWidth * 2,
    );

    // Compute animated shimmer color for gold highlights
    final shimmerOpacity = (math.sin(shimmerPhase * 2 * math.pi) * 0.25 + 0.75).clamp(0.0, 1.0);
    final activeGold = Color.lerp(primaryGold, const Color(0xFFFFF2A3), shimmerOpacity * 0.4)!;

    _drawOuterRules(canvas, outerRect, innerRect, activeGold);
    _drawCornerMedallions(canvas, size, activeGold);

    switch (style) {
      case TazhibStyle.islamicGeometric:
        _drawGeometricBorder(canvas, size, innerRect, activeGold);
        break;
      case TazhibStyle.persianFloral:
        _drawPersianArabesque(canvas, size, innerRect, activeGold);
        break;
      case TazhibStyle.ottomanTulip:
        _drawOttomanTulips(canvas, size, innerRect, activeGold);
        break;
      case TazhibStyle.mughalJali:
        _drawMughalJali(canvas, size, innerRect, activeGold);
        break;
      case TazhibStyle.celticBorder:
        _drawCelticKnotBorder(canvas, size, innerRect, activeGold);
        break;
    }
  }

  void _drawOuterRules(Canvas canvas, Rect outer, Rect inner, Color gold) {
    final goldLinePaint = Paint()
      ..color = gold
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;

    final lapisBandPaint = Paint()
      ..color = lapisBlue.withValues(alpha: 0.12)
      ..style = PaintingStyle.fill;

    // Fill margin band
    final borderPath = Path()
      ..addRect(outer)
      ..addRect(inner)
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(borderPath, lapisBandPaint);

    // Outer & inner gold guide rules
    canvas.drawRect(outer.deflate(2.0), goldLinePaint);
    canvas.drawRect(inner.inflate(1.0), goldLinePaint);
  }

  void _drawCornerMedallions(Canvas canvas, Size size, Color gold) {
    final corners = [
      const Offset(0, 0),
      Offset(size.width, 0),
      Offset(0, size.height),
      Offset(size.width, size.height),
    ];

    final angles = [0.0, math.pi / 2, -math.pi / 2, math.pi];

    for (int i = 0; i < 4; i++) {
      canvas.save();
      canvas.translate(corners[i].dx, corners[i].dy);
      canvas.rotate(angles[i]);

      _drawSingleCornerMedallion(canvas, gold);
      canvas.restore();
    }
  }

  void _drawSingleCornerMedallion(Canvas canvas, Color gold) {
    final c = cornerSize;
    final goldPaint = Paint()
      ..color = gold
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke;

    final lapisFill = Paint()
      ..color = lapisBlue.withValues(alpha: 0.85)
      ..style = PaintingStyle.fill;

    final rubyDot = Paint()
      ..color = rubyRed
      ..style = PaintingStyle.fill;

    // Corner quarter-cartouche
    final cartouchePath = Path()
      ..moveTo(0, 0)
      ..lineTo(c, 0)
      ..cubicTo(c * 0.75, c * 0.25, c * 0.25, c * 0.75, 0, c)
      ..close();

    canvas.drawPath(cartouchePath, lapisFill);
    canvas.drawPath(cartouchePath, goldPaint);

    // Inner ray / teardrop medallion
    final teardropPath = Path()
      ..moveTo(c * 0.35, c * 0.35)
      ..quadraticBezierTo(c * 0.15, c * 0.5, 0, c * 0.6)
      ..lineTo(0, 0)
      ..lineTo(c * 0.6, 0)
      ..quadraticBezierTo(c * 0.5, c * 0.15, c * 0.35, c * 0.35);

    canvas.drawPath(
      teardropPath,
      Paint()
        ..color = gold.withValues(alpha: 0.4)
        ..style = PaintingStyle.fill,
    );

    // Jewel accent at tip
    canvas.drawCircle(Offset(c * 0.45, c * 0.45), 2.5, rubyDot);
    canvas.drawCircle(Offset(c * 0.45, c * 0.45), 2.5, goldPaint);
  }

  void _drawGeometricBorder(Canvas canvas, Size size, Rect inner, Color gold) {
    final paint = Paint()
      ..color = gold.withValues(alpha: 0.75)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    final step = 16.0;
    final w = size.width;
    final h = size.height;
    final m = borderWidth / 2;

    // Top & bottom repeating 8-point stars / interlocking diamonds
    for (double x = cornerSize; x <= w - cornerSize - step; x += step) {
      _drawSmall8Star(canvas, Offset(x + step / 2, m), 4.0, paint);
      _drawSmall8Star(canvas, Offset(x + step / 2, h - m), 4.0, paint);
    }

    // Left & right repeating stars
    for (double y = cornerSize; y <= h - cornerSize - step; y += step) {
      _drawSmall8Star(canvas, Offset(m, y + step / 2), 4.0, paint);
      _drawSmall8Star(canvas, Offset(w - m, y + step / 2), 4.0, paint);
    }
  }

  void _drawSmall8Star(Canvas canvas, Offset center, double radius, Paint paint) {
    final rect1 = Rect.fromCenter(center: center, width: radius * 2, height: radius * 2);
    canvas.drawRect(rect1, paint);

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(math.pi / 4);
    canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: radius * 2, height: radius * 2), paint);
    canvas.restore();
  }

  void _drawPersianArabesque(Canvas canvas, Size size, Rect inner, Color gold) {
    final vinePaint = Paint()
      ..color = gold
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;

    final leafFill = Paint()
      ..color = lapisBlue.withValues(alpha: 0.7)
      ..style = PaintingStyle.fill;

    final step = 28.0;
    final m = borderWidth / 2;

    // Top & bottom sine wave vines with leaves
    for (double x = cornerSize; x < size.width - cornerSize - step; x += step) {
      final pathTop = Path()
        ..moveTo(x, m)
        ..quadraticBezierTo(x + step * 0.25, m - 4, x + step * 0.5, m)
        ..quadraticBezierTo(x + step * 0.75, m + 4, x + step, m);
      canvas.drawPath(pathTop, vinePaint);

      // Palmette / leaf
      canvas.drawCircle(Offset(x + step * 0.25, m - 3), 1.8, leafFill);
      canvas.drawCircle(Offset(x + step * 0.75, m + 3), 1.8, leafFill);

      final pathBottom = Path()
        ..moveTo(x, size.height - m)
        ..quadraticBezierTo(x + step * 0.25, size.height - m - 4, x + step * 0.5, size.height - m)
        ..quadraticBezierTo(x + step * 0.75, size.height - m + 4, x + step, size.height - m);
      canvas.drawPath(pathBottom, vinePaint);
    }
  }

  void _drawOttomanTulips(Canvas canvas, Size size, Rect inner, Color gold) {
    final tulipPaint = Paint()
      ..color = rubyRed.withValues(alpha: 0.85)
      ..style = PaintingStyle.fill;
    final goldOutline = Paint()
      ..color = gold
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    final step = 24.0;
    final m = borderWidth / 2;

    for (double x = cornerSize; x <= size.width - cornerSize - step; x += step) {
      _drawSingleTulip(canvas, Offset(x + step / 2, m), 0, tulipPaint, goldOutline);
      _drawSingleTulip(canvas, Offset(x + step / 2, size.height - m), math.pi, tulipPaint, goldOutline);
    }
  }

  void _drawSingleTulip(Canvas canvas, Offset center, double rotation, Paint fill, Paint outline) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(rotation);

    final path = Path()
      ..moveTo(0, 4)
      ..cubicTo(-4, 0, -5, -4, -3, -6)
      ..cubicTo(-1, -4, 0, -2, 0, 0)
      ..cubicTo(0, -2, 1, -4, 3, -6)
      ..cubicTo(5, -4, 4, 0, 0, 4)
      ..close();

    canvas.drawPath(path, fill);
    canvas.drawPath(path, outline);
    canvas.restore();
  }

  void _drawMughalJali(Canvas canvas, Size size, Rect inner, Color gold) {
    final jaliPaint = Paint()
      ..color = gold.withValues(alpha: 0.5)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    final step = 12.0;
    final m = borderWidth / 2;

    // Diagonal lattice bands
    for (double x = cornerSize; x <= size.width - cornerSize; x += step) {
      canvas.drawLine(Offset(x - 4, m - 4), Offset(x + 4, m + 4), jaliPaint);
      canvas.drawLine(Offset(x + 4, m - 4), Offset(x - 4, m + 4), jaliPaint);

      final by = size.height - m;
      canvas.drawLine(Offset(x - 4, by - 4), Offset(x + 4, by + 4), jaliPaint);
      canvas.drawLine(Offset(x + 4, by - 4), Offset(x - 4, by + 4), jaliPaint);
    }
  }

  void _drawCelticKnotBorder(Canvas canvas, Size size, Rect inner, Color gold) {
    final paint = Paint()
      ..color = gold.withValues(alpha: 0.8)
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke;

    final step = 20.0;
    final m = borderWidth / 2;

    for (double x = cornerSize; x <= size.width - cornerSize - step; x += step) {
      final p1 = Path()
        ..moveTo(x, m - 3)
        ..lineTo(x + step / 2, m + 3)
        ..lineTo(x + step, m - 3);
      final p2 = Path()
        ..moveTo(x, m + 3)
        ..lineTo(x + step / 2, m - 3)
        ..lineTo(x + step, m + 3);

      canvas.drawPath(p1, paint);
      canvas.drawPath(p2, paint);
    }
  }

  @override
  bool shouldRepaint(covariant TazhibBorderPainter oldDelegate) {
    return oldDelegate.style != style ||
        oldDelegate.primaryGold != primaryGold ||
        oldDelegate.shimmerPhase != shimmerPhase ||
        oldDelegate.borderWidth != borderWidth;
  }
}
