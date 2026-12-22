import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../models/lamp_settings.dart';
import '../theme/typewriter_theme.dart';
import '../utils/typewriter_layout.dart';

/// Immutable pre-generated paper pulp/dust speckle for zero-allocation 120 FPS rendering.
class _PaperSpeckle {
  const _PaperSpeckle({
    required this.xFrac,
    required this.yTile,
    required this.rx,
    required this.ry,
    required this.rotation,
    required this.alpha,
  });

  final double xFrac;
  final double yTile;
  final double rx;
  final double ry;
  final double rotation;
  final double alpha;
}

/// Builds the iconic tapered curved platen paper silhouette.
///
/// Wide near the horizontal guide rail (and extending smoothly behind the
/// lower control deck), tapering inward with rounded upper shoulders toward
/// [paperTopY] to simulate thick paper wrapping backward over a cylindrical
/// typewriter platen drum.
Path buildCurvedPaperPath({
  required Size size,
  required double paperTopY,
  required double railY,
}) {
  final double w = size.width;
  final double h = size.height;
  final double safeTopY = math.min(paperTopY, h);
  final double topInset = math.min(w * 0.25, (w * 0.072).clamp(12.0, 42.0));
  final double cornerRadius = math.min(
    math.max(0.0, (h - safeTopY) * 0.4),
    (w * 0.068).clamp(12.0, 32.0),
  );
  final double lowerBound = math.min(h, safeTopY + 80.0);
  final double taperBottomY = (railY + 26.0).clamp(lowerBound, h);

  final Path path = Path();

  // Start at bottom-left edge.
  path.moveTo(0, h);
  // Rise straight along left edge behind the control deck up to the rail zone.
  path.lineTo(0, taperBottomY);
  // Gently curve inward as the paper wraps up and backward around the platen.
  path.cubicTo(
    0,
    paperTopY + (taperBottomY - paperTopY) * 0.56,
    topInset * 0.38,
    paperTopY + (taperBottomY - paperTopY) * 0.18,
    topInset,
    paperTopY + cornerRadius,
  );
  // Softly rounded upper-left shoulder.
  path.quadraticBezierTo(
    topInset + 2.0,
    paperTopY,
    topInset + cornerRadius,
    paperTopY,
  );
  // Subtle slight convex platen crown across top edge.
  path.quadraticBezierTo(
    w * 0.5,
    paperTopY - 2.5,
    w - topInset - cornerRadius,
    paperTopY,
  );
  // Softly rounded upper-right shoulder.
  path.quadraticBezierTo(
    w - topInset - 2.0,
    paperTopY,
    w - topInset,
    paperTopY + cornerRadius,
  );
  // Gently curve back outward toward full width near the rail.
  path.cubicTo(
    w - topInset * 0.38,
    paperTopY + (taperBottomY - paperTopY) * 0.18,
    w,
    paperTopY + (taperBottomY - paperTopY) * 0.56,
    w,
    taperBottomY,
  );
  // Continue smoothly down behind the lower control deck.
  path.lineTo(w, h);
  path.close();

  return path;
}

/// Custom-rendered curved platen paper sheet with:
/// - Real-time GLSL fragment shader (or high-precision multi-layer fallback)
///   for cylindrical top curvature shading + conical moving tungsten spotlight.
/// - Pre-generated organic pulp speckles scrolling vertically in lockstep with
///   typed text lines.
/// - Crisp carbon typewriter ink that absorbs light naturally (high contrast in
///   the warm spotlight beam, moody low contrast in shadow).
class CurvedPaperCanvas extends StatelessWidget {
  const CurvedPaperCanvas({
    super.key,
    required this.layout,
    required this.lampSettings,
    required this.daylightFactor,
    required this.emitterX,
    required this.paperTopY,
    required this.railY,
    required this.leftMargin,
    required this.lineHeight,
    required this.effectiveScrollY,
    required this.textStyle,
    required this.isEmpty,
    this.paperShaderProgram,
    this.showPlaceholder = true,
    this.paintText = true,
  });

  final TypewriterLayoutResult layout;
  final LampSettings lampSettings;
  final double daylightFactor;
  final double emitterX;
  final double paperTopY;
  final double railY;
  final double leftMargin;
  final double lineHeight;
  final double effectiveScrollY;
  final TextStyle textStyle;
  final bool isEmpty;
  final ui.FragmentProgram? paperShaderProgram;
  final bool showPlaceholder;
  final bool paintText;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        isComplex: true,
        willChange: true,
        painter: CurvedPaperPainter(
          layout: layout,
          lampSettings: lampSettings,
          daylightFactor: daylightFactor,
          emitterX: emitterX,
          paperTopY: paperTopY,
          railY: railY,
          leftMargin: leftMargin,
          lineHeight: lineHeight,
          effectiveScrollY: effectiveScrollY,
          textStyle: textStyle,
          isEmpty: isEmpty,
          paperShaderProgram: paperShaderProgram,
          showPlaceholder: showPlaceholder,
          paintText: paintText,
        ),
        size: Size.infinite,
      ),
    );
  }
}

