import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Animated Phonograph & Vinyl Visualizer widget for voice journals.
/// Features a rotating grooved vinyl platter, moving brass tonearm,
/// center label with wax seal motif, and amber oscilloscope wave display.
class PhonographVisualizer extends StatefulWidget {
  final bool isPlaying;
  final double playbackProgress; // 0.0 to 1.0
  final double soundLevel; // 0.0 to 1.0
  final double size;

  const PhonographVisualizer({
    super.key,
    required this.isPlaying,
    this.playbackProgress = 0.0,
    this.soundLevel = 0.0,
    this.size = 220.0,
  });

  @override
  State<PhonographVisualizer> createState() => _PhonographVisualizerState();
}

class _PhonographVisualizerState extends State<PhonographVisualizer>
    with SingleTickerProviderStateMixin {
  late AnimationController _rotationController;

  @override
  void initState() {
    super.initState();
    _rotationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4), // 33 RPM feel
    );
    if (widget.isPlaying) {
      _rotationController.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant PhonographVisualizer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPlaying && !oldWidget.isPlaying) {
      _rotationController.repeat();
    } else if (!widget.isPlaying && oldWidget.isPlaying) {
      _rotationController.stop();
    }
  }

  @override
  void dispose() {
    _rotationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // 1. Rotating Grooved Vinyl Disc
          AnimatedBuilder(
            animation: _rotationController,
            builder: (context, child) {
              return Transform.rotate(
                angle: _rotationController.value * 2 * math.pi,
                child: CustomPaint(
                  size: Size(widget.size * 0.9, widget.size * 0.9),
                  painter: _VinylDiscPainter(
                    soundLevel: widget.soundLevel,
                  ),
                ),
              );
            },
          ),

          // 2. Center Static Wax Seal / Label
          Container(
            width: widget.size * 0.32,
            height: widget.size * 0.32,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFF881337), // Crimson seal
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.5),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
              border: Border.all(
                color: const Color(0xFFD4AF37), // Gold rim
                width: 2.0,
              ),
            ),
            child: Center(
              child: Icon(
                widget.isPlaying ? Icons.graphic_eq : Icons.mic_none,
                color: const Color(0xFFFFF8E7),
                size: widget.size * 0.12,
              ),
            ),
          ),

          // 3. Brass Tone Arm
          Positioned(
            top: 4,
            right: 4,
            child: CustomPaint(
              size: Size(widget.size * 0.45, widget.size * 0.65),
              painter: _ToneArmPainter(
                isPlaying: widget.isPlaying,
                progress: widget.playbackProgress,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _VinylDiscPainter extends CustomPainter {
  final double soundLevel;

  const _VinylDiscPainter({required this.soundLevel});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    // Disc base
    final vinylPaint = Paint()
      ..color = const Color(0xFF141414)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, radius, vinylPaint);

    // Micro-grooves
    final groovePaint = Paint()
      ..color = const Color(0xFF262626)
      ..strokeWidth = 0.8
      ..style = PaintingStyle.stroke;

    for (double r = radius * 0.38; r < radius - 4; r += 3.5) {
      canvas.drawCircle(center, r, groovePaint);
    }

    // Light reflection sheen across vinyl (two soft white cones)
    final sheenPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          Colors.white.withValues(alpha: 0.08 + soundLevel * 0.06),
          Colors.transparent,
        ],
      ).createShader(Rect.fromCircle(center: center, radius: radius))
      ..style = PaintingStyle.fill;

    canvas.drawCircle(center, radius, sheenPaint);
  }

  @override
  bool shouldRepaint(covariant _VinylDiscPainter oldDelegate) {
    return oldDelegate.soundLevel != soundLevel;
  }
}

class _ToneArmPainter extends CustomPainter {
  final bool isPlaying;
  final double progress;

  const _ToneArmPainter({required this.isPlaying, required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final pivot = Offset(size.width - 12, 12);

    // Arm angle: rests outside when not playing, sweeps inward when playing
    final restAngle = math.pi * 0.15;
    final activeStartAngle = math.pi * 0.32;
    final activeEndAngle = math.pi * 0.52;
    final angle = isPlaying
        ? activeStartAngle + (activeEndAngle - activeStartAngle) * progress
        : restAngle;

    canvas.save();
    canvas.translate(pivot.dx, pivot.dy);
    canvas.rotate(angle);

    // Brass Arm Base Pivot
    final brassBase = Paint()..color = const Color(0xFF7A5813);
    final brassLight = Paint()..color = const Color(0xFFD4AF37);
    canvas.drawCircle(Offset.zero, 10, brassBase);
    canvas.drawCircle(Offset.zero, 6, brassLight);

    // Tonearm Rod
    final rodPaint = Paint()
      ..color = const Color(0xFFC5A059)
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset.zero, const Offset(-18, 54), rodPaint);
    canvas.drawLine(const Offset(-18, 54), const Offset(-32, 88), rodPaint);

    // Cartridge / Stylus head
    final headPaint = Paint()..color = const Color(0xFF262626);
    canvas.drawRect(
      Rect.fromCenter(center: const Offset(-34, 92), width: 10, height: 14),
      headPaint,
    );

    // Needle point
    final needlePaint = Paint()
      ..color = const Color(0xFFE5E7EB)
      ..strokeWidth = 1.2;
    canvas.drawLine(const Offset(-34, 99), const Offset(-34, 104), needlePaint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ToneArmPainter oldDelegate) {
    return oldDelegate.isPlaying != isPlaying || oldDelegate.progress != progress;
  }
}
