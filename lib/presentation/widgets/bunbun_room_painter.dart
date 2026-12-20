import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme_engine/sanctuary_theme_id.dart';
import '../../domain/entities/study_buddy_session.dart';

/// Layered, theme-adapted BunBun Study Buddy room & character painter.
///
/// Renders independent background, window, furniture, lighting, desk items,
/// character body, cap, floppy ears, facial expressions, and break/celebration
/// props for all 6 themes (Storybook, Typewriter, Ethereal Glass, Jade Serenity,
/// My World, Classic) — never shipping a static phone screenshot.
class BunBunRoomPainter extends CustomPainter {
  const BunBunRoomPainter({
    required this.state,
    required this.sanctuaryId,
    required this.isDark,
    this.breakActivity,
    this.showHighFivePaw = false,
    this.highFiveTapped = false,
    this.animPhase = 0.0,
    this.reducedMotion = false,
    this.accentOverride,
  });

  final StudyBuddyState state;
  final SanctuaryThemeId sanctuaryId;
  final bool isDark;
  final BunBunBreakActivity? breakActivity;
  final bool showHighFivePaw;
  final bool highFiveTapped;
  final double animPhase;
  final bool reducedMotion;
  final Color? accentOverride;

  Color get _capColor => switch (sanctuaryId) {
        SanctuaryThemeId.storybook => const Color(0xFF8B9D62),
        SanctuaryThemeId.typewriter => const Color(0xFFA67C45),
        SanctuaryThemeId.etherealGlass => const Color(0xFF8B7AE0),
        SanctuaryThemeId.jadeSerenity => const Color(0xFF5D9E85),
        SanctuaryThemeId.myWorld => accentOverride ?? const Color(0xFF8B5CF6),
        SanctuaryThemeId.classic => const Color(0xFF879A61),
      };

  Color get _wallTop => switch (sanctuaryId) {
        SanctuaryThemeId.storybook =>
          isDark ? const Color(0xFF2B241D) : const Color(0xFFF3E7CE),
        SanctuaryThemeId.typewriter =>
          isDark ? const Color(0xFF21170F) : const Color(0xFFE7D3B3),
        SanctuaryThemeId.etherealGlass =>
          isDark ? const Color(0xFF1A173B) : const Color(0xFFDCD8F8),
        SanctuaryThemeId.jadeSerenity =>
          isDark ? const Color(0xFF162923) : const Color(0xFFE3F0E8),
        SanctuaryThemeId.myWorld => isDark
            ? const Color(0xFF1F1D2E)
            : Color.lerp(
                const Color(0xFFF3ECFC),
                accentOverride ?? const Color(0xFF8B5CF6),
                0.14,
              )!,
        SanctuaryThemeId.classic =>
          isDark ? const Color(0xFF22252A) : const Color(0xFFF5F1E6),
      };

  Color get _wallBottom => switch (sanctuaryId) {
        SanctuaryThemeId.storybook =>
          isDark ? const Color(0xFF3E3024) : const Color(0xFFE6CFA8),
        SanctuaryThemeId.typewriter =>
          isDark ? const Color(0xFF352416) : const Color(0xFFD3B48A),
        SanctuaryThemeId.etherealGlass =>
          isDark ? const Color(0xFF2E2763) : const Color(0xFFECE9FE),
        SanctuaryThemeId.jadeSerenity =>
          isDark ? const Color(0xFF234036) : const Color(0xFFCDE3D6),
        SanctuaryThemeId.myWorld => isDark
            ? const Color(0xFF2E2942)
            : const Color(0xFFFBF7FF),
        SanctuaryThemeId.classic =>
          isDark ? const Color(0xFF2E3238) : const Color(0xFFEBE4D4),
      };

  Color get _woodColor => switch (sanctuaryId) {
        SanctuaryThemeId.typewriter => const Color(0xFF6B4226),
        SanctuaryThemeId.etherealGlass => const Color(0xFF6B65A3),
        SanctuaryThemeId.jadeSerenity => const Color(0xFF6A5D4D),
        SanctuaryThemeId.myWorld => const Color(0xFF8B7196),
        _ => const Color(0xFFA97C50),
      };

