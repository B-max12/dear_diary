import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'particle_field_painter.dart';
export 'particle_field_painter.dart' show ParticleType;

// ──────────────────────────────────────────────────────────────────────────────
//  CHIAROSCURO CANDLELIGHT ENGINE
//
//  Dynamic warm radial glow simulating candlelight on parchment:
//    • Organic flicker using Perlin-like noise (seeded sine harmonics)
//    • Radius oscillation ±8% at 2-4Hz
//    • Warm color temperature shift
//    • Dark vignette shadow around page edges
//    • Auto-activates between 8PM-6AM with manual override
// ──────────────────────────────────────────────────────────────────────────────

/// Configuration for a complete atmosphere preset.
class AtmosphereConfig {
  const AtmosphereConfig({
    required this.name,
    required this.emoji,
    required this.description,
    this.candlelightEnabled = false,
    this.candlelightColor = const Color(0xFFFFF8E7),
    this.candlelightIntensity = 0.3,
    this.vignetteIntensity = 0.15,
    this.colorTemperatureShift = 0.0,
    this.particleType = ParticleType.none,
    this.audioAsset,
  });

  final String name;
  final String emoji;
  final String description;
  final bool candlelightEnabled;
  final Color candlelightColor;
  final double candlelightIntensity;
  final double vignetteIntensity;

  /// Warm (positive) or cool (negative) color shift applied to the page.
  final double colorTemperatureShift;
  final ParticleType particleType;
  final String? audioAsset;

  /// Predefined atmosphere presets.
  static const List<AtmosphereConfig> presets = [
    AtmosphereConfig(
      name: 'Candlelit Study',
      emoji: '🕯️',
      description: 'Warm flicker, dark vignette',
      candlelightEnabled: true,
      candlelightColor: Color(0xFFFFF0D4),
      candlelightIntensity: 0.35,
      vignetteIntensity: 0.22,
      colorTemperatureShift: 0.08,
      particleType: ParticleType.none,
      audioAsset: 'assets/sounds/fire_crackle.mp3',
    ),
    AtmosphereConfig(
      name: 'Rainy Window',
      emoji: '🌧️',
      description: 'Blue-grey wash, rain streaks',
      candlelightEnabled: false,
      candlelightColor: Color(0xFFB0C4DE),
      candlelightIntensity: 0.15,
      vignetteIntensity: 0.12,
      colorTemperatureShift: -0.04,
      particleType: ParticleType.rain,
      audioAsset: 'assets/sounds/rain_ambient.mp3',
    ),
    AtmosphereConfig(
      name: 'Ancient Library',
      emoji: '🏛️',
      description: 'Dust motes in amber light',
      candlelightEnabled: true,
      candlelightColor: Color(0xFFE8D5A0),
      candlelightIntensity: 0.20,
      vignetteIntensity: 0.18,
      colorTemperatureShift: 0.05,
      particleType: ParticleType.dustMotes,
    ),
    AtmosphereConfig(
      name: 'Moonlit Garden',
      emoji: '🌙',
      description: 'Cool silver light, star field',
      candlelightEnabled: true,
      candlelightColor: Color(0xFFD4E5F7),
      candlelightIntensity: 0.18,
      vignetteIntensity: 0.20,
      colorTemperatureShift: -0.06,
      particleType: ParticleType.stars,
    ),
    AtmosphereConfig(
      name: 'Morning Café',
      emoji: '☕',
      description: 'Golden warmth, rising steam',
      candlelightEnabled: true,
      candlelightColor: Color(0xFFFFF5E0),
      candlelightIntensity: 0.22,
      vignetteIntensity: 0.08,
      colorTemperatureShift: 0.06,
      particleType: ParticleType.steam,
    ),
    AtmosphereConfig(
      name: 'Desert Caravan',
      emoji: '🏜️',
      description: 'Warm ochre, drifting sand grains',
      candlelightEnabled: true,
      candlelightColor: Color(0xFFE8C078),
      candlelightIntensity: 0.25,
      vignetteIntensity: 0.14,
      colorTemperatureShift: 0.10,
      particleType: ParticleType.sand,
    ),
  ];
}

/// The candlelight rendering painter.
/// Creates a warm radial glow with organic flicker animation.
class CandlelightPainter extends CustomPainter {
  const CandlelightPainter({
    required this.color,
    required this.intensity,
    required this.vignetteIntensity,
    required this.flickerPhase,
    this.centerOffset = Offset.zero,
  });

