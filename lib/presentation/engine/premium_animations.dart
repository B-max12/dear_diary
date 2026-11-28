import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Premium Animation Suite for Dear Diary Heritage Collection.
/// Contains high-performance, 60fps micro-animation widgets and transitions.

/// 1. Liquid Emotion Orb: Morphs fluidly with undulating organic harmonic contours.
class LiquidEmotionOrb extends StatefulWidget {
  final Color color;
  final double size;
  final String? emoji;

  const LiquidEmotionOrb({
    super.key,
    required this.color,
    this.size = 64.0,
    this.emoji,
  });

  @override
  State<LiquidEmotionOrb> createState() => _LiquidEmotionOrbState();
}

class _LiquidEmotionOrbState extends State<LiquidEmotionOrb>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return CustomPaint(
          size: Size(widget.size, widget.size),
          painter: _LiquidOrbPainter(
            color: widget.color,
            phase: _controller.value * 2 * math.pi,
            emoji: widget.emoji,
          ),
        );
      },
    );
  }
}

class _LiquidOrbPainter extends CustomPainter {
  final Color color;
  final double phase;
  final String? emoji;

  const _LiquidOrbPainter({required this.color, required this.phase, this.emoji});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final baseRadius = size.width * 0.42;

    final path = Path();
    const segments = 36;
    for (int i = 0; i <= segments; i++) {
      final angle = (i / segments) * 2 * math.pi;
      final wobble = math.sin(angle * 3 + phase) * 2.5 + math.cos(angle * 2 - phase) * 1.8;
      final r = baseRadius + wobble;
      final x = center.dx + r * math.cos(angle);
      final y = center.dy + r * math.sin(angle);

      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();

    // Radial gradient glow
    final shader = RadialGradient(
      colors: [
        Color.lerp(color, Colors.white, 0.4)!,
        color,
        Color.lerp(color, Colors.black, 0.3)!,
      ],
      stops: const [0.0, 0.65, 1.0],
    ).createShader(Rect.fromCircle(center: center, radius: baseRadius));

    canvas.drawShadow(path, color.withValues(alpha: 0.5), 8, true);
    canvas.drawPath(path, Paint()..shader = shader);

    // Specular highlight
    final highlightPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.45)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(center.dx - baseRadius * 0.3, center.dy - baseRadius * 0.3), baseRadius * 0.22, highlightPaint);
  }

  @override
  bool shouldRepaint(covariant _LiquidOrbPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.phase != phase;
  }
}

/// 2. Antique Ember Burn Effect: Used during emergency wipe or entry deletion.
class EmberBurnOverlay extends StatefulWidget {
  final VoidCallback onComplete;
  final Widget child;

  const EmberBurnOverlay({
    super.key,
    required this.onComplete,
    required this.child,
  });

  @override
  State<EmberBurnOverlay> createState() => _EmberBurnOverlayState();
}

class _EmberBurnOverlayState extends State<EmberBurnOverlay>
    with SingleTickerProviderStateMixin {
  late AnimationController _burnController;

  @override
  void initState() {
    super.initState();
    _burnController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..forward().then((_) => widget.onComplete());
  }

  @override
  void dispose() {
    _burnController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _burnController,
      builder: (context, child) {
        final progress = _burnController.value;
        return Stack(
          children: [
            Opacity(
              opacity: (1.0 - progress).clamp(0.0, 1.0),
              child: widget.child,
            ),
            Positioned.fill(
              child: CustomPaint(
                painter: _EmberPainter(progress: progress),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _EmberPainter extends CustomPainter {
  final double progress;

  const _EmberPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;

    final burnHeight = size.height * progress;
    final charRect = Rect.fromLTWH(0, size.height - burnHeight, size.width, burnHeight);

    // Ash layer
    final ashPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.88)
      ..style = PaintingStyle.fill;
    canvas.drawRect(charRect, ashPaint);

    // Glowing ember front line
    final emberPaint = Paint()
      ..color = const Color(0xFFFF5722)
      ..strokeWidth = 3.5
      ..style = PaintingStyle.stroke
      ..maskFilter = const MaskFilter.blur(BlurStyle.solid, 4.0);

    final emberY = size.height - burnHeight;
    final path = Path()..moveTo(0, emberY);
    for (double x = 0; x < size.width; x += 12) {
      final yOff = math.sin(x * 0.2 + progress * 10) * 4;
      path.lineTo(x, emberY + yOff);
    }
    canvas.drawPath(path, emberPaint);
  }

  @override
  bool shouldRepaint(covariant _EmberPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}

/// 3. 3D Tome Flip Open Page Transition
class TomePageFlipRoute<T> extends PageRouteBuilder<T> {
  final Widget page;

  TomePageFlipRoute({required this.page})
      : super(
          pageBuilder: (context, animation, secondaryAnimation) => page,
          transitionDuration: const Duration(milliseconds: 650),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            final curved = CurvedAnimation(parent: animation, curve: Curves.easeInOutCubic);
            return AnimatedBuilder(
              animation: curved,
              builder: (context, child) {
                final angle = (1.0 - curved.value) * math.pi / 2;
                final transform = Matrix4.identity()
                  ..setEntry(3, 2, 0.0015)
                  ..rotateY(-angle);

                return Transform(
                  transform: transform,
                  alignment: Alignment.centerLeft,
                  child: child,
                );
              },
              child: child,
            );
          },
        );
}
