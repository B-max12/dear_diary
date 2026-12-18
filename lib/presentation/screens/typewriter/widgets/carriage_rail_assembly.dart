import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme/typewriter_theme.dart';

/// Computes synchronized carriage pill, emitter slit, and T-bar X coordinates
/// so the carriage never clips off the screen edges while the T-bar tracks the
/// active character column faithfully.
class CarriageGeometry {
  const CarriageGeometry({
    required this.pillCenterX,
    required this.tBarX,
    required this.emitterX,
  });

  static const double pillWidth = 92.0;
  static const double pillHeight = 32.0;
  static const double endCapWidth = 13.0;

  final double pillCenterX;
  final double tBarX;
  final double emitterX;

  static CarriageGeometry resolve({
    required double cursorX,
    required double stageWidth,
  }) {
    final double safeWidth = stageWidth <= 0 ? 360.0 : stageWidth;
    const double minPillCenter = (pillWidth * 0.5) + 4.0;
    final double maxPillCenter =
        (safeWidth - pillWidth * 0.5 - 4.0).clamp(minPillCenter, safeWidth);

    final double pillCenterX = cursorX.clamp(minPillCenter, maxPillCenter);
    final double pillLeft = pillCenterX - pillWidth * 0.5;
    final double pillRight = pillCenterX + pillWidth * 0.5;

    final double tBarX = cursorX.clamp(pillLeft + 12.0, pillRight - 12.0);
    // Emitter slit stays nestled cleanly on the top rim right beneath the T-bar.
    final double emitterX = ui.lerpDouble(pillCenterX, tBarX, 0.72)!
        .clamp(pillLeft + 18.0, pillRight - 18.0);

    return CarriageGeometry(
      pillCenterX: pillCenterX,
      tBarX: tBarX,
      emitterX: emitterX,
    );
  }
}

/// Custom-rendered 3D cylindrical horizontal metal guide rail, end-caps,
/// matte graphite sliding carriage pill, glowing amber emitter slit, 3-LED
/// hardware status indicator array, and mechanical striking T-bar hammer.
class CarriageRailAssembly extends StatelessWidget {
  const CarriageRailAssembly({
    super.key,
    required this.railY,
    required this.cursorX,
    required this.strikeProgress,
    required this.lightIntensity,
    required this.isTypingActive,
    required this.keyPulse,
    required this.isMarginWarning,
    required this.returnLedGlow,
  });

  final double railY;
  final double cursorX;

  /// `0.0` at rest, `1.0` full upward strike onto the active character cell,
  /// negative values (`~ -0.35`) retract into the carriage slot during return.
  final double strikeProgress;
  final double lightIntensity;
  final bool isTypingActive;
  final double keyPulse;
  final bool isMarginWarning;
  final double returnLedGlow;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        isComplex: true,
        willChange: true,
        painter: _CarriageRailPainter(
          railY: railY,
          cursorX: cursorX,
          strikeProgress: strikeProgress,
          lightIntensity: lightIntensity,
          isTypingActive: isTypingActive,
          keyPulse: keyPulse,
          isMarginWarning: isMarginWarning,
          returnLedGlow: returnLedGlow,
        ),
        size: Size.infinite,
      ),
    );
  }
}

class _CarriageRailPainter extends CustomPainter {
  _CarriageRailPainter({
    required this.railY,
    required this.cursorX,
    required this.strikeProgress,
    required this.lightIntensity,
    required this.isTypingActive,
    required this.keyPulse,
    required this.isMarginWarning,
    required this.returnLedGlow,
  });

  final double railY;
  final double cursorX;
  final double strikeProgress;
  final double lightIntensity;
  final bool isTypingActive;
  final double keyPulse;
  final bool isMarginWarning;
  final double returnLedGlow;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final CarriageGeometry geom = CarriageGeometry.resolve(
      cursorX: cursorX,
      stageWidth: size.width,
    );