class CurvedPaperPainter extends CustomPainter {
  CurvedPaperPainter({
    required this.layout,
    required this.lampSettings,
    required this.daylightFactor,
    required this.emitterX,
    required this.paperTopY,
    required this.railY,
    required this.leftMargin,
    required this.lineHeight,
    required this.effectiveScrollY,
    required this.textStyle,
    required this.isEmpty,
    this.paperShaderProgram,
    this.showPlaceholder = true,
    this.paintText = true,
  });

  final TypewriterLayoutResult layout;
  final LampSettings lampSettings;
  final double daylightFactor;
  final double emitterX;
  final double paperTopY;
  final double railY;
  final double leftMargin;
  final double lineHeight;
  final double effectiveScrollY;
  final TextStyle textStyle;
  final bool isEmpty;
  final ui.FragmentProgram? paperShaderProgram;
  final bool showPlaceholder;
  final bool paintText;

  static const double _speckleTileHeight = 520.0;
  static final List<_PaperSpeckle> _speckles = _generateSpeckles();

  static List<_PaperSpeckle> _generateSpeckles() {
    final math.Random rng = math.Random(196708);
    final List<_PaperSpeckle> items = <_PaperSpeckle>[];
    for (int i = 0; i < 115; i++) {
      final double baseRadius = 0.45 + rng.nextDouble() * 0.95;
      items.add(
        _PaperSpeckle(
          xFrac: 0.03 + rng.nextDouble() * 0.94,
          yTile: rng.nextDouble() * _speckleTileHeight,
          rx: baseRadius * (0.75 + rng.nextDouble() * 0.55),
          ry: baseRadius * (0.65 + rng.nextDouble() * 0.50),
          rotation: rng.nextDouble() * math.pi,
          alpha: 0.11 + rng.nextDouble() * 0.24,
        ),
      );
    }
    return List<_PaperSpeckle>.unmodifiable(items);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final Path paperPath = buildCurvedPaperPath(
      size: size,
      paperTopY: paperTopY,
      railY: railY,
    );

    // Subtle soft ambient drop shadow cast by the paper edge onto the dark studio desk.
    canvas.drawPath(
      paperPath.shift(const Offset(0, -1)),
      Paint()
        ..color = const Color(0x55000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );

    canvas.save();
    canvas.clipPath(paperPath);

    final double emitterY = railY - 12.5;
    final double spreadRad =
        (lampSettings.spreadDegrees * 0.5) * (math.pi / 180.0);
    final double activePaperSpan = math.max(railY - paperTopY, 120.0);
    final double reachPx =
        (lampSettings.reachPercent / 100.0) * activePaperSpan * 0.86;

    // 1. Paper surface + procedural grain + cylindrical platen shading + moving spotlight.
    if (paperShaderProgram != null) {
      _paintShaderPaper(
        canvas: canvas,
        size: size,
        emitterY: emitterY,
        spreadRad: spreadRad,
        reachPx: reachPx,
      );
    } else {
      _paintFallbackPaper(
        canvas: canvas,
        size: size,
        emitterY: emitterY,
        spreadRad: spreadRad,
        reachPx: reachPx,
      );
    }

    // 2. Organic paper pulp/dust speckles scrolling vertically in lockstep with text.
    _paintScrollingSpeckles(canvas, size);

    // 3. Crisp carbon typewriter ink (clipped strictly above the guide rail).
    if (paintText) {
      _paintTypewriterText(canvas, size);
    }

    // 4. Subtle top cylindrical curvature vignette so upper lines curve smoothly
    //    backward into darkness over the platen drum.
    _paintTopRollOffVignette(canvas, size);

    // 5. Subtle dark edge fade at very bottom right above the keyboard.
    final Rect bottomFadeRect = Rect.fromLTWH(
      0,
      size.height - 26,
      size.width,
      26,
    );
    canvas.drawRect(
      bottomFadeRect,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, size.height - 26),
          Offset(0, size.height),
          <Color>[
            Colors.transparent,
            TypewriterTheme.studioBgBottom.withValues(
              alpha: ui.lerpDouble(0.65, 0.35, daylightFactor)!,
            ),
          ],
        ),
    );

