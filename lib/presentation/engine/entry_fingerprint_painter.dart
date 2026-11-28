import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Entry Fingerprint Painter.
/// Generates a deterministic, unique visual glyph (like a vintage genealogical seal
/// or radial soundwave mandala) based on entry content, mood, length, and timestamp.
class EntryFingerprintPainter extends CustomPainter {
  final String textHash;
  final Color primaryColor;
  final Color accentColor;
  final int rings;
  final double progress;

  const EntryFingerprintPainter({
    required this.textHash,
    this.primaryColor = const Color(0xFF8B5A2B),
    this.accentColor = const Color(0xFFD4AF37),
    this.rings = 5,
    this.progress = 1.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxRadius = math.min(size.width, size.height) / 2 * 0.9;
    final seed = textHash.hashCode.abs();
    final rnd = math.Random(seed);

    final linePaint = Paint()
      ..color = primaryColor.withValues(alpha: 0.65)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;

    final goldPaint = Paint()
      ..color = accentColor.withValues(alpha: 0.8)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;

    final dotPaint = Paint()
      ..color = accentColor
      ..style = PaintingStyle.fill;

    // Draw concentric harmonic rings
    for (int r = 1; r <= rings; r++) {
      final ringRadius = (maxRadius / rings) * r * progress;
      final segments = 12 + r * 4;
      final angleStep = (math.pi * 2) / segments;

      final path = Path();
      for (int i = 0; i < segments; i++) {
        final angle = i * angleStep;
        final wobble = (rnd.nextDouble() - 0.5) * (maxRadius / 15);
        final curRadius = (ringRadius + wobble).clamp(4.0, maxRadius);
        final x = center.dx + curRadius * math.cos(angle);
        final y = center.dy + curRadius * math.sin(angle);

        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }

        // Add periodic nodes
        if (i % 3 == 0) {
          canvas.drawCircle(Offset(x, y), 1.6, dotPaint);
        }
      }
      path.close();
      canvas.drawPath(path, r % 2 == 0 ? goldPaint : linePaint);
    }

    // Center focal node
    canvas.drawCircle(center, 3.5, dotPaint);
    canvas.drawCircle(center, 6.0, goldPaint);
  }

  @override
  bool shouldRepaint(covariant EntryFingerprintPainter oldDelegate) {
    return oldDelegate.textHash != textHash ||
        oldDelegate.primaryColor != primaryColor ||
        oldDelegate.accentColor != accentColor ||
        oldDelegate.progress != progress;
  }
}
