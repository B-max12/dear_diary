import 'package:flutter/material.dart';

import '../../domain/entities/gratitude_note.dart';

/// Custom painter rendering a vintage glass mason jar with cork lid and floating scrolls.
class GratitudeJarPainter extends CustomPainter {
  const GratitudeJarPainter({
    required this.notes,
    required this.isDark,
    this.lidOpenProgress = 0.0,
    this.jarTitle = 'GRATITUDE JAR',
  });

  final List<GratitudeNote> notes;
  final bool isDark;
  final double lidOpenProgress;
  final String jarTitle;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 1. Cork Stopper (animates up & tilts open when lidOpenProgress > 0)
    canvas.save();
    final liftY = -28.0 * lidOpenProgress;
    final liftX = 18.0 * lidOpenProgress;
    final tiltAngle = 0.35 * lidOpenProgress;
    canvas.translate(w * 0.5 + liftX, h * 0.1 + liftY);
    canvas.rotate(tiltAngle);
    canvas.translate(-w * 0.5, -h * 0.1);

    final corkPaint = Paint()
      ..color = isDark ? const Color(0xFF8B6B4D) : const Color(0xFFC49A6C)
      ..style = PaintingStyle.fill;

    final corkBorderPaint = Paint()
      ..color = isDark ? const Color(0xFF5A442E) : const Color(0xFF8C663D)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    final corkRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(w * 0.5, h * 0.1), width: w * 0.48, height: h * 0.085),
      const Radius.circular(7),
    );
    canvas.drawRRect(corkRect, corkPaint);
    canvas.drawRRect(corkRect, corkBorderPaint);

    // Cork texture lines (subtle)
    final corkLinePaint = Paint()
      ..color = isDark
          ? const Color(0xFF4A3620).withValues(alpha: 0.35)
          : const Color(0xFFA57D4F).withValues(alpha: 0.3)
      ..strokeWidth = 1.0;
    for (var i = -2; i <= 2; i++) {
      final x = w * 0.5 + (i * (w * 0.09));
      canvas.drawLine(Offset(x, h * 0.065), Offset(x + 3, h * 0.135), corkLinePaint);
    }

    // Title engraved on the cork opener
    final corkTextSpan = TextSpan(
      text: jarTitle.toUpperCase(),
      style: TextStyle(
        fontFamily: 'serif',
        fontSize: 10,
        fontWeight: FontWeight.bold,
        letterSpacing: 1.2,
        color: isDark ? const Color(0xFFFFE8CC) : const Color(0xFF45260C),
        shadows: [
          Shadow(
            color: isDark ? Colors.black45 : Colors.white60,
            offset: const Offset(0, 1),
            blurRadius: 1,
          ),
        ],
      ),
    );
    final corkTextPainter = TextPainter(
      text: corkTextSpan,
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: w * 0.44);
    corkTextPainter.paint(
      canvas,
      Offset(
        w * 0.5 - (corkTextPainter.width * 0.5),
        h * 0.1 - (corkTextPainter.height * 0.5),
      ),
    );
    canvas.restore();

    // 2. Jar Neck
    final neckRect = Rect.fromCenter(
      center: Offset(w * 0.5, h * 0.16),
      width: w * 0.52,
      height: h * 0.06,
    );
    final glassShinePaint = Paint()
      ..color = isDark
          ? Colors.white.withValues(alpha: 0.06)
          : Colors.white.withValues(alpha: 0.35)
      ..style = PaintingStyle.fill;
    canvas.drawRect(neckRect, glassShinePaint);

    // 3. Jar Body Path (curved mason jar profile)
    final jarPath = Path();
    final jarTopY = h * 0.17;
    final jarBottomY = h * 0.94;
    final cornerRadius = w * 0.12;

    jarPath.moveTo(w * 0.24, jarTopY);
    // Shoulder left
    jarPath.quadraticBezierTo(w * 0.1, h * 0.22, w * 0.1, h * 0.32);
    // Left side down
    jarPath.lineTo(w * 0.1, jarBottomY - cornerRadius);
    // Bottom left corner
    jarPath.quadraticBezierTo(w * 0.1, jarBottomY, w * 0.1 + cornerRadius, jarBottomY);
    // Bottom edge
    jarPath.lineTo(w * 0.9 - cornerRadius, jarBottomY);
    // Bottom right corner
    jarPath.quadraticBezierTo(w * 0.9, jarBottomY, w * 0.9, jarBottomY - cornerRadius);
    // Right side up
    jarPath.lineTo(w * 0.9, h * 0.32);
    // Shoulder right
    jarPath.quadraticBezierTo(w * 0.9, h * 0.22, w * 0.76, jarTopY);
    jarPath.close();

    // Fill glass jar - completely transparent
    final jarFillPaint = Paint()
      ..color = isDark
          ? const Color(0xFF1E262B).withValues(alpha: 0.12)
          : const Color(0xFFE8F2F5).withValues(alpha: 0.10)
      ..style = PaintingStyle.fill;
    canvas.drawPath(jarPath, jarFillPaint);

    // Glass reflection highlights
    final highlightPath = Path()
      ..moveTo(w * 0.14, h * 0.34)
      ..quadraticBezierTo(w * 0.14, h * 0.6, w * 0.14, h * 0.88);
    final highlightPaint = Paint()
      ..color = isDark
          ? Colors.white.withValues(alpha: 0.15)
          : Colors.white.withValues(alpha: 0.7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(highlightPath, highlightPaint);

    // 4. Draw Floating Notes inside the Jar
    final visibleNotes = notes.take(24).toList();
    for (var i = 0; i < visibleNotes.length; i++) {
      final note = visibleNotes[i];
      final noteColor = Color(note.colorCode);

      // Interpolate position inside jar body bounds
      final noteX = w * (0.2 + (note.relativeX * 0.6));
      final noteY = h * (0.32 + (note.relativeY * 0.52));

      canvas.save();
      canvas.translate(noteX, noteY);
      canvas.rotate(note.rotation);

      // Rolled paper slip shape
      final noteRect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: 34, height: 16),
        const Radius.circular(4),
      );

      final notePaint = Paint()
        ..color = noteColor.withValues(alpha: 0.9)
        ..style = PaintingStyle.fill;
      final noteBorder = Paint()
        ..color = Colors.black.withValues(alpha: 0.2)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1;

      // Small shadow
      canvas.drawRRect(
        noteRect.shift(const Offset(1, 2)),
        Paint()..color = Colors.black.withValues(alpha: 0.15),
      );
      canvas.drawRRect(noteRect, notePaint);
      canvas.drawRRect(noteRect, noteBorder);

      // Ribbon crease
      canvas.drawLine(
        const Offset(-10, -5),
        const Offset(10, 5),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.4)
          ..strokeWidth = 1.5,
      );

      canvas.restore();
    }

    // 5. Draw Jar Outline
    final jarOutlinePaint = Paint()
      ..color = isDark
          ? const Color(0xFF6B8B9B).withValues(alpha: 0.7)
          : const Color(0xFF7A9EA8).withValues(alpha: 0.8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    canvas.drawPath(jarPath, jarOutlinePaint);

    // (Body label removed - jar is now completely transparent with title on cork)
  }

  @override
  bool shouldRepaint(covariant GratitudeJarPainter oldDelegate) {
    return oldDelegate.notes.length != notes.length ||
        oldDelegate.isDark != isDark ||
        oldDelegate.lidOpenProgress != lidOpenProgress ||
        oldDelegate.jarTitle != jarTitle;
  }
}
