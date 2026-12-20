import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme_engine/sanctuary_theme_id.dart';
import '../../domain/entities/gratitude_note.dart';
import '../../services/gratitude/gratitude_milestone.dart';

/// Theme-distinct optical vessel & gratitude slip painter supporting all 5
/// Personal Sanctuaries + Classic:
/// - Storybook: Warm star-lit mason jar with cork stopper & golden scrolls
/// - Typewriter: Amber apothecary inkwell bottle with engraved brass cap & aged slips
/// - Ethereal Glass: Iridescent twilight crystal dome with violet origami slips
/// - Jade Serenity: Song-dynasty celadon jade vessel with wood finial & Xuan slips
/// - My World / Classic: Custom accent or classic optical glass vessel
class GratitudeJarPainter extends CustomPainter {
  const GratitudeJarPainter({
    required this.notes,
    required this.isDark,
    this.maxNotes = 200,
    this.lidOpenProgress = 0.0,
    this.ambientPhase = 0.0,
    this.shakeProgress = 0.0,
    this.shakeSeed = 1,
    this.jarTitle = 'GRATITUDE JAR',
    this.engravedName,
    this.vineGrowthProgress = 1.0,
    this.crystalHighlightProgress = 0.0,
    this.sanctuaryId = SanctuaryThemeId.classic,
    this.droppingProgress,
    this.droppingColorCode,
    this.accentOverride,
  });

  final List<GratitudeNote> notes;
  final bool isDark;
  final int maxNotes;
  final double lidOpenProgress;
  final double ambientPhase;
  final double shakeProgress;
  final int shakeSeed;
  final String jarTitle;
  final String? engravedName;
  final double vineGrowthProgress;
  final double crystalHighlightProgress;
  final SanctuaryThemeId sanctuaryId;
  final double? droppingProgress;
  final int? droppingColorCode;
  final Color? accentOverride;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final jarTopY = h * 0.22;
    final jarBottomY = h * 0.91;
    final cornerRadius = w * 0.14;
    final fillFraction =
        GratitudeMilestone.computeFillFraction(notes.length, maxNotes);
    final stage = GratitudeMilestone.stageFor(notes.length, maxNotes);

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

