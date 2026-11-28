import 'dart:math' as math;
import 'package:flutter/material.dart';

// ──────────────────────────────────────────────────────────────────────────────
//  PARTICLE FIELD PAINTER — Lightweight Ambient Particle Systems
//
//  Renders floating particles for atmosphere presets:
//    • Dust motes (amber, slow float, random drift)
//    • Rain (blue-grey, fast vertical streaks)
//    • Stars (white, slow twinkle)
//    • Steam (warm white, slow upward curl)
//    • Sand (gold, horizontal drift)
//
//  Designed for 30fps updates with minimal allocation.
// ──────────────────────────────────────────────────────────────────────────────

/// Type of ambient particle effect.
enum ParticleType {
  none,
  dustMotes,
  rain,
  stars,
  steam,
  sand,
}

/// A single particle in the field.
class _Particle {
  double x;
  double y;
  double vx;
  double vy;
  double size;
  double opacity;
  double life = 0.0; // 0.0 = just spawned, 1.0 = about to die

  _Particle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.size,
    required this.opacity,
  });
}

/// Animated particle field overlay for atmosphere presets.
class ParticleFieldOverlay extends StatefulWidget {
  const ParticleFieldOverlay({
    super.key,
    required this.type,
    this.density = 1.0,
    this.enabled = true,
  });

  final ParticleType type;

  /// Multiplier for particle count (0.5 = half, 2.0 = double).
  final double density;
  final bool enabled;

  @override
  State<ParticleFieldOverlay> createState() => _ParticleFieldOverlayState();
}

class _ParticleFieldOverlayState extends State<ParticleFieldOverlay>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  final List<_Particle> _particles = [];
  final math.Random _rng = math.Random(42);
  Size _lastSize = Size.zero;

  int get _targetCount {
    final base = switch (widget.type) {
      ParticleType.dustMotes => 25,
      ParticleType.rain => 60,
      ParticleType.stars => 40,
      ParticleType.steam => 15,
      ParticleType.sand => 35,
      ParticleType.none => 0,
    };
    return (base * widget.density).round();
  }

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 60),
    );

    if (widget.enabled && widget.type != ParticleType.none) {
      _controller.repeat();
    }

    _controller.addListener(_updateParticles);
  }

  @override
  void didUpdateWidget(ParticleFieldOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.type != oldWidget.type || widget.enabled != oldWidget.enabled) {
      _particles.clear();
      if (widget.enabled && widget.type != ParticleType.none) {
        if (!_controller.isAnimating) _controller.repeat();
      } else {
        _controller.stop();
      }
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_updateParticles);
    _controller.dispose();
    super.dispose();
  }

  void _spawnParticle(Size size) {
    final p = switch (widget.type) {
      ParticleType.dustMotes => _Particle(
          x: _rng.nextDouble() * size.width,
          y: _rng.nextDouble() * size.height,
          vx: (_rng.nextDouble() - 0.5) * 0.3,
          vy: -0.1 - _rng.nextDouble() * 0.2,
          size: 1.5 + _rng.nextDouble() * 3.0,
          opacity: 0.15 + _rng.nextDouble() * 0.25,
        ),
      ParticleType.rain => _Particle(
          x: _rng.nextDouble() * size.width,
          y: -10,
          vx: -0.5 - _rng.nextDouble() * 0.3,
          vy: 8 + _rng.nextDouble() * 6,
          size: 0.8 + _rng.nextDouble() * 0.5,
          opacity: 0.15 + _rng.nextDouble() * 0.20,
        ),
      ParticleType.stars => _Particle(
          x: _rng.nextDouble() * size.width,
          y: _rng.nextDouble() * size.height,
          vx: 0,
          vy: 0,
          size: 1.0 + _rng.nextDouble() * 2.0,
          opacity: 0.0, // Will twinkle
        ),
      ParticleType.steam => _Particle(
          x: size.width * 0.3 + _rng.nextDouble() * size.width * 0.4,
          y: size.height,
          vx: (_rng.nextDouble() - 0.5) * 0.5,
          vy: -0.8 - _rng.nextDouble() * 0.5,
          size: 3 + _rng.nextDouble() * 5,
          opacity: 0.08 + _rng.nextDouble() * 0.12,
        ),
      ParticleType.sand => _Particle(
          x: -10,
          y: _rng.nextDouble() * size.height,
          vx: 1.0 + _rng.nextDouble() * 2.0,
          vy: 0.3 + _rng.nextDouble() * 0.5,
          size: 0.8 + _rng.nextDouble() * 1.5,
          opacity: 0.12 + _rng.nextDouble() * 0.15,
        ),
      ParticleType.none => _Particle(
          x: 0, y: 0, vx: 0, vy: 0, size: 0, opacity: 0,
        ),
    };
    _particles.add(p);
  }

  void _updateParticles() {
    if (_lastSize == Size.zero) return;
    final size = _lastSize;

    // Spawn new particles if below target
    while (_particles.length < _targetCount) {
      _spawnParticle(size);
    }

    // Update positions
    for (final p in _particles) {
      p.x += p.vx;
      p.y += p.vy;
      p.life += 0.002;

      // Stars: twinkle
      if (widget.type == ParticleType.stars) {
        p.opacity = (math.sin(p.life * math.pi * 8 + p.x) * 0.5 + 0.5) * 0.35;
      }
    }

    // Remove off-screen particles
    _particles.removeWhere((p) {
      return p.x < -20 ||
          p.x > size.width + 20 ||
          p.y < -20 ||
          p.y > size.height + 20 ||
          p.life > 1.0;
    });

    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled || widget.type == ParticleType.none) {
      return const SizedBox.shrink();
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        _lastSize = Size(constraints.maxWidth, constraints.maxHeight);

        return IgnorePointer(
          child: CustomPaint(
            painter: _ParticleFieldPainter(
              particles: _particles,
              type: widget.type,
            ),
            size: Size.infinite,
          ),
        );
      },
    );
  }
}

/// Painter that renders the particle field.
class _ParticleFieldPainter extends CustomPainter {
  const _ParticleFieldPainter({
    required this.particles,
    required this.type,
  });

  final List<_Particle> particles;
  final ParticleType type;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;

    for (final p in particles) {
      paint.color = _particleColor.withValues(alpha: p.opacity);

      if (type == ParticleType.rain) {
        // Rain: draw as short lines
        paint.strokeWidth = p.size;
        paint.style = PaintingStyle.stroke;
        canvas.drawLine(
          Offset(p.x, p.y),
          Offset(p.x + p.vx * 2, p.y + p.vy * 2),
          paint,
        );
        paint.style = PaintingStyle.fill;
      } else {
        canvas.drawCircle(Offset(p.x, p.y), p.size, paint);
      }
    }
  }

  Color get _particleColor => switch (type) {
        ParticleType.dustMotes => const Color(0xFFE8D5A0),
        ParticleType.rain => const Color(0xFFB0C4DE),
        ParticleType.stars => const Color(0xFFFFFFFF),
        ParticleType.steam => const Color(0xFFF5F0E8),
        ParticleType.sand => const Color(0xFFD4A860),
        ParticleType.none => Colors.transparent,
      };

  @override
  bool shouldRepaint(_ParticleFieldPainter oldDelegate) => true;
}
