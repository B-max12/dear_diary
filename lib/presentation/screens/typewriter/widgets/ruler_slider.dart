import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme/typewriter_theme.dart';

/// Braun/Rams-inspired hardware precision ruler slider with 9 evenly spaced
/// tick marks (taller at ends and center) and a grooved brushed-silver vertical
/// fader thumb.
class RulerSlider extends StatefulWidget {
  const RulerSlider({
    super.key,
    required this.label,
    required this.valueLabel,
    required this.value,
    required this.onChanged,
    this.onDetentCrossed,
    this.divisions,
    this.tickCount = 9,
    this.daylightFactor = 0.0,
  });

  final String label;
  final String valueLabel;

  /// Normalized value in `[0.0, 1.0]`.
  final double value;
  final ValueChanged<double> onChanged;

  /// Invoked when dragging crosses a discrete detent or ruler notch.
  final VoidCallback? onDetentCrossed;

  /// If non-null, snaps the normalized value to `divisions` discrete steps
  /// (e.g. `3` for 4 discrete stops: Off / Low / Med / High).
  final int? divisions;

  /// Number of vertical ruler ticks along the track (default 9).
  final int tickCount;

  /// `0.0` dark night studio, `1.0` daylight parchment mode (adjusts label contrast).
  final double daylightFactor;

  @override
  State<RulerSlider> createState() => _RulerSliderState();
}

class _RulerSliderState extends State<RulerSlider> {
  static const double _thumbWidth = 10.5;
  static const double _thumbHeight = 20.5;

  int? _lastDetentIndex;
  bool _isDragging = false;

  void _handleTouch(double localDx, double trackWidth) {
    final double usableWidth = (trackWidth - _thumbWidth).clamp(1.0, trackWidth);
    final double rawT =
        ((localDx - _thumbWidth * 0.5) / usableWidth).clamp(0.0, 1.0);

    final double nextValue;
    final int detentIndex;

    if (widget.divisions != null && widget.divisions! > 0) {
      final int d = widget.divisions!;
      detentIndex = (rawT * d).round().clamp(0, d);
      nextValue = detentIndex / d;
    } else {
      nextValue = rawT;
      final int notchCount = (widget.tickCount - 1).clamp(1, 24);
      detentIndex = (rawT * notchCount).round().clamp(0, notchCount);
    }

    if (_lastDetentIndex != null && _lastDetentIndex != detentIndex) {
      widget.onDetentCrossed?.call();
    }
    _lastDetentIndex = detentIndex;

    if ((nextValue - widget.value).abs() > 0.0005) {
      widget.onChanged(nextValue);
    }
  }