    // 2. Theme-specific internal aura radiating softly behind the vessel
    final glowIntensity = (0.14 + (notes.length.clamp(0, 30) / 30.0) * 0.18) *
        (0.88 + 0.12 * math.sin(ambientPhase * math.pi * 2));
    final auraColor = switch (sanctuaryId) {
      SanctuaryThemeId.etherealGlass => const Color(0xFF9F7AEA),
      SanctuaryThemeId.jadeSerenity => const Color(0xFF48A98C),
      SanctuaryThemeId.typewriter => const Color(0xFFD99B43),
      SanctuaryThemeId.myWorld => accentOverride ?? const Color(0xFF8B5CF6),
      _ => const Color(0xFFF6C667),
    };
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
            auraColor.withValues(alpha: glowIntensity),
            auraColor.withValues(alpha: glowIntensity * 0.35),
            Colors.transparent,
          ],
        ).createShader(auraRect),
    );

    // Build reusable outer glass/porcelain silhouette path
    final jarPath = _buildJarPath(w, h, jarTopY, jarBottomY, cornerRadius);

    // 3. Theme-distinct back vessel interior tint
    final backColors = switch (sanctuaryId) {
      SanctuaryThemeId.typewriter => isDark
          ? [
              const Color(0xFF6B4423).withValues(alpha: 0.34),
              const Color(0xFF2B1C10).withValues(alpha: 0.24),
              const Color(0xFF2B1C10).withValues(alpha: 0.22),
              const Color(0xFF7A4E28).withValues(alpha: 0.36),
            ]
          : [
              const Color(0xFFD7B284).withValues(alpha: 0.48),
              const Color(0xFFF3E2C5).withValues(alpha: 0.26),
              const Color(0xFFF3E2C5).withValues(alpha: 0.24),
              const Color(0xFFCBA16E).withValues(alpha: 0.50),
            ],
      SanctuaryThemeId.etherealGlass => isDark
          ? [
              const Color(0xFF6D5BD0).withValues(alpha: 0.34),
              const Color(0xFF221E48).withValues(alpha: 0.20),
              const Color(0xFF221E48).withValues(alpha: 0.18),
              const Color(0xFF8B6DE8).withValues(alpha: 0.36),
            ]
          : [
              const Color(0xFFD8D0FA).withValues(alpha: 0.52),
              const Color(0xFFF8F6FF).withValues(alpha: 0.25),
              const Color(0xFFF8F6FF).withValues(alpha: 0.22),
              const Color(0xFFC7DCF8).withValues(alpha: 0.54),
            ],
      SanctuaryThemeId.jadeSerenity => isDark
          ? [
              const Color(0xFF2E6857).withValues(alpha: 0.44),
              const Color(0xFF16342A).withValues(alpha: 0.26),
              const Color(0xFF16342A).withValues(alpha: 0.24),
              const Color(0xFF3E836E).withValues(alpha: 0.46),
            ]
          : [
              const Color(0xFFA7D4C2).withValues(alpha: 0.54),
              const Color(0xFFEAF6F1).withValues(alpha: 0.28),
              const Color(0xFFEAF6F1).withValues(alpha: 0.26),
              const Color(0xFF9ACBB8).withValues(alpha: 0.56),
            ],
      _ => isDark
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
    };
    final backGlassPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: backColors,
        stops: const [0.0, 0.22, 0.78, 1.0],
      ).createShader(Rect.fromLTWH(0, jarTopY, w, jarBottomY - jarTopY));
    canvas.drawPath(jarPath, backGlassPaint);

    // 4. Clipped interior contents: thick bottom meniscus + settled slips +
    //    active falling slip passing behind the front glass rim + fireflies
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

    // Draw gravity-settled rolled slips scaled faithfully to fillFraction
    _paintSettledScrolls(canvas, w, h, jarTopY, jarBottomY, fillFraction);

    // Falling slip passing smoothly behind the vessel rim & settling onto pile
    if (droppingProgress != null && droppingProgress! >= 0.34) {
      final dropT = ((droppingProgress! - 0.34) / 0.56).clamp(0.0, 1.0);
      final easeT = Curves.bounceOut.transform(dropT);
      final usableDepth = (jarBottomY - jarTopY - 40.0);
      final fillTopY = jarBottomY - 22.0 - (usableDepth * fillFraction);
      final targetY = fillTopY.clamp(jarTopY + 38.0, jarBottomY - 22.0);
      final slipY = (jarTopY - 12.0) + (targetY - (jarTopY - 12.0)) * easeT;
      final slipX = w * 0.5 + math.sin(dropT * math.pi * 2) * 8.0 * (1.0 - dropT);
      _drawRolledScroll(
        canvas: canvas,
        center: Offset(slipX, slipY),
        width: 44.0,
        height: 15.0,
        angle: (1.0 - dropT) * 0.32,
        baseColor: Color(droppingColorCode ?? 0xFFE5A93C),
      );
    }

    // Draw softly glowing drifting fireflies / motes inside the vessel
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

    // 5b. 25%+ Milestone: Golden filigree lattice hugging outer vessel walls
    //     while leaving the center window & rolled notes unobstructed.
    if (stage.hasLattice) {
      _paintGoldenLattice(canvas, jarPath, w, h, jarTopY, jarBottomY);
    }

    // 5c. 50%+ Milestone: Engraved golden name plaque (or clean blank plaque
    //     when no permitted display name is available).
    if (stage.hasEngravedPlaque) {
      _paintEngravedPlaque(canvas, w, h, jarTopY, jarBottomY);
    }

    // 6. Threaded glass neck & vintage brass wire collar
    _paintJarNeckAndCollar(canvas, w, h, jarTopY);

    // 7. Lid: < 50% sculpted cork stopper; >= 50% hinged arched golden lid +
    //    faceted crystal finial (hinges open cleanly before each drop).
    if (stage.hasArchedLidAndCrystal) {
      _paintArchedGoldenLidAndCrystal(canvas, w, h, jarTopY);
    } else {
      _paintCorkStopper(canvas, w, h, jarTopY);
    }

    // 8. 75%+ Milestone (FINAL): Two fine gold vines rising from the side
    //    edges of the lattice up to the shoulders, each finishing in three
    //    theme-specific translucent leaves framing the crystal (leaving center,
    //    plaque, and opening unobstructed).
    if (stage.hasVinesAndLeaves) {
      _paint75VinesAndLeaves(canvas, w, h, jarTopY, jarBottomY);
    }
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
    double fillFraction,
  ) {
    final visibleCount = math.min(notes.length, 48);
    if (visibleCount == 0) return;

    // Scale pile height proportionally to verified fillFraction so at 75%
    // the vessel visually appears three-quarters full of scrolls.
    const perRow = 4;
    const scrollW = 42.0;
    const scrollH = 14.5;
    final shakeEnergy = math.sin(shakeProgress * math.pi);
    final usableHeight = (jarBottomY - jarTopY - 46.0);
    final targetPileHeight = math.max(
      18.0,
      usableHeight * fillFraction,
    );
    final totalRows = math.max(1, (visibleCount / perRow).ceil());
    final rowStep = totalRows <= 1
        ? 16.0
        : (targetPileHeight / (totalRows - 1)).clamp(9.0, 20.0);

    for (var i = 0; i < visibleCount; i++) {
      final note = notes[i];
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
          (jarBottomY - 22.0 - row * rowStep + jitterY).clamp(
        jarTopY + 38.0,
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

  /// 25%+ Milestone: Fine golden diagonal filigree lattice wrapping the vessel
  /// body while keeping scrolled notes crisp and visible through the diamond openings.
  void _paintGoldenLattice(
    Canvas canvas,
    Path jarPath,
    double w,
    double h,
    double jarTopY,
    double jarBottomY,
  ) {
    canvas.save();
    canvas.clipPath(jarPath);

    final latticeTop = h * 0.44;
    final latticeBottom = jarBottomY - 6;
    final goldBase = switch (sanctuaryId) {
      SanctuaryThemeId.typewriter => const Color(0xFFB5863C),
      SanctuaryThemeId.etherealGlass => const Color(0xFFE0C896),
      SanctuaryThemeId.jadeSerenity => const Color(0xFFD5B66E),
      SanctuaryThemeId.myWorld =>
        Color.lerp(const Color(0xFFD4AF37), accentOverride ?? const Color(0xFFD4AF37), 0.22)!,
      _ => const Color(0xFFD4AF37),
    };

    final latticePaint = Paint()
      ..color = goldBase.withValues(alpha: isDark ? 0.58 : 0.68)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.65;

    final latticeHi = Paint()
      ..color = const Color(0xFFFFF1C1).withValues(alpha: isDark ? 0.35 : 0.48)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7;

    // Horizontal gilded framing bands at top & bottom of the lattice girdle
    for (final y in [latticeTop, latticeBottom]) {
      canvas.drawLine(Offset(w * 0.08, y), Offset(w * 0.92, y), latticePaint);
      canvas.drawLine(Offset(w * 0.08, y - 1.2), Offset(w * 0.92, y - 1.2), latticeHi);
    }

    // Criss-crossing diamond mesh spanning lower 55% of the vessel
    const step = 28.0;
    final heightSpan = latticeBottom - latticeTop;
    for (var x = -heightSpan; x < w + heightSpan; x += step) {
      canvas.drawLine(
        Offset(x, latticeTop),
        Offset(x + heightSpan * 0.78, latticeBottom),
        latticePaint,
      );
      canvas.drawLine(
        Offset(x + heightSpan * 0.78, latticeTop),
        Offset(x, latticeBottom),
        latticePaint,
      );
    }

    // Subtle gilt pearls at outer lattice shoulder intersections
    final pearlPaint = Paint()..color = const Color(0xFFF7DF9C);
    for (var x = w * 0.14; x <= w * 0.86; x += step) {
      canvas.drawCircle(Offset(x, latticeTop), 2.1, pearlPaint);
    }

    canvas.restore();
  }

  /// 50%+ Milestone: Engraved gold plaque centered cleanly below the jar neck;
  /// renders a gleaming blank plaque whenever no permitted display name is set.
  void _paintEngravedPlaque(
    Canvas canvas,
    double w,
    double h,
    double jarTopY,
    double jarBottomY,
  ) {
    final plaqueCenter = Offset(w * 0.5, h * 0.375);
    final plaqueRect = Rect.fromCenter(
      center: plaqueCenter,
      width: w * 0.46,
      height: 24,
    );
    final plaqueRRect = RRect.fromRectAndRadius(
      plaqueRect,
      const Radius.circular(11),
    );

    // Drop shadow behind plaque
    canvas.drawRRect(
      plaqueRRect.shift(const Offset(0, 2)),
      Paint()
        ..color = Colors.black.withValues(alpha: isDark ? 0.35 : 0.16)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );

    // Brushed gold metallic fill
    canvas.drawRRect(
      plaqueRRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFFDF0C4),
            Color(0xFFD6AE4B),
            Color(0xFF9C7221),
          ],
        ).createShader(plaqueRect),
    );

    // Fine inner engraved rim
    canvas.drawRRect(
      RRect.fromRectAndRadius(plaqueRect.deflate(2.2), const Radius.circular(9)),
      Paint()
        ..color = const Color(0xFF6B4B12).withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9,
    );

    final sanitized = GratitudeMilestone.sanitizeEngravingName(engravedName);
    if (sanitized != null) {
      final tp = TextPainter(
        text: TextSpan(
          text: sanitized,
          style: const TextStyle(
            fontFamily: 'serif',
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
            color: Color(0xFF3E2608),
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: plaqueRect.width - 14);
      tp.paint(
        canvas,
        Offset(
          plaqueCenter.dx - tp.width / 2,
          plaqueCenter.dy - tp.height / 2,
        ),
      );
    }
  }

  /// 50%+ Milestone: Hinged arched golden dome lid crowned with a faceted
  /// translucent crystal finial. Hinges cleanly open around the right brass
  /// clasp before each note drop and closes once the slip clears the rim.
  void _paintArchedGoldenLidAndCrystal(
    Canvas canvas,
    double w,
    double h,
    double jarTopY,
  ) {
    final hingePivot = Offset(w * 0.76, jarTopY - 12);

    // Brass hinge knuckle on right collar rim
    canvas.drawCircle(
      hingePivot,
      4.5,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFFFFF0BE), Color(0xFF9B6E1F)],
        ).createShader(Rect.fromCircle(center: hingePivot, radius: 5)),
    );

    canvas.save();
    canvas.translate(hingePivot.dx, hingePivot.dy);
    // Hinge lid smoothly open up to ~74 degrees counterclockwise around right pivot
    canvas.rotate(1.28 * lidOpenProgress);
    canvas.translate(-hingePivot.dx, -hingePivot.dy);

    final rimY = jarTopY - 11;
    final lidLeft = w * 0.24;
    final lidRight = w * 0.76;

    // Arched golden dome path
    final archPath = Path()
      ..moveTo(lidLeft, rimY)
      ..cubicTo(
        w * 0.27,
        rimY - 24,
        w * 0.73,
        rimY - 24,
        lidRight,
        rimY,
      )
      ..close();

    final archBounds = archPath.getBounds();
    canvas.drawPath(
      archPath,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            Color(0xFF8C621B),
            Color(0xFFF3D487),
            Color(0xFFE2B857),
            Color(0xFF7B5314),
          ],
          stops: [0.0, 0.36, 0.68, 1.0],
        ).createShader(archBounds),
    );
    canvas.drawPath(
      archPath,
      Paint()
        ..color = const Color(0xFF5D3D0D).withValues(alpha: 0.65)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    // Molded lid rim band
    final rimBand = RRect.fromRectAndRadius(
      Rect.fromLTWH(lidLeft - 2, rimY - 3, lidRight - lidLeft + 4, 6.5),
      const Radius.circular(3.5),
    );
    canvas.drawRRect(
      rimBand,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF966B1F), Color(0xFFFFE7A6), Color(0xFF845A16)],
        ).createShader(rimBand.outerRect),
    );

    // Faceted crystal finial perched atop the arched golden crown
    final crystalCenter = Offset(w * 0.5, rimY - 28);
    final crystalPath = Path()
      ..moveTo(crystalCenter.dx, crystalCenter.dy - 14)
      ..lineTo(crystalCenter.dx + 11, crystalCenter.dy - 1)
      ..lineTo(crystalCenter.dx + 7, crystalCenter.dy + 11)
      ..lineTo(crystalCenter.dx - 7, crystalCenter.dy + 11)
      ..lineTo(crystalCenter.dx - 11, crystalCenter.dy - 1)
      ..close();

    final crystalPalette = switch (sanctuaryId) {
      SanctuaryThemeId.etherealGlass => const [
          Color(0xFFF3E8FF),
          Color(0xFFA78BFA),
          Color(0xFF6D28D9),
        ],
      SanctuaryThemeId.jadeSerenity => const [
          Color(0xFFECFDF5),
          Color(0xFF6EE7B7),
          Color(0xFF0F766E),
        ],
      SanctuaryThemeId.typewriter => const [
          Color(0xFFFFFBEB),
          Color(0xFFF59E0B),
          Color(0xFF92400E),
        ],
      SanctuaryThemeId.myWorld => [
          Colors.white,
          Color.lerp(accentOverride ?? const Color(0xFF8B5CF6), Colors.white, 0.35)!,
          accentOverride ?? const Color(0xFF6D28D9),
        ],
      _ => const [
          Color(0xFFFFFFFF),
          Color(0xFFE0F2FE),
          Color(0xFF7DD3FC),
        ],
    };

    canvas.drawPath(
      crystalPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: crystalPalette,
        ).createShader(crystalPath.getBounds()),
    );

    // Internal crystal facet lines
    final facetPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.72)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawLine(
      Offset(crystalCenter.dx, crystalCenter.dy - 14),
      Offset(crystalCenter.dx - 3, crystalCenter.dy + 11),
      facetPaint,
    );
    canvas.drawLine(
      Offset(crystalCenter.dx - 11, crystalCenter.dy - 1),
      Offset(crystalCenter.dx + 11, crystalCenter.dy - 1),
      facetPaint,
    );
    canvas.drawPath(
      crystalPath,
      Paint()
        ..color = const Color(0xFFD4AF37).withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3,
    );

    // One-time soft highlight sweep across the crystal during the 700ms 75% flourish
    if (crystalHighlightProgress > 0.0 && crystalHighlightProgress < 1.0) {
      final sheenAlpha = math.sin(crystalHighlightProgress * math.pi).clamp(0.0, 1.0);
      final sweepX = crystalCenter.dx - 16 + crystalHighlightProgress * 32;
      canvas.save();
      canvas.clipPath(crystalPath);
      canvas.drawLine(
        Offset(sweepX - 6, crystalCenter.dy - 18),
        Offset(sweepX + 6, crystalCenter.dy + 18),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.85 * sheenAlpha)
          ..strokeWidth = 7.0
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
      canvas.restore();
    }

    canvas.restore();
  }

  /// 75%+ Milestone (FINAL DESIGN):
  /// - Grows two symmetrical fine gold vines from the left & right side edges
  ///   of the 25% lattice up along the outer shoulders toward the crystal.
  /// - Finishes each vine with THREE translucent theme-matched leaves framing
  ///   the crystal while leaving the center, engraved plaque, and lid opening
  ///   completely unobstructed.
  void _paint75VinesAndLeaves(
    Canvas canvas,
    double w,
    double h,
    double jarTopY,
    double jarBottomY,
  ) {
    final t = vineGrowthProgress.clamp(0.0, 1.0);
    if (t <= 0.0) return;

    final vineStartY = h * 0.44;
    final leftVine = Path()
      ..moveTo(w * 0.11, vineStartY)
      ..cubicTo(
        w * 0.06,
        h * 0.34,
        w * 0.11,
        jarTopY + 4,
        w * 0.25,
        jarTopY - 12,
      )
      ..quadraticBezierTo(w * 0.33, jarTopY - 26, w * 0.39, jarTopY - 30);

    final rightVine = Path()
      ..moveTo(w * 0.89, vineStartY)
      ..cubicTo(
        w * 0.94,
        h * 0.34,
        w * 0.89,
        jarTopY + 4,
        w * 0.75,
        jarTopY - 12,
      )
      ..quadraticBezierTo(w * 0.67, jarTopY - 26, w * 0.61, jarTopY - 30);

    final vinePaint = Paint()
      ..color = const Color(0xFFD9B24C)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;

    final vineHi = Paint()
      ..color = const Color(0xFFFFF3C7).withValues(alpha: 0.72)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..strokeCap = StrokeCap.round;

    for (final fullPath in [leftVine, rightVine]) {
      for (final metric in fullPath.computeMetrics()) {
        final partial = metric.extractPath(0.0, metric.length * t);
        canvas.drawPath(partial, vinePaint);
        canvas.drawPath(partial, vineHi);
      }
    }

    // Bloom the three translucent leaves at the top of each vine framing the crystal
    final leafScale = ((t - 0.55) / 0.45).clamp(0.0, 1.0);
    if (leafScale <= 0.0) return;

    final leftLeaves = <(Offset, double, double)>[
      (Offset(w * 0.33, jarTopY - 22), -0.95, 13.0),
      (Offset(w * 0.37, jarTopY - 30), -0.50, 14.5),
      (Offset(w * 0.31, jarTopY - 33), -1.35, 12.0),
    ];
    final rightLeaves = <(Offset, double, double)>[
      (Offset(w * 0.67, jarTopY - 22), 0.95, 13.0),
      (Offset(w * 0.63, jarTopY - 30), 0.50, 14.5),
      (Offset(w * 0.69, jarTopY - 33), 1.35, 12.0),
    ];

    for (final leaf in [...leftLeaves, ...rightLeaves]) {
      _paintThemeMilestoneLeaf(
        canvas: canvas,
        anchor: leaf.$1,
        angle: leaf.$2,
        length: leaf.$3 * leafScale,
      );
    }
  }

  /// Renders a single translucent leaf in the exact approved material for each theme:
  /// - Storybook: watercolor wash with soft feathered edge
  /// - Typewriter: embossed brass outline with translucent enamel fill
  /// - Ethereal Glass: refracted violet/ice glass with crisp specular highlight
  /// - Jade Serenity: carved pale jade with delicate central vein
  /// - My World: palette-aware translucent insert derived from user's accent
  /// - Classic: clean minimal outline with sheer tint
  void _paintThemeMilestoneLeaf({
    required Canvas canvas,
    required Offset anchor,
    required double angle,
    required double length,
  }) {
    canvas.save();
    canvas.translate(anchor.dx, anchor.dy);
    canvas.rotate(angle);

    final halfW = length * 0.38;
    final leafPath = Path()
      ..moveTo(0, 0)
      ..quadraticBezierTo(-halfW, -length * 0.45, 0, -length)
      ..quadraticBezierTo(halfW, -length * 0.45, 0, 0)
      ..close();

    switch (sanctuaryId) {
      case SanctuaryThemeId.storybook:
        // Translucent watercolor leaf with soft bleed
        canvas.drawPath(
          leafPath,
          Paint()
            ..color = const Color(0xFF7CB686).withValues(alpha: 0.46)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.4),
        );
        canvas.drawPath(
          leafPath,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              colors: [
                const Color(0xFF5D9A6B).withValues(alpha: 0.65),
                const Color(0xFFCAE3A8).withValues(alpha: 0.55),
              ],
            ).createShader(leafPath.getBounds()),
        );
        canvas.drawPath(
          leafPath,
          Paint()
            ..color = const Color(0xFF5D8A5E).withValues(alpha: 0.55)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.8,
        );

      case SanctuaryThemeId.typewriter:
        // Embossed antique brass rim + translucent warm enamel insert
        canvas.drawPath(
          leafPath,
          Paint()..color = const Color(0xFF3E7B62).withValues(alpha: 0.48),
        );
        canvas.drawPath(
          leafPath,
          Paint()
            ..color = const Color(0xFFC89B4B)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6,
        );
        canvas.drawLine(
          Offset.zero,
          Offset(0, -length * 0.8),
          Paint()
            ..color = const Color(0xFFF3D58D).withValues(alpha: 0.75)
            ..strokeWidth = 0.8,
        );

      case SanctuaryThemeId.etherealGlass:
        // Refracted twilight glass leaf with specular edge highlight
        canvas.drawPath(
          leafPath,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.bottomLeft,
              end: Alignment.topRight,
              colors: [
                const Color(0xFFA78BFA).withValues(alpha: 0.44),
                const Color(0xFF93C5FD).withValues(alpha: 0.36),
                Colors.white.withValues(alpha: 0.55),
              ],
            ).createShader(leafPath.getBounds()),
        );
        canvas.drawPath(
          leafPath,
          Paint()
            ..color = Colors.white.withValues(alpha: 0.85)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.1,
        );

      case SanctuaryThemeId.jadeSerenity:
        // Carved pale celadon jade leaf with delicate inner vein
        canvas.drawPath(
          leafPath,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              colors: [
                const Color(0xFF68B69B).withValues(alpha: 0.62),
                const Color(0xFFD5F3E6).withValues(alpha: 0.72),
              ],
            ).createShader(leafPath.getBounds()),
        );
        canvas.drawLine(
          Offset.zero,
          Offset(0, -length * 0.78),
          Paint()
            ..color = const Color(0xFF2D6A56).withValues(alpha: 0.55)
            ..strokeWidth = 0.85,
        );
        canvas.drawPath(
          leafPath,
          Paint()
            ..color = const Color(0xFF3E8C72).withValues(alpha: 0.72)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.0,
        );

      case SanctuaryThemeId.myWorld:
        // Palette-aware translucent insert derived from user's chosen accent
        final base = accentOverride ?? const Color(0xFF8B5CF6);
        canvas.drawPath(
          leafPath,
          Paint()..color = base.withValues(alpha: 0.36),
        );
        canvas.drawPath(
          leafPath,
          Paint()
            ..color = Color.lerp(base, const Color(0xFFD4AF37), 0.5)!
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2,
        );

      case SanctuaryThemeId.classic:
        // Clean outlines with minimal translucent gold tint
        canvas.drawPath(
          leafPath,
          Paint()..color = const Color(0xFFEBD28B).withValues(alpha: 0.22),
        );
        canvas.drawPath(
          leafPath,
          Paint()
            ..color = const Color(0xFFB88928)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.3,
        );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant GratitudeJarPainter oldDelegate) =>
      oldDelegate.notes.length != notes.length ||
      oldDelegate.maxNotes != maxNotes ||
      oldDelegate.isDark != isDark ||
      oldDelegate.lidOpenProgress != lidOpenProgress ||
      oldDelegate.ambientPhase != ambientPhase ||
      oldDelegate.shakeProgress != shakeProgress ||
      oldDelegate.shakeSeed != shakeSeed ||
      oldDelegate.jarTitle != jarTitle ||
      oldDelegate.engravedName != engravedName ||
      oldDelegate.vineGrowthProgress != vineGrowthProgress ||
      oldDelegate.crystalHighlightProgress != crystalHighlightProgress ||
      oldDelegate.sanctuaryId != sanctuaryId ||
      oldDelegate.droppingProgress != droppingProgress ||
      oldDelegate.droppingColorCode != droppingColorCode ||
      oldDelegate.accentOverride != accentOverride;
}
