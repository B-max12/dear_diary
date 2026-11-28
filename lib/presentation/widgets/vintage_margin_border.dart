import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../domain/entities/notebook_settings.dart';

/// Container that renders the antique margin frame behind content and
/// strictly clips & insets the child inside safe boundaries so text, photos,
/// and media never overflow the margins.
class VintageMarginContainer extends StatelessWidget {
  const VintageMarginContainer({
    super.key,
    required this.style,
    required this.child,
    required this.isDark,
    this.frameColor,
  });

  final VintageMarginStyle style;
  final Widget child;
  final bool isDark;
  final Color? frameColor;

  @override
  Widget build(BuildContext context) {
    if (style == VintageMarginStyle.none) {
      return child;
    }

    final color = frameColor ??
        (isDark
            ? const Color(0xFFEEEEEE).withValues(alpha: 0.85)
            : const Color(0xFF0A0A0A));

    return CustomPaint(
      painter: _VintageMarginPainter(
        style: style,
        color: color,
        isDark: isDark,
      ),
      child: Padding(
        padding: style.insets,
        child: ClipRect(
          clipBehavior: Clip.hardEdge,
          child: child,
        ),
      ),
    );
  }
}

class _VintageMarginPainter extends CustomPainter {
  const _VintageMarginPainter({
    required this.style,
    required this.color,
    required this.isDark,
  });

  final VintageMarginStyle style;
  final Color color;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final strokePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final finePaint = Paint()
      ..color = color.withValues(alpha: color.a * 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;

    switch (style) {
      case VintageMarginStyle.none:
        break;

      case VintageMarginStyle.parchmentScroll:
        _drawParchmentScroll(canvas, size, strokePaint, finePaint);
        break;

      case VintageMarginStyle.victorianFiligree:
        _drawVictorianFiligree(canvas, size, strokePaint, finePaint);
        break;

      case VintageMarginStyle.doubleInset:
        _drawDoubleInset(canvas, size, strokePaint, finePaint);
        break;

      case VintageMarginStyle.royalFlourish:
        _drawRoyalFlourish(canvas, size, strokePaint, finePaint);
        break;

      case VintageMarginStyle.botanicalVine:
        _drawBotanicalVine(canvas, size, strokePaint, finePaint);
        break;
    }
  }

  void _drawParchmentScroll(Canvas canvas, Size size, Paint paint, Paint fine) {
    const pad = 8.0;
    final w = size.width;
    final h = size.height;

    // Outer side borders
    canvas.drawLine(const Offset(pad, 28), Offset(pad, h - 28), paint);
    canvas.drawLine(Offset(w - pad, 28), Offset(w - pad, h - 28), paint);

    // Top scroll rolled ribbon banner
    final topBanner = Path()
      ..moveTo(pad, 28)
      ..cubicTo(pad + 20, 10, w * 0.3, 16, w * 0.5, 12)
      ..cubicTo(w * 0.7, 8, w - pad - 20, 14, w - pad, 28)
      ..cubicTo(w - pad - 15, 20, w * 0.7, 18, w * 0.5, 18)
      ..cubicTo(w * 0.3, 18, pad + 15, 22, pad, 28);
    canvas.drawPath(topBanner, paint);

    // Top scroll curls (flourish ears)
    _drawScrollCurl(canvas, pad + 4, 16, 8, paint);
    _drawScrollCurl(canvas, w - pad - 4, 16, -8, paint);

    // Bottom scroll rolled ribbon banner
    final botBanner = Path()
      ..moveTo(pad, h - 28)
      ..cubicTo(pad + 20, h - 10, w * 0.3, h - 16, w * 0.5, h - 12)
      ..cubicTo(w * 0.7, h - 8, w - pad - 20, h - 14, w - pad, h - 28)
      ..cubicTo(w - pad - 15, h - 20, w * 0.7, h - 18, w * 0.5, h - 18)
      ..cubicTo(w * 0.3, h - 18, pad + 15, h - 22, pad, h - 28);
    canvas.drawPath(botBanner, paint);

    // Bottom scroll curls
    _drawScrollCurl(canvas, pad + 6, h - 16, 8, paint);
    _drawScrollCurl(canvas, w - pad - 6, h - 16, -8, paint);
  }

  void _drawScrollCurl(Canvas canvas, double x, double y, double r, Paint paint) {
    final curl = Path()
      ..moveTo(x, y)
      ..cubicTo(x + r, y - 4, x + r * 1.5, y + 6, x + r * 0.8, y + 8)
      ..cubicTo(x + r * 0.2, y + 8, x, y + 4, x + r * 0.4, y + 2);
    canvas.drawPath(curl, paint);
  }

  void _drawVictorianFiligree(Canvas canvas, Size size, Paint paint, Paint fine) {
    const pad = 8.0;
    const cornerSize = 26.0;
    final w = size.width;
    final h = size.height;

    // Outer single hairline
    final rect = Rect.fromLTRB(pad, pad, w - pad, h - pad);
    canvas.drawRect(rect, fine);

    // Inset line with gap at corners
    final inset = Rect.fromLTRB(pad + 4, pad + 4, w - pad - 4, h - pad - 4);
    canvas.drawRect(inset, fine);

    // 4 Baroque Filigree Corner Flourishes
    _drawFiligreeCorner(canvas, pad + 2, pad + 2, cornerSize, 0, paint);
    _drawFiligreeCorner(canvas, w - pad - 2, pad + 2, cornerSize, math.pi / 2, paint);
    _drawFiligreeCorner(canvas, w - pad - 2, h - pad - 2, cornerSize, math.pi, paint);
    _drawFiligreeCorner(canvas, pad + 2, h - pad - 2, cornerSize, -math.pi / 2, paint);
  }