  Color get _outline => const Color(0xFF5A3E2B);
  Color get _fur => const Color(0xFFFFF6E8);
  Color get _blush => const Color(0xFFF7B3AA);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final breath = reducedMotion ? 0.0 : math.sin(animPhase * math.pi * 2);

    // 1. Background wall + floor
    _paintRoomBackdrop(canvas, w, h);

    // 2. High-Five close-up celebration mode (strictly > 30m before tap)
    if (state == StudyBuddyState.completed && showHighFivePaw && !highFiveTapped) {
      _paintCelebrationRays(canvas, w, h, breath);
      _paintHighFiveCloseUp(canvas, w, h, breath);
      return;
    }

    // 3. Theme-distinct window, shelf, lamp & room props
    _paintWindowAndDecor(canvas, w, h, breath);

    // 4. Furniture & BunBun pose by state
    switch (state) {
      case StudyBuddyState.sleeping:
        _paintCozyBed(canvas, w, h);
        _paintBunBunSleeping(canvas, Offset(w * 0.50, h * 0.63), w * 0.24, breath);
      case StudyBuddyState.awake:
        _paintCozyBed(canvas, w, h);
        _paintBunBunAwake(canvas, Offset(w * 0.50, h * 0.59), w * 0.23, breath);
      case StudyBuddyState.choosing:
      case StudyBuddyState.running:
      case StudyBuddyState.paused:
        _paintStudyDesk(canvas, w, h, breath);
        _paintBunBunAtDesk(
          canvas,
          Offset(w * 0.50, h * 0.56),
          w * 0.23,
          focused: state == StudyBuddyState.running,
          paused: state == StudyBuddyState.paused,
          breath: breath,
        );
      case StudyBuddyState.completed:
      case StudyBuddyState.cancelled:
        _paintCelebrationRays(canvas, w, h, breath);
        _paintBunBunStarCelebration(
          canvas,
          Offset(w * 0.50, h * 0.62),
          w * 0.25,
          isCancelled: state == StudyBuddyState.cancelled,
          isHighFiveDone: highFiveTapped,
          breath: breath,
        );
      case StudyBuddyState.breakTime:
        _paintBeanbagCorner(canvas, w, h);
        _paintBunBunBreak(
          canvas,
          Offset(w * 0.50, h * 0.61),
          w * 0.23,
          breakActivity ?? BunBunBreakActivity.teaTime,
          breath,
        );
    }
  }

  void _paintRoomBackdrop(Canvas canvas, double w, double h) {
    final wallRect = Rect.fromLTWH(0, 0, w, h);
    canvas.drawRect(
      wallRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_wallTop, _wallBottom],
        ).createShader(wallRect),
    );

    // Subtle floor baseboard
    final floorY = h * 0.78;
    canvas.drawRect(
      Rect.fromLTWH(0, floorY, w, h - floorY),
      Paint()..color = _woodColor.withValues(alpha: isDark ? 0.32 : 0.24),
    );
    canvas.drawLine(
      Offset(0, floorY),
      Offset(w, floorY),
      Paint()
        ..color = _outline.withValues(alpha: 0.24)
        ..strokeWidth = 1.6,
    );
  }

  void _paintWindowAndDecor(Canvas canvas, double w, double h, double breath) {
    // Left arched / round window per theme
    final winRect = Rect.fromLTWH(w * 0.08, h * 0.09, w * 0.34, h * 0.36);
    final skyColors = switch (sanctuaryId) {
      SanctuaryThemeId.etherealGlass => const [Color(0xFF312E81), Color(0xFFC4B5FD)],
      SanctuaryThemeId.typewriter => const [Color(0xFF451A03), Color(0xFFD97706)],
      SanctuaryThemeId.jadeSerenity => const [Color(0xFFB6DEC9), Color(0xFFEDF7F1)],
      SanctuaryThemeId.myWorld => [
          (accentOverride ?? const Color(0xFF8B5CF6)).withValues(alpha: 0.45),
          const Color(0xFFFFF1E6),
        ],
      _ => isDark
          ? const [Color(0xFF1E293B), Color(0xFF475569)]
          : const [Color(0xFFCCE7B8), Color(0xFFFFF4C7)],
    };

    final winPath = sanctuaryId == SanctuaryThemeId.jadeSerenity
        ? (Path()..addOval(winRect))
        : (Path()
          ..addRRect(
            RRect.fromRectAndCorners(
              winRect,
              topLeft: Radius.circular(winRect.width * 0.5),
              topRight: Radius.circular(winRect.width * 0.5),
              bottomLeft: const Radius.circular(8),
              bottomRight: const Radius.circular(8),
            ),
          ));

    canvas.drawPath(
      winPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: skyColors,
        ).createShader(winRect),
    );

    // Window mullions
    final framePaint = Paint()
      ..color = _woodColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2;
    canvas.drawPath(winPath, framePaint);
    canvas.drawLine(
      Offset(winRect.center.dx, winRect.top + 4),
      Offset(winRect.center.dx, winRect.bottom),
      framePaint..strokeWidth = 2.0,
    );
    canvas.drawLine(
      Offset(winRect.left + 2, winRect.center.dy),
      Offset(winRect.right - 2, winRect.center.dy),
      framePaint,
    );

    // Right wall bookshelf with mini books
    final shelfY = h * 0.23;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.58, shelfY, w * 0.34, 7),
        const Radius.circular(3),
      ),
      Paint()..color = _woodColor,
    );
    final bookColors = [
      _capColor,
      const Color(0xFFD99B52),
      const Color(0xFF8E9AAF),
      const Color(0xFFC97B63),
    ];
    for (var i = 0; i < bookColors.length; i++) {
      final bx = w * 0.62 + i * 16.0;
      final bh = 22.0 + (i % 2) * 5.0;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(bx, shelfY - bh, 12, bh),
          const Radius.circular(2.5),
        ),
        Paint()..color = bookColors[i],
      );
    }

    // Warm desk / bedside lamp glow on the right
    final lampCenter = Offset(w * 0.82, h * 0.50);
    final glowAlpha = (0.20 + 0.05 * breath).clamp(0.12, 0.30);
    final lampGlowColor = sanctuaryId == SanctuaryThemeId.etherealGlass
        ? const Color(0xFFC4B5FD)
        : const Color(0xFFFFD97D);
    canvas.drawCircle(
      lampCenter,
      w * 0.19,
      Paint()
        ..shader = RadialGradient(
          colors: [
            lampGlowColor.withValues(alpha: glowAlpha),
            Colors.transparent,
          ],
        ).createShader(Rect.fromCircle(center: lampCenter, radius: w * 0.19)),
    );
    // Lamp shade & stem
    final shade = Path()
      ..moveTo(lampCenter.dx - 16, lampCenter.dy + 6)
      ..lineTo(lampCenter.dx - 11, lampCenter.dy - 14)
      ..lineTo(lampCenter.dx + 11, lampCenter.dy - 14)
      ..lineTo(lampCenter.dx + 16, lampCenter.dy + 6)
      ..close();
    canvas.drawPath(
      shade,
      Paint()
        ..color = sanctuaryId == SanctuaryThemeId.typewriter
            ? const Color(0xFF2F6F4E)
            : const Color(0xFFFFF2C6),
    );
    canvas.drawPath(
      shade,
      Paint()
        ..color = _outline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
    canvas.drawLine(
      Offset(lampCenter.dx, lampCenter.dy + 6),
      Offset(lampCenter.dx, lampCenter.dy + 26),
      Paint()
        ..color = _woodColor
        ..strokeWidth = 3.0,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(lampCenter.dx, lampCenter.dy + 27),
        width: 22,
        height: 7,
      ),
      Paint()..color = _woodColor,
    );

    // Potted leafy plant on bottom-left
    final potCenter = Offset(w * 0.14, h * 0.72);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: potCenter, width: 28, height: 22),
        const Radius.circular(5),
      ),
      Paint()..color = const Color(0xFFC68B59),
    );
    for (final dx in const [-9.0, 0.0, 9.0]) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(potCenter.dx + dx, potCenter.dy - 18),
          width: 13,
          height: 20,
        ),
        Paint()..color = _capColor.withValues(alpha: 0.88),
      );
    }
  }

  void _paintCozyBed(Canvas canvas, double w, double h) {
    final bedRect = Rect.fromLTWH(w * 0.18, h * 0.56, w * 0.64, h * 0.25);
    // Headboard
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(bedRect.left, bedRect.top - 14, bedRect.width, 28),
        const Radius.circular(14),
      ),
      Paint()..color = _woodColor,
    );
    // Mattress
    canvas.drawRRect(
      RRect.fromRectAndRadius(bedRect, const Radius.circular(18)),
      Paint()..color = const Color(0xFFFFF8EE),
    );
    // Patchwork quilt blanket
    final quiltRect = Rect.fromLTWH(
      bedRect.left + 4,
      bedRect.top + bedRect.height * 0.34,
      bedRect.width - 8,
      bedRect.height * 0.64,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(quiltRect, const Radius.circular(16)),
      Paint()..color = _capColor.withValues(alpha: 0.85),
    );
    // Quilt stitch lines
    final stitchPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.25)
      ..strokeWidth = 1.4;
    for (var i = 1; i < 4; i++) {
      final x = quiltRect.left + (quiltRect.width / 4) * i;
      canvas.drawLine(
        Offset(x, quiltRect.top + 3),
        Offset(x, quiltRect.bottom - 3),
        stitchPaint,
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(bedRect, const Radius.circular(18)),
      Paint()
        ..color = _outline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
  }

  void _paintStudyDesk(Canvas canvas, double w, double h, double breath) {
    final deskTop = h * 0.67;
    // Wooden desk surface
    final deskRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.10, deskTop, w * 0.80, h * 0.18),
      const Radius.circular(12),
    );
    canvas.drawRRect(
      deskRect,
      Paint()..color = _woodColor.withValues(alpha: 0.92),
    );
    canvas.drawRRect(
      deskRect,
      Paint()
        ..color = _outline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
    // Warm ceramic study mug on left of desk
    final mugCenter = Offset(w * 0.22, deskTop - 6);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: mugCenter, width: 20, height: 22),
        const Radius.circular(5),
      ),
      Paint()..color = const Color(0xFFE6B86A),
    );
    // Tiny steam wisp
    final steamDy = breath * 2.5;
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(mugCenter.dx, mugCenter.dy - 17 + steamDy),
        width: 8,
        height: 10,
      ),
      0.2,
      2.6,
      false,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.65)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
  }

  void _paintBeanbagCorner(Canvas canvas, double w, double h) {
    final bagRect = Rect.fromCenter(
      center: Offset(w * 0.50, h * 0.72),
      width: w * 0.58,
      height: h * 0.26,
    );
    canvas.drawOval(
      bagRect,
      Paint()..color = _capColor.withValues(alpha: 0.78),
    );
    canvas.drawOval(
      bagRect,
      Paint()
        ..color = _outline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
  }

  void _paintCelebrationRays(Canvas canvas, double w, double h, double breath) {
    final center = Offset(w * 0.50, h * 0.54);
    final rayPaint = Paint()
      ..color = const Color(0xFFFFD873).withValues(alpha: 0.24)
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 12; i++) {
      final angle = (i * math.pi / 6) + (reducedMotion ? 0 : breath * 0.04);
      final p1 = center + Offset(math.cos(angle) * 48, math.sin(angle) * 48);
      final p2 = center + Offset(math.cos(angle) * 145, math.sin(angle) * 145);
      canvas.drawLine(p1, p2, rayPaint);
    }
  }

  /// Core adorable floppy-eared BunBun head + cap + rosy cheeks.
  void _paintBunBunHead(
    Canvas canvas,
    Offset center,
    double r, {
    required String eyeStyle, // 'closed', 'happy', 'focused', 'excited', 'calm'
    bool glasses = false,
    double tilt = 0.0,
  }) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(tilt);

    final fill = Paint()..color = _fur;
    final stroke = Paint()
      ..color = _outline
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeJoin = StrokeJoin.round;

    // Left & right floppy lop ears
    final leftEar = Rect.fromCenter(
      center: Offset(-r * 0.92, r * 0.16),
      width: r * 0.56,
      height: r * 1.12,
    );
    final rightEar = Rect.fromCenter(
      center: Offset(r * 0.92, r * 0.16),
      width: r * 0.56,
      height: r * 1.12,
    );
    canvas.save();
    canvas.rotate(0.24);
    canvas.drawOval(leftEar, fill);
    canvas.drawOval(leftEar, stroke);
    canvas.restore();

    canvas.save();
    canvas.rotate(-0.24);
    canvas.drawOval(rightEar, fill);
    canvas.drawOval(rightEar, stroke);
    canvas.restore();

    // Soft round chubby face oval
    final headRect = Rect.fromCenter(
      center: Offset.zero,
      width: r * 1.92,
      height: r * 1.62,
    );
    canvas.drawOval(headRect, fill);
    canvas.drawOval(headRect, stroke);

    // Signature cozy floppy sleeping cap with pom-pom
    final capPath = Path()
      ..moveTo(-r * 0.94, -r * 0.18)
      ..cubicTo(-r * 0.85, -r * 1.25, r * 0.85, -r * 1.25, r * 0.94, -r * 0.18)
      ..quadraticBezierTo(0, -r * 0.42, -r * 0.94, -r * 0.18)
      ..close();
    canvas.drawPath(capPath, Paint()..color = _capColor);
    canvas.drawPath(capPath, stroke);
    // Cap tail & pom-pom
    final pomCenter = Offset(r * 0.96, -r * 0.45);
    canvas.drawCircle(pomCenter, r * 0.20, fill);
    canvas.drawCircle(pomCenter, r * 0.20, stroke);

    // Rosy cheeks
    final blushPaint = Paint()..color = _blush.withValues(alpha: 0.72);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(-r * 0.48, r * 0.22), width: r * 0.30, height: r * 0.16),
      blushPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(r * 0.48, r * 0.22), width: r * 0.30, height: r * 0.16),
      blushPaint,
    );

    // Eyes
    final eyePaint = Paint()
      ..color = _outline
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;

    switch (eyeStyle) {
      case 'closed':
        canvas.drawArc(
          Rect.fromCenter(center: Offset(-r * 0.34, r * 0.04), width: r * 0.26, height: r * 0.16),
          0.1,
          math.pi - 0.2,
          false,
          eyePaint,
        );
        canvas.drawArc(
          Rect.fromCenter(center: Offset(r * 0.34, r * 0.04), width: r * 0.26, height: r * 0.16),
          0.1,
          math.pi - 0.2,
          false,
          eyePaint,
        );
      case 'excited':
        // Happy inverted-U squinting arcs
        canvas.drawArc(
          Rect.fromCenter(center: Offset(-r * 0.34, r * 0.08), width: r * 0.26, height: r * 0.20),
          math.pi + 0.2,
          math.pi - 0.4,
          false,
          eyePaint,
        );
        canvas.drawArc(
          Rect.fromCenter(center: Offset(r * 0.34, r * 0.08), width: r * 0.26, height: r * 0.20),
          math.pi + 0.2,
          math.pi - 0.4,
          false,
          eyePaint,
        );
      default:
        // Cute round shiny eyes
        canvas.drawCircle(Offset(-r * 0.34, r * 0.04), r * 0.10, Paint()..color = _outline);
        canvas.drawCircle(Offset(r * 0.34, r * 0.04), r * 0.10, Paint()..color = _outline);
        canvas.drawCircle(Offset(-r * 0.31, r * 0.01), r * 0.035, Paint()..color = Colors.white);
        canvas.drawCircle(Offset(r * 0.37, r * 0.01), r * 0.035, Paint()..color = Colors.white);
    }

    // Round wire spectacles for Focused study mode
    if (glasses) {
      final glassStroke = Paint()
        ..color = _outline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8;
      canvas.drawCircle(Offset(-r * 0.34, r * 0.05), r * 0.24, glassStroke);
      canvas.drawCircle(Offset(r * 0.34, r * 0.05), r * 0.24, glassStroke);
      canvas.drawLine(
        Offset(-r * 0.10, r * 0.05),
        Offset(r * 0.10, r * 0.05),
        glassStroke,
      );
    }

    // Tiny cute bunny 'w' mouth (or joyful open smile for excited)
    if (eyeStyle == 'excited') {
      final smile = Path()
        ..moveTo(-r * 0.16, r * 0.22)
        ..quadraticBezierTo(0, r * 0.50, r * 0.16, r * 0.22)
        ..close();
      canvas.drawPath(smile, Paint()..color = const Color(0xFFE57373));
      canvas.drawPath(smile, stroke..strokeWidth = 1.8);
    } else {
      final mouth = Path()
        ..moveTo(-r * 0.14, r * 0.24)
        ..quadraticBezierTo(-r * 0.07, r * 0.34, 0, r * 0.24)
        ..quadraticBezierTo(r * 0.07, r * 0.34, r * 0.14, r * 0.24);
      canvas.drawPath(mouth, eyePaint..strokeWidth = 1.9);
    }

    canvas.restore();
  }

  void _paintBunBunSleeping(Canvas canvas, Offset center, double r, double breath) {
    final dy = breath * 2.4;
    _paintBunBunHead(
      canvas,
      Offset(center.dx, center.dy + dy),
      r * 0.86,
      eyeStyle: 'closed',
      tilt: -0.06,
    );
    // Floating 'z Z'
    _drawLabel(
      canvas,
      'z',
      Offset(center.dx + r * 0.85, center.dy - r * 0.85 - dy),
      14,
      _outline.withValues(alpha: 0.72),
    );
    _drawLabel(
      canvas,
      'Z',
      Offset(center.dx + r * 1.12, center.dy - r * 1.18 - dy * 1.3),
      19,
      _outline.withValues(alpha: 0.86),
    );
  }

  void _paintBunBunAwake(Canvas canvas, Offset center, double r, double breath) {
    final dy = breath * 3.0;
    // Little torso + held open green book
    final bodyRect = Rect.fromCenter(
      center: Offset(center.dx, center.dy + r * 0.95 + dy),
      width: r * 1.25,
      height: r * 0.95,
    );
    canvas.drawOval(bodyRect, Paint()..color = _capColor.withValues(alpha: 0.9));
    _paintBunBunHead(
      canvas,
      Offset(center.dx, center.dy + dy),
      r * 0.92,
      eyeStyle: 'excited',
    );
    _paintOpenBook(canvas, Offset(center.dx, center.dy + r * 0.95 + dy), r * 0.72);
    // Cheerful wake-up lines
    final sparkPaint = Paint()
      ..color = const Color(0xFFF5B700)
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(center.dx - r * 1.2, center.dy - r * 0.7),
      Offset(center.dx - r * 1.45, center.dy - r * 0.95),
      sparkPaint,
    );
    canvas.drawLine(
      Offset(center.dx + r * 1.2, center.dy - r * 0.7),
      Offset(center.dx + r * 1.45, center.dy - r * 0.95),
      sparkPaint,
    );
  }

  void _paintBunBunAtDesk(
    Canvas canvas,
    Offset center,
    double r, {
    required bool focused,
    required bool paused,
    required double breath,
  }) {
    final dy = breath * 1.8;
    _paintBunBunHead(
      canvas,
      Offset(center.dx, center.dy + dy),
      r * 0.90,
      eyeStyle: focused ? 'focused' : 'happy',
      glasses: focused || paused,
      tilt: paused ? 0.08 : 0.0,
    );
    _paintOpenBook(canvas, Offset(center.dx, center.dy + r * 0.96), r * 0.85);
    if (paused) {
      _drawLabel(
        canvas,
        '?',
        Offset(center.dx + r * 1.05, center.dy - r * 0.90),
        22,
        _outline,
      );
    }
  }

  void _paintHighFiveCloseUp(Canvas canvas, double w, double h, double breath) {
    final r = w * 0.25;
    final headCenter = Offset(w * 0.43, h * 0.57 + breath * 3.0);
    // Torso
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(headCenter.dx, headCenter.dy + r * 1.08),
        width: r * 1.5,
        height: r * 1.05,
      ),
      Paint()..color = _capColor,
    );
    _paintBunBunHead(
      canvas,
      headCenter,
      r,
      eyeStyle: 'excited',
      tilt: -0.07,
    );

    // Big lifted paw with soft pink pads ready for a High Five!
    final pawCenter = Offset(w * 0.73, h * 0.45 - breath * 4.0);
    final pawRect = Rect.fromCenter(
      center: pawCenter,
      width: r * 0.98,
      height: r * 1.10,
    );
    canvas.save();
    canvas.translate(pawCenter.dx, pawCenter.dy);
    canvas.rotate(0.22);
    canvas.translate(-pawCenter.dx, -pawCenter.dy);

    canvas.drawOval(pawRect, Paint()..color = _fur);
    canvas.drawOval(
      pawRect,
      Paint()
        ..color = _outline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.8,
    );
    // Pink central paw pad + 3 cute toe beans
    final padPaint = Paint()..color = const Color(0xFFF6B4B8);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(pawCenter.dx, pawCenter.dy + r * 0.14),
        width: r * 0.46,
        height: r * 0.36,
      ),
      padPaint,
    );
    for (final offset in [
      Offset(-r * 0.22, -r * 0.20),
      Offset(0, -r * 0.28),
      Offset(r * 0.22, -r * 0.20),
    ]) {
      canvas.drawCircle(pawCenter + offset, r * 0.11, padPaint);
    }
    canvas.restore();
  }

  void _paintBunBunStarCelebration(
    Canvas canvas,
    Offset center,
    double r, {
    required bool isCancelled,
    required bool isHighFiveDone,
    required double breath,
  }) {
    final dy = breath * 2.5;
    _paintBunBunHead(
      canvas,
      Offset(center.dx, center.dy - r * 0.15 + dy),
      r * 0.90,
      eyeStyle: isCancelled ? 'happy' : 'excited',
    );
    if (!isCancelled) {
      // Glowing golden star held by BunBun
      final starCenter = Offset(center.dx + r * 0.32, center.dy + r * 0.75 + dy);
      _drawStar(canvas, starCenter, r * 0.38, const Color(0xFFFFD54F));
      if (isHighFiveDone) {
        _drawLabel(
          canvas,
          '✨',
          Offset(center.dx - r * 1.0, center.dy - r * 0.9),
          20,
          const Color(0xFFF59E0B),
        );
      }
    }
  }

  void _paintBunBunBreak(
    Canvas canvas,
    Offset center,
    double r,
    BunBunBreakActivity activity,
    double breath,
  ) {
    final dy = breath * 2.2;
    switch (activity) {
      case BunBunBreakActivity.takingANap:
        _paintBunBunSleeping(canvas, center, r, breath);
      case BunBunBreakActivity.teaTime:
        _paintBunBunHead(canvas, Offset(center.dx, center.dy + dy), r * 0.88, eyeStyle: 'excited');
        // Boba tea cup with straw
        final cup = Rect.fromCenter(
          center: Offset(center.dx + r * 0.36, center.dy + r * 0.82 + dy),
          width: r * 0.48,
          height: r * 0.62,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(cup, const Radius.circular(6)),
          Paint()..color = const Color(0xFFE7C496),
        );
        canvas.drawLine(
          Offset(cup.center.dx, cup.top + 4),
          Offset(cup.center.dx - 6, cup.top - 14),
          Paint()
            ..color = _outline
            ..strokeWidth = 2.4,
        );
      case BunBunBreakActivity.watchingReels:
        _paintBunBunHead(canvas, Offset(center.dx, center.dy + dy), r * 0.88, eyeStyle: 'happy');
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(center.dx + r * 0.38, center.dy + r * 0.75 + dy),
              width: r * 0.38,
              height: r * 0.60,
            ),
            const Radius.circular(6),
          ),
          Paint()..color = const Color(0xFF334155),
        );
      case BunBunBreakActivity.readingABook:
        _paintBunBunHead(canvas, Offset(center.dx, center.dy + dy), r * 0.88, eyeStyle: 'happy');
        _paintOpenBook(canvas, Offset(center.dx, center.dy + r * 0.88 + dy), r * 0.78);
      case BunBunBreakActivity.listeningToMusic:
        _paintBunBunHead(canvas, Offset(center.dx, center.dy + dy), r * 0.88, eyeStyle: 'excited');
        // Cozy headphones band & cups
        final hp = Paint()
          ..color = _outline
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.2;
        canvas.drawArc(
          Rect.fromCircle(center: Offset(center.dx, center.dy + dy), radius: r * 0.96),
          math.pi,
          math.pi,
          false,
          hp,
        );
        canvas.drawOval(
          Rect.fromCenter(center: Offset(center.dx - r * 0.94, center.dy + dy), width: 12, height: 22),
          Paint()..color = _capColor,
        );
        canvas.drawOval(
          Rect.fromCenter(center: Offset(center.dx + r * 0.94, center.dy + dy), width: 12, height: 22),
          Paint()..color = _capColor,
        );
        _drawLabel(canvas, '♪', Offset(center.dx + r * 1.1, center.dy - r * 0.8 - dy), 18, _outline);
      case BunBunBreakActivity.justRelaxing:
        _paintBunBunHead(canvas, Offset(center.dx, center.dy + dy), r * 0.88, eyeStyle: 'closed');
        _drawLabel(canvas, '✨', Offset(center.dx + r * 0.95, center.dy - r * 0.75), 16, const Color(0xFFD97706));
    }
  }

  void _paintOpenBook(Canvas canvas, Offset center, double width) {
    final half = width * 0.5;
    final h = width * 0.44;
    final leftPage = Path()
      ..moveTo(center.dx, center.dy - h * 0.4)
      ..quadraticBezierTo(center.dx - half * 0.6, center.dy - h * 0.6, center.dx - half, center.dy - h * 0.25)
      ..lineTo(center.dx - half, center.dy + h * 0.5)
      ..quadraticBezierTo(center.dx - half * 0.5, center.dy + h * 0.3, center.dx, center.dy + h * 0.5)
      ..close();
    final rightPage = Path()
      ..moveTo(center.dx, center.dy - h * 0.4)
      ..quadraticBezierTo(center.dx + half * 0.6, center.dy - h * 0.6, center.dx + half, center.dy - h * 0.25)
      ..lineTo(center.dx + half, center.dy + h * 0.5)
      ..quadraticBezierTo(center.dx + half * 0.5, center.dy + h * 0.3, center.dx, center.dy + h * 0.5)
      ..close();
    final cover = Paint()..color = _capColor;
    final stroke = Paint()
      ..color = _outline
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8;
    canvas.drawPath(leftPage, cover);
    canvas.drawPath(rightPage, cover);
    canvas.drawPath(leftPage, stroke);
    canvas.drawPath(rightPage, stroke);
  }

  void _drawStar(Canvas canvas, Offset center, double outerR, Color color) {
    final innerR = outerR * 0.48;
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final r = i.isEven ? outerR : innerR;
      final a = -math.pi / 2 + i * math.pi / 5;
      final p = Offset(center.dx + math.cos(a) * r, center.dy + math.sin(a) * r);
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    path.close();
    canvas.drawPath(path, Paint()..color = color);
    canvas.drawPath(
      path,
      Paint()
        ..color = _outline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );
  }

  void _drawLabel(
    Canvas canvas,
    String text,
    Offset pos,
    double size,
    Color color,
  ) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: 'Roboto',
          fontSize: size,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, pos);
  }

  @override
  bool shouldRepaint(covariant BunBunRoomPainter oldDelegate) =>
      oldDelegate.state != state ||
      oldDelegate.sanctuaryId != sanctuaryId ||
      oldDelegate.isDark != isDark ||
      oldDelegate.breakActivity != breakActivity ||
      oldDelegate.showHighFivePaw != showHighFivePaw ||
      oldDelegate.highFiveTapped != highFiveTapped ||
      oldDelegate.animPhase != animPhase ||
      oldDelegate.reducedMotion != reducedMotion ||
      oldDelegate.accentOverride != accentOverride;
}