    canvas.restore();
  }

  void _paintShaderPaper({
    required Canvas canvas,
    required Size size,
    required double emitterY,
    required double spreadRad,
    required double reachPx,
  }) {
    final ui.FragmentShader shader = paperShaderProgram!.fragmentShader();
    shader.setFloat(0, size.width);
    shader.setFloat(1, size.height);
    shader.setFloat(2, emitterX);
    shader.setFloat(3, emitterY);
    shader.setFloat(4, lampSettings.lightIntensity);
    shader.setFloat(5, spreadRad);
    shader.setFloat(6, reachPx);
    shader.setFloat(7, daylightFactor);
    shader.setFloat(8, effectiveScrollY);
    shader.setFloat(9, paperTopY);
    shader.setFloat(10, railY);

    canvas.drawRect(
      Offset.zero & size,
      Paint()..shader = shader,
    );
  }

  /// High-precision multi-layered CustomPainter fallback used while the GLSL
  /// fragment program loads or in headless test environments.
  void _paintFallbackPaper({
    required Canvas canvas,
    required Size size,
    required double emitterY,
    required double spreadRad,
    required double reachPx,
  }) {
    final Color topColor = Color.lerp(
      TypewriterTheme.paperTopShadow,
      const Color(0xFFB5AA98),
      daylightFactor,
    )!;
    final Color midColor = Color.lerp(
      TypewriterTheme.paperUnlit,
      TypewriterTheme.paperDaylight,
      daylightFactor,
    )!;
    final Color lowerColor = Color.lerp(
      const Color(0xFF21201E),
      const Color(0xFFC5B9A6),
      daylightFactor,
    )!;

    // Base paper gradient with top cylindrical roll-off and lower rail shading.
    final double railStop = (railY / size.height).clamp(0.2, 0.9);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, paperTopY),
          Offset(0, size.height),
          <Color>[topColor, midColor, midColor, lowerColor],
          <double>[0.0, 0.24, railStop, 1.0],
        ),
    );

    // Conical upward tungsten spotlight beam.
    final double intensity = lampSettings.lightIntensity;
    if (intensity > 0.001 && railY > paperTopY) {
      canvas.save();
      canvas.clipRect(
        Rect.fromLTWH(
          0,
          paperTopY,
          size.width,
          math.max(0.0, railY - paperTopY + 4),
        ),
      );

      final double beamAlphaScale =
          intensity * ui.lerpDouble(1.0, 0.34, daylightFactor)!;

      // Soft outer penumbra fan.
      final double outerSpread = (spreadRad * 1.18).clamp(0.25, math.pi * 0.48);
      final double outerRadius = reachPx * 1.08;
      final Path outerFan = _buildConePath(
        origin: Offset(emitterX, emitterY + 6),
        halfAngle: outerSpread,
        radius: outerRadius,
      );
      canvas.drawPath(
        outerFan,
        Paint()
          ..shader = ui.Gradient.radial(
            Offset(emitterX, emitterY),
            outerRadius,
            <Color>[
              TypewriterTheme.spotlightHotspot.withValues(alpha: 0.88 * beamAlphaScale),
              TypewriterTheme.spotlightMid.withValues(alpha: 0.56 * beamAlphaScale),
              TypewriterTheme.spotlightOuter.withValues(alpha: 0.22 * beamAlphaScale),
              Colors.transparent,
            ],
            const <double>[0.0, 0.36, 0.72, 1.0],
          )
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 26),
      );

      // Brighter inner warm tungsten core cone.
      final double innerSpread = (spreadRad * 0.76).clamp(0.18, math.pi * 0.44);
      final double innerRadius = reachPx * 0.72;
      final Path innerFan = _buildConePath(
        origin: Offset(emitterX, emitterY + 4),
        halfAngle: innerSpread,
        radius: innerRadius,
      );
      canvas.drawPath(
        innerFan,
        Paint()
          ..shader = ui.Gradient.radial(
            Offset(emitterX, emitterY),
            innerRadius,
            <Color>[
              TypewriterTheme.emitterHotCore.withValues(alpha: 0.72 * beamAlphaScale),
              TypewriterTheme.spotlightHotspot.withValues(alpha: 0.48 * beamAlphaScale),
              Colors.transparent,
            ],
            const <double>[0.0, 0.45, 1.0],
          )
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16),
      );

      canvas.restore();
    }

    // Soft cast shadow immediately below the horizontal guide rail.
    canvas.drawRect(
      Rect.fromLTWH(0, railY, size.width, 32),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, railY),
          Offset(0, railY + 32),
          const <Color>[Color(0x55080807), Colors.transparent],
        ),
    );
  }

  Path _buildConePath({
    required Offset origin,
    required double halfAngle,
    required double radius,
  }) {
    final double startAngle = -math.pi / 2 - halfAngle;
    final double sweepAngle = halfAngle * 2;
    return Path()
      ..moveTo(origin.dx, origin.dy)
      ..arcTo(
        Rect.fromCircle(center: origin, radius: radius),
        startAngle,
        sweepAngle,
        false,
      )
      ..close();
  }

  void _paintScrollingSpeckles(Canvas canvas, Size size) {
    final double wrappedOffset =
        ((effectiveScrollY % _speckleTileHeight) + _speckleTileHeight) %
            _speckleTileHeight;
    final Color speckleBase = Color.lerp(
      const Color(0xFF141311),
      const Color(0xFF5D5346),
      daylightFactor,
    )!;

    final Paint paint = Paint()..style = PaintingStyle.fill;

    for (final _PaperSpeckle s in _speckles) {
      double y = s.yTile - wrappedOffset;
      while (y < paperTopY - 4) {
        y += _speckleTileHeight;
      }

      final double x = s.xFrac * size.width;
      while (y < size.height + 4) {
        // Fade speckles subtly near the very top roll-off curve.
        final double topFade = ((y - paperTopY) / 48.0).clamp(0.15, 1.0);
        paint.color = speckleBase.withValues(alpha: s.alpha * topFade);

        canvas.save();
        canvas.translate(x, y);
        canvas.rotate(s.rotation);
        canvas.drawOval(
          Rect.fromCenter(center: Offset.zero, width: s.rx * 2, height: s.ry * 2),
          paint,
        );
        canvas.restore();

        y += _speckleTileHeight;
      }
    }
  }

  void _paintTypewriterText(Canvas canvas, Size size) {
    canvas.save();
    // Clip text strictly to the platen stage above the horizontal guide rail.
    canvas.clipRect(
      Rect.fromLTWH(0, paperTopY, size.width, math.max(0, railY - paperTopY - 6)),
    );

    // Active line baseline anchored cleanly just above the resting T-bar striker.
    final double activeLineTopY = railY - 24.0 - lineHeight;

    if (isEmpty && showPlaceholder) {
      final Color placeholderColor = Color.lerp(
        const Color(0x5A1C1A17),
        const Color(0x66403A32),
        daylightFactor,
      )!;
      final TextPainter ghostPainter = TextPainter(
        text: TextSpan(
          text: 'Begin here',
          style: textStyle.copyWith(color: placeholderColor),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      ghostPainter.paint(canvas, Offset(leftMargin, activeLineTopY));
      canvas.restore();
      return;
    }

    // Carbon ink stays crisp dark charcoal inside the lit beam and naturally
    // recedes into moody low-contrast shadow outside the cone (ink absorbs light).
    final TextStyle inkStyle = textStyle.copyWith(
      color: TypewriterTheme.inkCarbon.withValues(alpha: 0.92),
    );

    for (int i = 0; i < layout.lines.length; i++) {
      final double y = activeLineTopY + (i * lineHeight - effectiveScrollY);
      if (y + lineHeight < paperTopY - 8 || y > railY) {
        continue;
      }

      final String lineText = layout.lines[i].text;
      if (lineText.isEmpty) continue;

      final TextPainter linePainter = TextPainter(
        text: TextSpan(text: lineText, style: inkStyle),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      linePainter.paint(canvas, Offset(leftMargin, y));
    }

    canvas.restore();
  }

  void _paintTopRollOffVignette(Canvas canvas, Size size) {
    final double maxRoll = math.max(0.0, math.min(120.0, size.height - paperTopY));
    final double rollHeight = ((railY - paperTopY) * 0.36).clamp(
      math.min(40.0, maxRoll),
      maxRoll,
    );
    if (rollHeight <= 0.5) return;
    final Color shadowColor = Color.lerp(
      TypewriterTheme.studioBgTop,
      const Color(0xFF474139),
      daylightFactor * 0.72,
    )!;

    canvas.drawRect(
      Rect.fromLTWH(0, paperTopY, size.width, rollHeight),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, paperTopY),
          Offset(0, paperTopY + rollHeight),
          <Color>[
            shadowColor.withValues(alpha: ui.lerpDouble(0.76, 0.34, daylightFactor)!),
            shadowColor.withValues(alpha: ui.lerpDouble(0.32, 0.12, daylightFactor)!),
            Colors.transparent,
          ],
          const <double>[0.0, 0.42, 1.0],
        ),
    );
  }

  @override
  bool shouldRepaint(covariant CurvedPaperPainter oldDelegate) {
    return oldDelegate.layout != layout ||
        oldDelegate.lampSettings != lampSettings ||
        oldDelegate.daylightFactor != daylightFactor ||
        oldDelegate.emitterX != emitterX ||
        oldDelegate.paperTopY != paperTopY ||
        oldDelegate.railY != railY ||
        oldDelegate.leftMargin != leftMargin ||
        oldDelegate.lineHeight != lineHeight ||
        oldDelegate.effectiveScrollY != effectiveScrollY ||
        oldDelegate.isEmpty != isEmpty ||
        oldDelegate.paperShaderProgram != paperShaderProgram ||
        oldDelegate.showPlaceholder != showPlaceholder ||
        oldDelegate.paintText != paintText;
  }
}