    _paintHorizontalRail(canvas, size);
    _paintEndCaps(canvas, size);
    _paintTBarHammer(canvas, geom);
    _paintCarriagePill(canvas, geom);
    _paintEmitterSlit(canvas, geom);
    _paintStatusLeds(canvas, geom);
  }

  void _paintHorizontalRail(Canvas canvas, Size size) {
    const double railHeight = 14.5;
    final double railTop = railY - railHeight * 0.5;
    final Rect railRect = Rect.fromLTWH(0, railTop, size.width, railHeight);

    // Soft cast drop shadow beneath the cylindrical metal bar.
    canvas.drawRect(
      Rect.fromLTWH(0, railTop + 4, size.width, railHeight + 7),
      Paint()
        ..color = const Color(0x88060605)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );

    // 3D anodized gunmetal cylindrical gradient with crisp upper-mid specular ridge.
    canvas.drawRect(
      railRect,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, railTop),
          Offset(0, railTop + railHeight),
          const <Color>[
            Color(0xFF0A0A09),
            Color(0xFF1F1F1D),
            TypewriterTheme.railSpecular,
            Color(0xFF20201E),
            TypewriterTheme.railBody,
            Color(0xFF080807),
          ],
          const <double>[0.0, 0.22, 0.36, 0.52, 0.80, 1.0],
        ),
    );

    // Subtle sharp specular glint line across the cylindrical peak.
    canvas.drawLine(
      Offset(CarriageGeometry.endCapWidth, railTop + railHeight * 0.35),
      Offset(
        size.width - CarriageGeometry.endCapWidth,
        railTop + railHeight * 0.35,
      ),
      Paint()
        ..color = const Color(0x40FFFFFF)
        ..strokeWidth = 0.65,
    );
  }

  void _paintEndCaps(Canvas canvas, Size size) {
    const double capW = CarriageGeometry.endCapWidth;
    const double capH = 19.5;
    final double capTop = railY - capH * 0.5;

    void drawCap(Rect rect, {required bool isLeft}) {
      final RRect rrect = RRect.fromRectAndCorners(
        rect,
        topRight: isLeft ? const Radius.circular(3.0) : Radius.zero,
        bottomRight: isLeft ? const Radius.circular(3.0) : Radius.zero,
        topLeft: isLeft ? Radius.zero : const Radius.circular(3.0),
        bottomLeft: isLeft ? Radius.zero : const Radius.circular(3.0),
      );

      // Shadow under collar.
      canvas.drawRRect(
        rrect.shift(const Offset(0, 3)),
        Paint()
          ..color = const Color(0x8A050504)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );

      // Machined cylindrical collar gradient.
      canvas.drawRRect(
        rrect,
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(0, capTop),
            Offset(0, capTop + capH),
            const <Color>[
              Color(0xFF131311),
              Color(0xFF2C2C29),
              Color(0xFF474642),
              Color(0xFF232321),
              Color(0xFF0E0E0D),
            ],
            const <double>[0.0, 0.22, 0.36, 0.60, 1.0],
          ),
      );

      // Inner vertical machined bevel seam.
      final double seamX = isLeft ? rect.right - 1.0 : rect.left + 1.0;
      canvas.drawLine(
        Offset(seamX, capTop + 1.5),
        Offset(seamX, capTop + capH - 1.5),
        Paint()
          ..color = const Color(0x55FFFFFF)
          ..strokeWidth = 0.7,
      );
    }

    drawCap(Rect.fromLTWH(0, capTop, capW, capH), isLeft: true);
    drawCap(Rect.fromLTWH(size.width - capW, capTop, capW, capH), isLeft: false);
  }

  void _paintTBarHammer(Canvas canvas, CarriageGeometry geom) {
    final double pillTop = (railY + 1.0) - CarriageGeometry.pillHeight * 0.5;
    final double x = geom.tBarX;

    // Positive strikeProgress extends upward to stamp the character cell;
    // negative strikeProgress ducks slightly into the carriage slot during return.
    final double liftOffset = strikeProgress >= 0
        ? strikeProgress * 15.5
        : strikeProgress * 7.5;

    const double restingStemHeight = 16.5;
    const double stemWidth = 3.6;
    const double crossbarWidth = 17.5;
    const double crossbarHeight = 3.8;

    final double topOfCrossbar =
        (pillTop - restingStemHeight - liftOffset).clamp(0.0, pillTop - 4.0);
    final double stemTop = topOfCrossbar + crossbarHeight - 0.6;
    final double stemBottom = pillTop + 4.0;

    final RRect crossbarRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        x - crossbarWidth * 0.5,
        topOfCrossbar,
        crossbarWidth,
        crossbarHeight,
      ),
      const Radius.circular(1.2),
    );
    final Rect stemRect = Rect.fromLTRB(
      x - stemWidth * 0.5,
      stemTop,
      x + stemWidth * 0.5,
      stemBottom,
    );

    // Subtle dark mechanical shadow behind the T-bar on the paper.
    final Paint shadowPaint = Paint()
      ..color = const Color(0x70080807)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.5);
    canvas.drawRRect(crossbarRect.shift(const Offset(0, 1.8)), shadowPaint);
    canvas.drawRect(stemRect.shift(const Offset(0, 1.5)), shadowPaint);

    // Matte black forged steel body.
    final Paint steelPaint = Paint()..color = TypewriterTheme.strikerSteel;
    canvas.drawRect(stemRect, steelPaint);
    canvas.drawRRect(crossbarRect, steelPaint);

    // Subtle metallic rim highlights so the silhouette stays razor-crisp in both
    // spotlight glow and dim room shadow.
    final Paint rimPaint = Paint()
      ..color = TypewriterTheme.strikerRim.withValues(alpha: 0.72)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.75;
    canvas.drawLine(
      Offset(x - crossbarWidth * 0.5 + 1.0, topOfCrossbar + 0.5),
      Offset(x + crossbarWidth * 0.5 - 1.0, topOfCrossbar + 0.5),
      rimPaint,
    );
    canvas.drawLine(
      Offset(x - stemWidth * 0.5 + 0.5, stemTop),
      Offset(x - stemWidth * 0.5 + 0.5, pillTop),
      rimPaint..color = TypewriterTheme.strikerRim.withValues(alpha: 0.42),
    );
  }

  void _paintCarriagePill(Canvas canvas, CarriageGeometry geom) {
    final Rect pillRect = Rect.fromCenter(
      center: Offset(geom.pillCenterX, railY + 1.0),
      width: CarriageGeometry.pillWidth,
      height: CarriageGeometry.pillHeight,
    );
    final RRect pillRRect = RRect.fromRectAndRadius(
      pillRect,
      const Radius.circular(CarriageGeometry.pillHeight * 0.5),
    );

    // Ambient soft drop shadow beneath the sliding pill.
    canvas.drawRRect(
      pillRRect.shift(const Offset(0, 5.5)),
      Paint()
        ..color = const Color(0xAA050504)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    canvas.drawRRect(
      pillRRect.shift(const Offset(0, 2.0)),
      Paint()
        ..color = const Color(0x99060605)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.5),
    );

    // Matte dark graphite housing body with top bevel shading.
    canvas.drawRRect(
      pillRRect,
      Paint()
        ..shader = ui.Gradient.linear(
          pillRect.topCenter,
          pillRect.bottomCenter,
          const <Color>[
            Color(0xFF403F3B),
            TypewriterTheme.carriageBody,
            Color(0xFF282725),
            Color(0xFF201F1D),
          ],
          const <double>[0.0, 0.28, 0.78, 1.0],
        ),
    );

    // Crisp subtle top bevel highlight rim.
    canvas.drawRRect(
      pillRRect.deflate(0.6),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9
        ..shader = ui.Gradient.linear(
          pillRect.topCenter,
          pillRect.bottomCenter,
          const <Color>[
            Color(0x665B5A55),
            Color(0x18FFFFFF),
            Color(0x440B0B0A),
          ],
          const <double>[0.0, 0.35, 1.0],
        ),
    );
  }

  void _paintEmitterSlit(Canvas canvas, CarriageGeometry geom) {
    final double pillTop = (railY + 1.0) - CarriageGeometry.pillHeight * 0.5;
    final double slitCenterY = pillTop + 2.4;
    final Rect slitRect = Rect.fromCenter(
      center: Offset(geom.emitterX, slitCenterY),
      width: 18.0,
      height: 2.6,
    );
    final RRect slitRRect = RRect.fromRectAndRadius(
      slitRect,
      const Radius.circular(1.3),
    );

    // Dark machined recess slot.
    canvas.drawRRect(
      slitRRect.inflate(0.8),
      Paint()..color = const Color(0xFF1A1917),
    );

    if (lightIntensity <= 0.001) return;

    final double effectiveGlow =
        (lightIntensity + keyPulse * 0.14).clamp(0.0, 1.0);

    // Soft outer tungsten bloom spilling locally around the slit.
    canvas.drawRRect(
      slitRRect.inflate(3.5),
      Paint()
        ..color = TypewriterTheme.emitterCore.withValues(
          alpha: 0.42 * effectiveGlow,
        )
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7.5),
    );

    // Warm glowing emitter slit core.
    canvas.drawRRect(
      slitRRect,
      Paint()
        ..shader = ui.Gradient.linear(
          slitRect.centerLeft,
          slitRect.centerRight,
          <Color>[
            TypewriterTheme.emitterCore.withValues(alpha: 0.85 * effectiveGlow),
            TypewriterTheme.emitterHotCore.withValues(alpha: effectiveGlow),
            TypewriterTheme.emitterCore.withValues(alpha: 0.85 * effectiveGlow),
          ],
          const <double>[0.0, 0.5, 1.0],
        ),
    );
  }

  void _paintStatusLeds(Canvas canvas, CarriageGeometry geom) {
    final double pillLeft = geom.pillCenterX - CarriageGeometry.pillWidth * 0.5;
    final double ledY = railY + 1.2;
    const double spacing = 9.0;
    final double firstLedX = pillLeft + 17.5;

    // LED 1 (Left — State): Emerald green idle, warm amber while actively typing.
    final Color led1Color =
        isTypingActive ? TypewriterTheme.ledAmber : TypewriterTheme.ledGreen;

    // LED 2 (Center — Lamp/Activity): Warm amber when lamp on, subtly pulsing on keystroke.
    final bool lampOn = lightIntensity > 0.001;
    final Color led2Color =
        lampOn ? TypewriterTheme.ledAmber : TypewriterTheme.ledOff;
    final double led2Strength =
        lampOn ? (0.72 + lightIntensity * 0.22 + keyPulse * 0.25).clamp(0.0, 1.0) : 0.0;

    // LED 3 (Right — Margin/Return): Warning amber-red near line/sheet end,
    // brief green/amber glow right after a carriage return, else dim unlit recess.
    Color led3Color = TypewriterTheme.ledOff;
    double led3Strength = 0.0;
    if (isMarginWarning) {
      led3Color = TypewriterTheme.ledWarning;
      led3Strength = 0.92;
    } else if (returnLedGlow > 0.04) {
      led3Color = Color.lerp(
        TypewriterTheme.ledAmber,
        TypewriterTheme.ledGreen,
        0.65,
      )!;
      led3Strength = returnLedGlow.clamp(0.0, 1.0);
    }

    _drawSingleLed(
      canvas,
      center: Offset(firstLedX, ledY),
      color: led1Color,
      glowStrength: isTypingActive ? 0.96 : 0.86,
    );
    _drawSingleLed(
      canvas,
      center: Offset(firstLedX + spacing, ledY),
      color: led2Color,
      glowStrength: led2Strength,
    );
    _drawSingleLed(
      canvas,
      center: Offset(firstLedX + spacing * 2, ledY),
      color: led3Color,
      glowStrength: led3Strength,
    );
  }

  void _drawSingleLed(
    Canvas canvas, {
    required Offset center,
    required Color color,
    required double glowStrength,
  }) {
    // Dark circular hardware recess bezel.
    canvas.drawCircle(
      center,
      3.3,
      Paint()..color = const Color(0xFF1A1917),
    );

    if (glowStrength > 0.02) {
      // Soft outer halo.
      canvas.drawCircle(
        center,
        4.6,
        Paint()
          ..color = color.withValues(alpha: 0.42 * glowStrength)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.2),
      );

      // Lit LED lens.
      canvas.drawCircle(
        center,
        2.3,
        Paint()..color = color.withValues(alpha: (0.45 + 0.55 * glowStrength).clamp(0.0, 1.0)),
      );

      // Tiny bright center specular pinpoint.
      canvas.drawCircle(
        center.translate(-0.5, -0.5),
        0.75,
        Paint()..color = Colors.white.withValues(alpha: 0.52 * glowStrength),
      );
    } else {
      // Unlit recessed dome.
      canvas.drawCircle(
        center,
        2.2,
        Paint()..color = TypewriterTheme.ledOff,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CarriageRailPainter oldDelegate) {
    return oldDelegate.railY != railY ||
        oldDelegate.cursorX != cursorX ||
        oldDelegate.strikeProgress != strikeProgress ||
        oldDelegate.lightIntensity != lightIntensity ||
        oldDelegate.isTypingActive != isTypingActive ||
        oldDelegate.keyPulse != keyPulse ||
        oldDelegate.isMarginWarning != isMarginWarning ||
        oldDelegate.returnLedGlow != returnLedGlow;
  }
}

