import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../domain/entities/gratitude_note.dart';

/// Ultra-realistic 3D optical glass mason jar painter with:
/// - Grounded ambient contact shadow & warm golden lantern-glow aura
/// - Thick double-walled refractive glass base & curved specular reflections
/// - Threaded glass neck & brass bail-wire collar
/// - Sculpted 3D cork stopper with bevels, grain & smooth pop-and-tilt open kinematics
/// - Gravity-settled rolled parchment scrolls tied with silk ribbons
/// - Interactive shake-to-tumble ballistic scroll physics
/// - Floating warm golden fireflies / stardust drifting inside the glass
class GratitudeJarPainter extends CustomPainter {
  const GratitudeJarPainter({
    required this.notes,
    required this.isDark,
    this.lidOpenProgress = 0.0,
    this.ambientPhase = 0.0,
    this.shakeProgress = 0.0,
    this.shakeSeed = 1,
    this.jarTitle = 'GRATITUDE JAR',
  });

  final List<GratitudeNote> notes;
  final bool isDark;
  final double lidOpenProgress;
  final double ambientPhase;
  final double shakeProgress;
  final int shakeSeed;
  final String jarTitle;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final jarTopY = h * 0.20;
    final jarBottomY = h * 0.91;
    final cornerRadius = w * 0.14;