  @override
  Widget build(BuildContext context) {
    final Color labelColor = Color.lerp(
      TypewriterTheme.chromeMuted,
      const Color(0xFF4F4A42),
      widget.daylightFactor,
    )!;
    final Color valueColor = Color.lerp(
      TypewriterTheme.chromeLight,
      const Color(0xFF2B2823),
      widget.daylightFactor,
    )!;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Flexible(
              child: Text(
                widget.label,
                maxLines: 1,
                overflow: TextOverflow.clip,
                style: TypewriterTheme.typewriterStyle(
                  fontSize: 10.5,
                  color: labelColor,
                  height: 1.1,
                  letterSpacing: 0.6,
                ),
              ),
            ),
            const SizedBox(width: 4),
            Text(
              widget.valueLabel,
              maxLines: 1,
              style: TypewriterTheme.typewriterStyle(
                fontSize: 10.5,
                color: valueColor,
                height: 1.1,
                letterSpacing: 0.2,
                tabularFigures: true,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final double width = constraints.maxWidth;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragStart: (DragStartDetails details) {
                setState(() => _isDragging = true);
                _lastDetentIndex = null;
                _handleTouch(details.localPosition.dx, width);
              },
              onHorizontalDragUpdate: (DragUpdateDetails details) {
                _handleTouch(details.localPosition.dx, width);
              },
              onHorizontalDragEnd: (_) {
                setState(() => _isDragging = false);
                _lastDetentIndex = null;
              },
              onHorizontalDragCancel: () {
                setState(() => _isDragging = false);
                _lastDetentIndex = null;
              },
              onTapDown: (TapDownDetails details) {
                _lastDetentIndex = null;
                _handleTouch(details.localPosition.dx, width);
                widget.onDetentCrossed?.call();
              },
              child: SizedBox(
                height: 28,
                width: width,
                child: CustomPaint(
                  painter: _RulerSliderPainter(
                    value: widget.value.clamp(0.0, 1.0),
                    tickCount: widget.tickCount,
                    thumbWidth: _thumbWidth,
                    thumbHeight: _thumbHeight,
                    isDragging: _isDragging,
                    daylightFactor: widget.daylightFactor,
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _RulerSliderPainter extends CustomPainter {
  _RulerSliderPainter({
    required this.value,
    required this.tickCount,
    required this.thumbWidth,
    required this.thumbHeight,
    required this.isDragging,
    required this.daylightFactor,
  });

  final double value;
  final int tickCount;
  final double thumbWidth;
  final double thumbHeight;
  final bool isDragging;
  final double daylightFactor;

  @override
  void paint(Canvas canvas, Size size) {
    final double centerY = size.height * 0.5;
    final double trackStartX = thumbWidth * 0.5;
    final double trackEndX = size.width - thumbWidth * 0.5;
    final double trackSpan = (trackEndX - trackStartX).clamp(1.0, size.width);

    final Color tickColor = Color.lerp(
      TypewriterTheme.rulerTick,
      const Color(0xFF5D574E),
      daylightFactor,
    )!;
    final Color majorTickColor = Color.lerp(
      TypewriterTheme.chromeMuted,
      const Color(0xFF3E3A34),
      daylightFactor,
    )!;

    // Precision horizontal center rule line.
    canvas.drawLine(
      Offset(trackStartX, centerY),
      Offset(trackEndX, centerY),
      Paint()
        ..color = tickColor.withValues(alpha: 0.72)
        ..strokeWidth = 1.0,
    );

    // Evenly spaced vertical ruler tick marks (taller at ends and center).
    final int safeTicks = tickCount.clamp(3, 21);
    final int centerIdx = safeTicks ~/ 2;
    for (int i = 0; i < safeTicks; i++) {
      final double frac = i / (safeTicks - 1);
      final double x = trackStartX + frac * trackSpan;
      final bool isMajor = i == 0 || i == safeTicks - 1 || i == centerIdx;
      final double halfHeight = isMajor ? 5.8 : 3.4;

      canvas.drawLine(
        Offset(x, centerY - halfHeight),
        Offset(x, centerY + halfHeight),
        Paint()
          ..color = isMajor ? majorTickColor : tickColor.withValues(alpha: 0.85)
          ..strokeWidth = isMajor ? 1.15 : 0.95
          ..strokeCap = StrokeCap.round,
      );
    }

    // Physical brushed-silver vertical fader cap with center groove.
    final double thumbCenterX = trackStartX + value * trackSpan;
    final Rect thumbRect = Rect.fromCenter(
      center: Offset(thumbCenterX, centerY),
      width: thumbWidth,
      height: thumbHeight,
    );
    final RRect thumbRRect = RRect.fromRectAndRadius(
      thumbRect,
      const Radius.circular(2.6),
    );

    // Soft ambient shadow under the fader cap.
    canvas.drawRRect(
      thumbRRect.shift(const Offset(0, 2.2)),
      Paint()
        ..color = const Color(0x8A050504)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.0),
    );

    // Brushed pale warm silver gradient fill.
    final Color topHighlight = isDragging
        ? const Color(0xFFECEAE4)
        : const Color(0xFFE2E0DA);
    final Color midSilver = isDragging
        ? const Color(0xFFDDDAD3)
        : TypewriterTheme.sliderThumb;
    canvas.drawRRect(
      thumbRRect,
      Paint()
        ..shader = ui.Gradient.linear(
          thumbRect.topCenter,
          thumbRect.bottomCenter,
          <Color>[
            topHighlight,
            midSilver,
            const Color(0xFFBDBAB2),
          ],
          const <double>[0.0, 0.52, 1.0],
        ),
    );

    // Crisp micro-bevel border.
    canvas.drawRRect(
      thumbRRect.deflate(0.35),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.7
        ..color = const Color(0x66FFFFFF),
    );

    // Thin dark vertical center tactile notch groove.
    canvas.drawLine(
      Offset(thumbCenterX, thumbRect.top + 3.2),
      Offset(thumbCenterX, thumbRect.bottom - 3.2),
      Paint()
        ..color = TypewriterTheme.sliderThumbGroove
        ..strokeWidth = 1.15
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _RulerSliderPainter oldDelegate) {
    return oldDelegate.value != value ||
        oldDelegate.tickCount != tickCount ||
        oldDelegate.isDragging != isDragging ||
        oldDelegate.daylightFactor != daylightFactor;
  }
}