  void _drawFiligreeCorner(Canvas canvas, double cx, double cy, double s, double angle, Paint paint) {
    canvas.save();
    canvas.translate(cx, cy);
    canvas.rotate(angle);

    final path = Path()
      ..moveTo(0, s)
      ..cubicTo(s * 0.2, s * 0.7, s * 0.3, s * 0.4, s * 0.6, s * 0.3)
      ..cubicTo(s * 0.7, s * 0.2, s * 0.9, s * 0.1, s, 0)
      ..moveTo(s * 0.2, s * 0.8)
      ..cubicTo(s * 0.4, s * 0.6, s * 0.6, s * 0.4, s * 0.8, s * 0.2)
      ..moveTo(s * 0.35, s * 0.35)
      ..addOval(Rect.fromCircle(center: Offset(s * 0.35, s * 0.35), radius: 2.2));

    canvas.drawPath(path, paint);
    canvas.restore();
  }

  void _drawDoubleInset(Canvas canvas, Size size, Paint paint, Paint fine) {
    const outerPad = 8.0;
    const innerPad = 14.0;
    final w = size.width;
    final h = size.height;

    // Outer rectangle
    canvas.drawRect(Rect.fromLTRB(outerPad, outerPad, w - outerPad, h - outerPad), paint);
    // Inner rectangle
    canvas.drawRect(Rect.fromLTRB(innerPad, innerPad, w - innerPad, h - innerPad), fine);

    // 4 Corner Diamond / Star accents
    void drawDiamond(double cx, double cy) {
      final p = Path()
        ..moveTo(cx, cy - 3.5)
        ..lineTo(cx + 3.5, cy)
        ..lineTo(cx, cy + 3.5)
        ..lineTo(cx - 3.5, cy)
        ..close();
      canvas.drawPath(p, Paint()..color = color..style = PaintingStyle.fill);
    }

    final mid = (outerPad + innerPad) / 2;
    drawDiamond(mid, mid);
    drawDiamond(w - mid, mid);
    drawDiamond(w - mid, h - mid);
    drawDiamond(mid, h - mid);
  }

  void _drawRoyalFlourish(Canvas canvas, Size size, Paint paint, Paint fine) {
    const pad = 10.0;
    const s = 22.0;
    final w = size.width;
    final h = size.height;

    // Inset frame
    canvas.drawRect(Rect.fromLTRB(pad, pad, w - pad, h - pad), fine);

    // Flourish brackets in corners
    void drawFlourish(double x, double y, bool flipX, bool flipY) {
      final fx = flipX ? -1.0 : 1.0;
      final fy = flipY ? -1.0 : 1.0;
      final p = Path()
        ..moveTo(x + (s * fx), y)
        ..cubicTo(x + (s * 0.4 * fx), y + (s * 0.1 * fy), x + (s * 0.1 * fx), y + (s * 0.4 * fy), x, y + (s * fy))
        ..moveTo(x + (s * 0.7 * fx), y + (s * 0.2 * fy))
        ..lineTo(x + (s * 0.2 * fx), y + (s * 0.7 * fy));
      canvas.drawPath(p, paint);
    }

    drawFlourish(pad + 2, pad + 2, false, false);
    drawFlourish(w - pad - 2, pad + 2, true, false);
    drawFlourish(w - pad - 2, h - pad - 2, true, true);
    drawFlourish(pad + 2, h - pad - 2, false, true);
  }

  void _drawBotanicalVine(Canvas canvas, Size size, Paint paint, Paint fine) {
    const pad = 10.0;
    const len = 30.0;
    final w = size.width;
    final h = size.height;

    // Light perimeter line
    canvas.drawRect(Rect.fromLTRB(pad, pad, w - pad, h - pad), fine);

    // Botanical leaves at 4 corners
    void drawVine(double x, double y, double dx, double dy) {
      final p = Path()
        ..moveTo(x, y + len * dy)
        ..cubicTo(x + 4 * dx, y + (len * 0.6) * dy, x + (len * 0.6) * dx, y + 4 * dy, x + len * dx, y);
      canvas.drawPath(p, paint);

      // Delicate leaves
      final leaf1 = Path()
        ..moveTo(x + 5 * dx, y + 10 * dy)
        ..quadraticBezierTo(x + 9 * dx, y + 8 * dy, x + 7 * dx, y + 13 * dy)
        ..close();
      canvas.drawPath(leaf1, Paint()..color = color..style = PaintingStyle.fill);

      final leaf2 = Path()
        ..moveTo(x + 10 * dx, y + 5 * dy)
        ..quadraticBezierTo(x + 8 * dx, y + 9 * dy, x + 13 * dx, y + 7 * dy)
        ..close();
      canvas.drawPath(leaf2, Paint()..color = color..style = PaintingStyle.fill);
    }

    drawVine(pad + 1, pad + 1, 1, 1);
    drawVine(w - pad - 1, pad + 1, -1, 1);
    drawVine(w - pad - 1, h - pad - 1, -1, -1);
    drawVine(pad + 1, h - pad - 1, 1, -1);
  }

  @override
  bool shouldRepaint(_VintageMarginPainter old) =>
      old.style != style || old.color != color || old.isDark != isDark;
}