    // 1. Grounded contact shadow beneath jar base
    final baseShadow = Paint()
      ..color = Colors.black.withValues(alpha: isDark ? 0.52 : 0.18)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.5, jarBottomY + 8),
        width: w * 0.72,
        height: 18,
      ),
      baseShadow,
    );

    // 2. Warm internal lantern/firefly aura radiating softly behind the glass
    final glowIntensity = (0.14 + (notes.length.clamp(0, 30) / 30.0) * 0.18) *
        (0.88 + 0.12 * math.sin(ambientPhase * math.pi * 2));
    final auraRect = Rect.fromCenter(
      center: Offset(w * 0.5, h * 0.62),
      width: w * 0.92,
      height: h * 0.66,
    );
    canvas.drawOval(
      auraRect,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFF6C667).withValues(alpha: glowIntensity),
            const Color(0xFFE5A93C).withValues(alpha: glowIntensity * 0.35),
            Colors.transparent,
          ],
        ).createShader(auraRect),
    );

    // Build reusable outer glass silhouette path
    final jarPath = _buildJarPath(w, h, jarTopY, jarBottomY, cornerRadius);

    // 3. Back glass interior tint (subtle cyan-cream refractive depth)
    final backGlassPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: isDark
            ? [
                const Color(0xFF47606E).withValues(alpha: 0.24),
                const Color(0xFF1A252C).withValues(alpha: 0.14),
                const Color(0xFF1A252C).withValues(alpha: 0.12),
                const Color(0xFF536F7D).withValues(alpha: 0.26),
              ]
            : [
                const Color(0xFFCFE4EC).withValues(alpha: 0.42),
                const Color(0xFFF7FBFD).withValues(alpha: 0.18),
                const Color(0xFFF7FBFD).withValues(alpha: 0.16),
                const Color(0xFFC2DBE6).withValues(alpha: 0.45),
              ],
        stops: const [0.0, 0.22, 0.78, 1.0],
      ).createShader(Rect.fromLTWH(0, jarTopY, w, jarBottomY - jarTopY));
    canvas.drawPath(jarPath, backGlassPaint);

    // 4. Clipped interior contents: thick bottom glass meniscus + gravity-stacked
    //    rolled parchment scrolls + golden drifting fireflies
    canvas.save();
    canvas.clipPath(jarPath);

    // Thick bottom glass refraction band
    final baseGlassRect = Rect.fromLTWH(w * 0.1, jarBottomY - 22, w * 0.8, 26);
    canvas.drawRect(
      baseGlassRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: isDark ? 0.03 : 0.18),
            Colors.white.withValues(alpha: isDark ? 0.14 : 0.48),
          ],
        ).createShader(baseGlassRect),
    );

    // Draw gravity-settled rolled scrolls (up to 36 visible layered scrolls)
    _paintSettledScrolls(canvas, w, h, jarTopY, jarBottomY);

    // Draw softly glowing drifting fireflies / stardust motes inside the glass
    _paintFireflies(canvas, w, h, jarTopY, jarBottomY);

    canvas.restore();

    // 5. Front glass reflection highlights, curved rim refraction & glass outline
    _paintFrontGlassReflections(
      canvas,
      jarPath,
      w,
      h,
      jarTopY,
      jarBottomY,
      cornerRadius,
    );

    // 6. Threaded glass neck & vintage brass wire collar
    _paintJarNeckAndCollar(canvas, w, h, jarTopY);

    // 7. Sculpted 3D Cork Stopper (animates up & tilts smoothly on lidOpenProgress)
    _paintCorkStopper(canvas, w, h, jarTopY);
  }

  Path _buildJarPath(
    double w,
    double h,
    double jarTopY,
    double jarBottomY,
    double cornerRadius,
  ) {
    return Path()
      ..moveTo(w * 0.25, jarTopY)
      ..cubicTo(w * 0.14, h * 0.23, w * 0.10, h * 0.27, w * 0.10, h * 0.34)
      ..lineTo(w * 0.10, jarBottomY - cornerRadius)
      ..quadraticBezierTo(
        w * 0.10,
        jarBottomY,
        w * 0.10 + cornerRadius,
        jarBottomY,
      )
      ..lineTo(w * 0.90 - cornerRadius, jarBottomY)
      ..quadraticBezierTo(
        w * 0.90,
        jarBottomY,
        w * 0.90,
        jarBottomY - cornerRadius,
      )
      ..lineTo(w * 0.90, h * 0.34)
      ..cubicTo(w * 0.90, h * 0.27, w * 0.86, h * 0.23, w * 0.75, jarTopY)
      ..close();
  }

  void _paintSettledScrolls(
    Canvas canvas,
    double w,
    double h,
    double jarTopY,
    double jarBottomY,
  ) {
    final visible = notes.take(36).toList();
    if (visible.isEmpty) return;

    // Gravity-settled pile stacking from the bottom up in neat staggered rows
    const perRow = 4;
    const scrollW = 42.0;
    const scrollH = 14.5;
    final shakeEnergy = math.sin(shakeProgress * math.pi);

    for (var i = 0; i < visible.length; i++) {
      final note = visible[i];
      final row = i ~/ perRow;
      final col = i % perRow;
      final seed = (note.id.hashCode ^ (i * 7919) ^ (shakeSeed * 131)) & 0x7fffffff;
      final jitterX = ((seed % 100) / 100.0 - 0.5) * 18.0;
      final jitterY = (((seed ~/ 100) % 100) / 100.0 - 0.5) * 5.0;
      final baseAngle = (((seed ~/ 10000) % 100) / 100.0 - 0.5) * 0.56;

      final rowShift = (row.isOdd ? 8.0 : -8.0);
      final settledX =
          (w * 0.23 + col * (w * 0.18) + rowShift + jitterX).clamp(
        w * 0.19,
        w * 0.81,
      );
      final settledY =
          (jarBottomY - 22.0 - row * 17.5 + jitterY).clamp(
        jarTopY + 54.0,
        jarBottomY - 18.0,
      );

      // Ballistic shake-to-tumble arc when the user shakes the jar!
      final launchHeight = (36.0 + (seed % 58)) * shakeEnergy;
      final driftX =
          math.sin((shakeProgress * 2.2 + (seed % 7)) * math.pi) *
              16.0 *
              shakeEnergy;
      final tumbleAngle =
          baseAngle + math.sin((shakeProgress * 3.0 + i) * math.pi) * 1.15 * shakeEnergy;

      final cx = (settledX + driftX).clamp(w * 0.18, w * 0.82);
      final cy = (settledY - launchHeight).clamp(jarTopY + 34.0, jarBottomY - 18.0);

      _drawRolledScroll(
        canvas: canvas,
        center: Offset(cx, cy),
        width: scrollW,
        height: scrollH,
        angle: tumbleAngle,
        baseColor: Color(note.colorCode),
      );
    }
  }

  void _drawRolledScroll({
    required Canvas canvas,
    required Offset center,
    required double width,
    required double height,
    required double angle,
    required Color baseColor,
  }) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);

    final rect = Rect.fromCenter(center: Offset.zero, width: width, height: height);
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(height * 0.45));

    // Soft shadow under each scroll for layered 3D pile depth
    canvas.drawRRect(
      rrect.shift(const Offset(0, 2.5)),
      Paint()
        ..color = Colors.black.withValues(alpha: isDark ? 0.40 : 0.16)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );

    // Cylindrical parchment body shading (top specular -> base -> warm bottom shadow)
    final topTint = Color.lerp(baseColor, Colors.white, 0.42)!;
    final botTint = Color.lerp(baseColor, const Color(0xFF3E2715), 0.34)!;
    canvas.drawRRect(
      rrect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [topTint, baseColor, botTint],
          stops: const [0.0, 0.48, 1.0],
        ).createShader(rect),
    );

    // Rolled hollow paper end-cap ovals on left & right ends
    final capPaint = Paint()
      ..color = Color.lerp(baseColor, const Color(0xFF2D1C0E), 0.45)!;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(-width * 0.44, 0),
        width: 4.5,
        height: height * 0.72,
      ),
      capPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(width * 0.44, 0),
        width: 4.5,
        height: height * 0.72,
      ),
      capPaint,
    );

    // Delicate silk ribbon band + tiny gold wax knot in center
    final ribbonRect = Rect.fromCenter(
      center: Offset.zero,
      width: 5.5,
      height: height + 1.0,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(ribbonRect, const Radius.circular(2)),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFF4D58A), Color(0xFFB8862B), Color(0xFF7D5615)],
        ).createShader(ribbonRect),
    );
    canvas.drawCircle(
      Offset.zero,
      2.3,
      Paint()..color = const Color(0xFFD4AF37),
    );

    canvas.restore();
  }

  void _paintFireflies(
    Canvas canvas,
    double w,
    double h,
    double jarTopY,
    double jarBottomY,
  ) {
    final count = (5 + notes.length.clamp(0, 12)).clamp(5, 14);
    final usableH = jarBottomY - jarTopY - 40;
    for (var i = 0; i < count; i++) {
      final phase = (ambientPhase + i * 0.173) % 1.0;
      final x = w * (0.20 + 0.60 * (0.5 + 0.45 * math.sin((phase * 2 + i) * math.pi)));
      final y = jarTopY + 24 + usableH * ((1.0 - phase + i * 0.23) % 1.0);
      final pulse = 0.45 + 0.55 * math.sin((ambientPhase * 4 + i * 1.1) * math.pi);
      final radius = 1.6 + (i % 3) * 0.7;

      // Soft outer halo
      canvas.drawCircle(
        Offset(x, y),
        radius * 4.2,
        Paint()
          ..color = const Color(0xFFFFD873).withValues(alpha: pulse * (isDark ? 0.34 : 0.24))
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );
      // Bright warm core
      canvas.drawCircle(
        Offset(x, y),
        radius,
        Paint()..color = const Color(0xFFFFF8DC).withValues(alpha: 0.65 + pulse * 0.35),
      );
    }
  }

  void _paintFrontGlassReflections(
    Canvas canvas,
    Path jarPath,
    double w,
    double h,
    double jarTopY,
    double jarBottomY,
    double cornerRadius,
  ) {
    // Primary curved left vertical specular streak
    final leftGlint = Path()
      ..moveTo(w * 0.16, h * 0.34)
      ..quadraticBezierTo(w * 0.145, h * 0.58, w * 0.165, h * 0.84);
    canvas.drawPath(
      leftGlint,
      Paint()
        ..color = Colors.white.withValues(alpha: isDark ? 0.26 : 0.76)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5.5
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5),
    );

    // Secondary thin crisp highlight next to primary glint
    final thinGlint = Path()
      ..moveTo(w * 0.205, h * 0.37)
      ..lineTo(w * 0.205, h * 0.62);
    canvas.drawPath(
      thinGlint,
      Paint()
        ..color = Colors.white.withValues(alpha: isDark ? 0.14 : 0.48)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round,
    );

    // Right shoulder rim reflection
    final rightRim = Path()
      ..moveTo(w * 0.84, h * 0.33)
      ..quadraticBezierTo(w * 0.86, h * 0.56, w * 0.84, h * 0.82);
    canvas.drawPath(
      rightRim,
      Paint()
        ..color = Colors.white.withValues(alpha: isDark ? 0.14 : 0.42)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );

    // Subtle glass meniscus rim along the curved bottom
    canvas.drawArc(
      Rect.fromLTWH(w * 0.16, jarBottomY - 14, w * 0.68, 12),
      0.1,
      math.pi - 0.2,
      false,
      Paint()
        ..color = Colors.white.withValues(alpha: isDark ? 0.18 : 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );

    // Outer glass wall contour
    canvas.drawPath(
      jarPath,
      Paint()
        ..color = isDark
            ? const Color(0xFFB4D2DF).withValues(alpha: 0.34)
            : const Color(0xFF7CA4B5).withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2,
    );
  }

  void _paintJarNeckAndCollar(Canvas canvas, double w, double h, double jarTopY) {
    // Glass screw-thread neck
    final neckRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(w * 0.5, jarTopY - 8),
        width: w * 0.54,
        height: 22,
      ),
      const Radius.circular(6),
    );
    canvas.drawRRect(
      neckRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: isDark
              ? [
                  const Color(0xFF5D7685).withValues(alpha: 0.45),
                  const Color(0xFF28353D).withValues(alpha: 0.28),
                  const Color(0xFF6A8594).withValues(alpha: 0.48),
                ]
              : [
                  const Color(0xFFCDE2EB).withValues(alpha: 0.72),
                  const Color(0xFFFFFFFF).withValues(alpha: 0.45),
                  const Color(0xFFBBD6E2).withValues(alpha: 0.76),
                ],
        ).createShader(neckRect.outerRect),
    );
    canvas.drawRRect(
      neckRect,
      Paint()
        ..color = isDark
            ? Colors.white.withValues(alpha: 0.24)
            : const Color(0xFF81A6B6).withValues(alpha: 0.62)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    // Screw thread glass ridges
    final threadPaint = Paint()
      ..color = Colors.white.withValues(alpha: isDark ? 0.22 : 0.72)
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    for (final dy in const [-12.0, -5.0]) {
      canvas.drawLine(
        Offset(w * 0.25, jarTopY + dy),
        Offset(w * 0.75, jarTopY + dy + 2),
        threadPaint,
      );
    }

    // Vintage brass collar wire loop around the jar neck
    final collarRect = Rect.fromLTWH(w * 0.215, jarTopY + 1, w * 0.57, 4.5);
    canvas.drawRRect(
      RRect.fromRectAndRadius(collarRect, const Radius.circular(3)),
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF8A6220), Color(0xFFF3D48B), Color(0xFF7D5615)],
        ).createShader(collarRect),
    );
  }

  void _paintCorkStopper(Canvas canvas, double w, double h, double jarTopY) {
    canvas.save();
    final liftY = -36.0 * lidOpenProgress;
    final liftX = 26.0 * lidOpenProgress;
    final tiltAngle = 0.44 * lidOpenProgress;
    final corkCenter = Offset(w * 0.5, jarTopY - 22);
    canvas.translate(corkCenter.dx + liftX, corkCenter.dy + liftY);
    canvas.rotate(tiltAngle);
    canvas.translate(-corkCenter.dx, -corkCenter.dy);

    // Tapered trapezoid cork silhouette
    final corkPath = Path()
      ..moveTo(w * 0.26, corkCenter.dy - 14)
      ..lineTo(w * 0.74, corkCenter.dy - 14)
      ..lineTo(w * 0.71, corkCenter.dy + 15)
      ..lineTo(w * 0.29, corkCenter.dy + 15)
      ..close();

    final corkBounds = corkPath.getBounds();
    canvas.drawPath(
      corkPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: isDark
              ? const [Color(0xFF6B4C30), Color(0xFFA67B51), Color(0xFF5A3F25)]
              : const [Color(0xFFA87C4F), Color(0xFFE0BA89), Color(0xFF9C7044)],
        ).createShader(corkBounds),
    );

    // Top bevel highlight
    canvas.drawLine(
      Offset(w * 0.27, corkCenter.dy - 13),
      Offset(w * 0.73, corkCenter.dy - 13),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.35)
        ..strokeWidth = 1.6,
    );

    // Subtle organic cork pores
    final porePaint = Paint()
      ..color = const Color(0xFF3E2610).withValues(alpha: 0.24);
    for (var i = 0; i < 14; i++) {
      final px = w * (0.31 + ((i * 37) % 38) / 100.0);
      final py = corkCenter.dy - 9 + ((i * 19) % 18);
      canvas.drawCircle(Offset(px, py), 1.1, porePaint);
    }

    canvas.drawPath(
      corkPath,
      Paint()
        ..color = isDark ? const Color(0xFF3E2A17) : const Color(0xFF7B5630)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    // Engraved serif title on the cork
    final textPainter = TextPainter(
      text: TextSpan(
        text: jarTitle.toUpperCase(),
        style: TextStyle(
          fontFamily: 'serif',
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.2,
          color: isDark ? const Color(0xFFFFE8CC) : const Color(0xFF3E210A),
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: w * 0.40);
    textPainter.paint(
      canvas,
      Offset(
        corkCenter.dx - textPainter.width / 2,
        corkCenter.dy - textPainter.height / 2,
      ),
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant GratitudeJarPainter oldDelegate) =>
      oldDelegate.notes.length != notes.length ||
      oldDelegate.isDark != isDark ||
      oldDelegate.lidOpenProgress != lidOpenProgress ||
      oldDelegate.ambientPhase != ambientPhase ||
      oldDelegate.shakeProgress != shakeProgress ||
      oldDelegate.shakeSeed != shakeSeed ||
      oldDelegate.jarTitle != jarTitle;
}