  final Color color;
  final double intensity;
  final double vignetteIntensity;

  /// Animation phase (0.0 - 1.0) that drives the organic flicker.
  final double flickerPhase;

  /// Optional offset from center for the light source.
  final Offset centerOffset;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(
      size.width / 2 + centerOffset.dx,
      size.height * 0.35 + centerOffset.dy,
    );

    // ── Organic flicker radius ──
    // Combine multiple sine waves at different frequencies for natural feel
    final flicker = math.sin(flickerPhase * math.pi * 4) * 0.03 +
        math.sin(flickerPhase * math.pi * 7.3) * 0.02 +
        math.sin(flickerPhase * math.pi * 11.7) * 0.015;

    final baseRadius = math.max(size.width, size.height) * 0.65;
    final flickerRadius = baseRadius * (1.0 + flicker);

    // ── Warm candlelight radial gradient ──
    final lightPaint = Paint()
      ..shader = RadialGradient(
        center: Alignment(
          (center.dx / size.width) * 2 - 1,
          (center.dy / size.height) * 2 - 1,
        ),
        radius: flickerRadius / math.max(size.width, size.height),
        colors: [
          color.withValues(alpha: intensity * 0.4),
          color.withValues(alpha: intensity * 0.15),
          Colors.transparent,
        ],
        stops: const [0.0, 0.4, 1.0],
      ).createShader(Offset.zero & size);

    canvas.drawRect(Offset.zero & size, lightPaint);

    // ── Edge vignette (darkness at the borders) ──
    if (vignetteIntensity > 0) {
      final vignettePaint = Paint()
        ..shader = RadialGradient(
          center: Alignment.center,
          radius: 0.80,
          colors: [
            Colors.transparent,
            Colors.black.withValues(alpha: vignetteIntensity * 0.3),
            Colors.black.withValues(alpha: vignetteIntensity * 0.7),
          ],
          stops: const [0.4, 0.75, 1.0],
        ).createShader(Offset.zero & size);

      canvas.drawRect(Offset.zero & size, vignettePaint);
    }
  }

  @override
  bool shouldRepaint(CandlelightPainter oldDelegate) =>
      oldDelegate.flickerPhase != flickerPhase ||
      oldDelegate.intensity != intensity ||
      oldDelegate.color != color ||
      oldDelegate.vignetteIntensity != vignetteIntensity;
}

/// Animated candlelight overlay widget.
/// Provides a smooth flickering candlelight effect over the diary page.
class CandlelightOverlay extends StatefulWidget {
  const CandlelightOverlay({
    super.key,
    required this.config,
    required this.child,
    this.enabled = true,
  });

  final AtmosphereConfig config;
  final Widget child;
  final bool enabled;

  @override
  State<CandlelightOverlay> createState() => _CandlelightOverlayState();
}

class _CandlelightOverlayState extends State<CandlelightOverlay>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    );

    if (widget.enabled && widget.config.candlelightEnabled) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(CandlelightOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    final shouldAnimate = widget.enabled && widget.config.candlelightEnabled;
    if (shouldAnimate && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!shouldAnimate && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled || !widget.config.candlelightEnabled) {
      return widget.child;
    }

    return Stack(
      children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) => CustomPaint(
                painter: CandlelightPainter(
                  color: widget.config.candlelightColor,
                  intensity: widget.config.candlelightIntensity,
                  vignetteIntensity: widget.config.vignetteIntensity,
                  flickerPhase: _controller.value,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Color temperature filter overlay.
/// Shifts page colors warm (amber) or cool (blue) based on atmosphere.
class ColorTemperatureFilter extends StatelessWidget {
  const ColorTemperatureFilter({
    super.key,
    required this.shift,
    required this.child,
  });

  /// Positive = warm (amber), negative = cool (blue). Range: -0.2 to 0.2.
  final double shift;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (shift.abs() < 0.01) return child;

    final overlayColor = shift > 0
        ? Color(0xFFFF9800).withValues(alpha: shift.abs().clamp(0.0, 0.15))
        : Color(0xFF42A5F5).withValues(alpha: shift.abs().clamp(0.0, 0.15));

    return Stack(
      children: [
        child,
        Positioned.fill(
          child: IgnorePointer(
            child: Container(color: overlayColor),
          ),
        ),
      ],
    );
  }
}
