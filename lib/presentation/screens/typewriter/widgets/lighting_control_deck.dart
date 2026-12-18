import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/lamp_settings.dart';
import '../theme/typewriter_theme.dart';
import 'ruler_slider.dart';

/// Tactile hardware lighting control deck seated cleanly between the guide rail
/// and the system keyboard: `LIGHT`, `SPREAD`, `REACH` ruler sliders plus the
/// minimalist half-filled sun ambient-mode toggle.
class LightingControlDeck extends StatelessWidget {
  const LightingControlDeck({
    super.key,
    required this.settings,
    required this.daylightFactor,
    required this.onSettingsChanged,
    this.onDetentTick,
    this.onToggleDaylight,
  });

  final LampSettings settings;
  final double daylightFactor;
  final ValueChanged<LampSettings> onSettingsChanged;
  final VoidCallback? onDetentTick;
  final VoidCallback? onToggleDaylight;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Expanded(
            child: RulerSlider(
              label: 'LIGHT',
              valueLabel: settings.lightReadout,
              value: settings.lightLevel.sliderValue,
              divisions: 3,
              daylightFactor: daylightFactor,
              onDetentCrossed: onDetentTick,
              onChanged: (double normalized) {
                final LampLightLevel nextLevel =
                    LampLightLevel.fromNormalized(normalized);
                if (nextLevel != settings.lightLevel) {
                  onSettingsChanged(settings.copyWith(lightLevel: nextLevel));
                }
              },
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: RulerSlider(
              label: 'SPREAD',
              valueLabel: settings.spreadReadout,
              value: settings.spreadNormalized,
              daylightFactor: daylightFactor,
              onDetentCrossed: onDetentTick,
              onChanged: (double normalized) {
                final double degrees = LampSettings.minSpreadDegrees +
                    normalized *
                        (LampSettings.maxSpreadDegrees -
                            LampSettings.minSpreadDegrees);
                onSettingsChanged(
                  settings.copyWith(spreadDegrees: degrees.roundToDouble()),
                );
              },
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: RulerSlider(
              label: 'REACH',
              valueLabel: settings.reachReadout,
              value: settings.reachNormalized,
              daylightFactor: daylightFactor,
              onDetentCrossed: onDetentTick,
              onChanged: (double normalized) {
                final double pct = LampSettings.minReachPercent +
                    normalized *
                        (LampSettings.maxReachPercent -
                            LampSettings.minReachPercent);
                onSettingsChanged(
                  settings.copyWith(reachPercent: pct.roundToDouble()),
                );
              },
            ),
          ),
          const SizedBox(width: 14),
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: _AmbientSunToggle(
              isDaylightMode: settings.isDaylightMode,
              daylightFactor: daylightFactor,
              onTap: () {
                onDetentTick?.call();
                if (onToggleDaylight != null) {
                  onToggleDaylight!();
                } else {
                  onSettingsChanged(
                    settings.copyWith(isDaylightMode: !settings.isDaylightMode),
                  );
                }
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Minimalist custom-drawn half-filled sun with diagonal split and 8 evenly
/// spaced radial rays.
class _AmbientSunToggle extends StatelessWidget {
  const _AmbientSunToggle({
    required this.isDaylightMode,
    required this.daylightFactor,
    required this.onTap,
  });

  final bool isDaylightMode;
  final double daylightFactor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      toggled: isDaylightMode,
      label: isDaylightMode
          ? 'Switch to dark spotlight mode'
          : 'Switch to ambient daylight mode',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: 34,
          height: 34,
          child: Center(
            child: CustomPaint(
              size: const Size.square(26),
              painter: _HalfSunPainter(
                isDaylightMode: isDaylightMode,
                daylightFactor: daylightFactor,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HalfSunPainter extends CustomPainter {
  _HalfSunPainter({
    required this.isDaylightMode,
    required this.daylightFactor,
  });

  final bool isDaylightMode;
  final double daylightFactor;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width * 0.5, size.height * 0.5);
    final double coreRadius = size.width * 0.255;
    final double rayInner = coreRadius + 2.8;
    final double rayOuter = size.width * 0.47;

    final Color iconColor = Color.lerp(
      TypewriterTheme.chromeLight,
      const Color(0xFF2B2823),
      daylightFactor,
    )!;

    final Paint strokePaint = Paint()
      ..color = iconColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.45
      ..strokeCap = StrokeCap.round;

    final Paint fillPaint = Paint()
      ..color = iconColor
      ..style = PaintingStyle.fill;

    // 8 evenly spaced radial rays.
    for (int i = 0; i < 8; i++) {
      final double angle = i * (math.pi / 4.0);
      final Offset p1 = Offset(
        center.dx + math.cos(angle) * rayInner,
        center.dy + math.sin(angle) * rayInner,
      );
      final Offset p2 = Offset(
        center.dx + math.cos(angle) * rayOuter,
        center.dy + math.sin(angle) * rayOuter,
      );
      canvas.drawLine(p1, p2, strokePaint);
    }

    // Circular sun core outline.
    canvas.drawCircle(center, coreRadius, strokePaint);

    // Half-filled core split diagonally (rotates 180° smoothly in daylight mode).
    final double startAngle = -math.pi * 0.75 + daylightFactor * math.pi;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: coreRadius - 0.35),
      startAngle,
      math.pi,
      true,
      fillPaint,
    );

    // Subtle crisp diagonal slash across the core.
    final double slashRad = coreRadius + 0.6;
    const double slashAngle = -math.pi * 0.25;
    canvas.drawLine(
      Offset(
        center.dx - math.cos(slashAngle) * slashRad,
        center.dy - math.sin(slashAngle) * slashRad,
      ),
      Offset(
        center.dx + math.cos(slashAngle) * slashRad,
        center.dy + math.sin(slashAngle) * slashRad,
      ),
      strokePaint..strokeWidth = 1.25,
    );
  }

  @override
  bool shouldRepaint(covariant _HalfSunPainter oldDelegate) {
    return oldDelegate.isDaylightMode != isDaylightMode ||
        oldDelegate.daylightFactor != daylightFactor;
  }
}

