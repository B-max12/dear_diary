import 'package:flutter/material.dart';

/// Lightweight vintage bar chart (custom-painted — assumption 1).
/// Labels are drawn under every [labelEvery]-th bar.
class SimpleBarChart extends StatelessWidget {
  const SimpleBarChart({
    super.key,
    required this.labels,
    required this.values,
    required this.barColor,
    required this.trackColor,
    required this.labelColor,
    this.height = 150,
    this.labelEvery = 1,
  });

  final List<String> labels;
  final List<int> values;
  final Color barColor;
  final Color trackColor;
  final Color labelColor;
  final double height;
  final int labelEvery;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _BarChartPainter(
          labels: labels,
          values: values,
          barColor: barColor,
          trackColor: trackColor,
          labelColor: labelColor,
          labelEvery: labelEvery <= 0 ? 1 : labelEvery,
        ),
      ),
    );
  }
}

class _BarChartPainter extends CustomPainter {
  _BarChartPainter({
    required this.labels,
    required this.values,
    required this.barColor,
    required this.trackColor,
    required this.labelColor,
    required this.labelEvery,
  });

  final List<String> labels;
  final List<int> values;
  final Color barColor;
  final Color trackColor;
  final Color labelColor;
  final int labelEvery;

  @override
  void paint(Canvas canvas, Size size) {
    final count = values.length;
    if (count == 0) return;

    const padLeft = 6.0;
    const padRight = 6.0;
    const padTop = 10.0;
    const padBottom = 18.0;
    final chartWidth = size.width - padLeft - padRight;
    final chartHeight = size.height - padTop - padBottom;

    final maxValue = values.fold<int>(0, (a, b) => a > b ? a : b);
    final scale = maxValue <= 0 ? 0.0 : chartHeight / maxValue;

    final slot = chartWidth / count;
    final barWidth = mathMin(slot * 0.62, 28.0);
    final baselineY = padTop + chartHeight;

    // Baseline.
    canvas.drawLine(
      Offset(padLeft, baselineY),
      Offset(size.width - padRight, baselineY),
      Paint()
        ..color = trackColor
        ..strokeWidth = 1,
    );

    final barPaint = Paint()..color = barColor;
    final labelPaint = TextPainter(textDirection: TextDirection.ltr);

    for (var i = 0; i < count; i++) {
      final barHeight = values[i] * scale;
      final centerX = padLeft + slot * i + slot / 2;
      if (barHeight > 0) {
        final rect = Rect.fromLTWH(
          centerX - barWidth / 2,
          baselineY - barHeight,
          barWidth,
          barHeight,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, const Radius.circular(2)),
          barPaint,
        );
      }

      if (i % labelEvery == 0 && i < labels.length) {
        labelPaint.text = TextSpan(
          text: labels[i],
          style: TextStyle(color: labelColor, fontSize: 9),
        );
        labelPaint.layout(maxWidth: mathMax(slot, 24));
        labelPaint.paint(
          canvas,
          Offset(centerX - labelPaint.width / 2, baselineY + 4),
        );
      }
    }
  }

  static double mathMin(double a, double b) => a < b ? a : b;
  static double mathMax(double a, double b) => a > b ? a : b;

  @override
  bool shouldRepaint(_BarChartPainter oldDelegate) =>
      oldDelegate.values != values ||
      oldDelegate.labels != labels ||
      oldDelegate.barColor != barColor;
}

/// One row of a distribution (moods / categories): emoji or bullet +
/// label, count, proportional bar (spec §28, §30).
class DistributionRow extends StatelessWidget {
  const DistributionRow({
    super.key,
    required this.label,
    required this.count,
    required this.fraction,
    required this.barColor,
    this.emoji,
  });

  final String label;
  final int count;
  final double fraction;
  final Color barColor;
  final String? emoji;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          SizedBox(
            width: 28,
            child: Text(emoji ?? '•',
                style: const TextStyle(fontSize: 15)),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(label,
                          style: theme.textTheme.bodyMedium,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                    ),
                    Text('$count', style: theme.textTheme.labelMedium),
                  ],
                ),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: SizedBox(
                    height: 6,
                    child: LinearProgressIndicator(
                      value: fraction.clamp(0.0, 1.0),
                      minHeight: 6,
                      backgroundColor: theme.dividerColor,
                      valueColor: AlwaysStoppedAnimation<Color>(barColor),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
