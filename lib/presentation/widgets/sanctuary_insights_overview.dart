import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme_engine/sanctuary_theme_provider.dart';
import '../../domain/entities/diary_entry.dart';
import '../../domain/entities/mood.dart';
import '../providers/diary_screen_providers.dart';

enum InsightsPeriod {
  thisWeek('This Week', 7),
  thisMonth('This Month', 30),
  allTime('All Time', 3650);

  const InsightsPeriod(this.label, this.days);
  final String label;
  final int days;
}

/// Theme-faithful Insights header, period pills (`This Week` / `This Month` /
/// `All Time`), Mood Flow plot, illustrated summary cards, and Your Highlights
/// matching Row 2 Col 3 across all 5 Sanctuary boards while driven by 100% real
/// local diary entries.
class SanctuaryInsightsOverview extends ConsumerStatefulWidget {
  const SanctuaryInsightsOverview({super.key});

  @override
  ConsumerState<SanctuaryInsightsOverview> createState() =>
      _SanctuaryInsightsOverviewState();
}

class _SanctuaryInsightsOverviewState
    extends ConsumerState<SanctuaryInsightsOverview> {
  InsightsPeriod _period = InsightsPeriod.thisWeek;

  double _valenceForMood(Mood? mood) {
    if (mood == null) return 0.55;
    final n = mood.name.toLowerCase();
    if (n.contains('happy') || n.contains('joy') || n.contains('loved') || n.contains('excited') || n.contains('grateful')) {
      return 0.92;
    }
    if (n.contains('calm') || n.contains('peace') || n.contains('content') || n.contains('hopeful')) {
      return 0.72;
    }
    if (n.contains('tired') || n.contains('neutral') || n.contains('reflective')) {
      return 0.48;
    }
    if (n.contains('anxious') || n.contains('stress') || n.contains('angry')) {
      return 0.28;
    }
    if (n.contains('sad') || n.contains('lonely') || n.contains('down')) {
      return 0.16;
    }
    return 0.58;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sanctuaryDef = ref.watch(activeSanctuaryThemeProvider);
    final atmosphere = ref.watch(sanctuaryAtmosphereProvider);
    final isNight = atmosphere.resolveIsNight(theme.brightness, DateTime.now());
    final useSanctuary = sanctuaryDef.id.usesSanctuaryChrome;
    final tokens = sanctuaryDef.tokensFor(isNight);

    final allEntries = ref.watch(allEntriesProvider).value ?? const <DiaryEntry>[];
    final moods = ref.watch(displayMoodsProvider).value ?? const <Mood>[];
    final moodById = {for (final m in moods) m.id: m};

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final cutoff = today.subtract(Duration(days: _period.days - 1));
    final filtered = _period == InsightsPeriod.allTime
        ? allEntries
        : allEntries.where((e) {
            final d = DateTime(e.entryDate.year, e.entryDate.month, e.entryDate.day);
            return !d.isBefore(cutoff) && !d.isAfter(today);
          }).toList();

    // Build 7-slot curve (Mon..Sun for This Week, or 7 evenly spaced buckets)
    final points = <double>[];
    final xLabels = <String>[];
    if (_period == InsightsPeriod.thisWeek) {
      const dayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
      for (var offset = 6; offset >= 0; offset--) {
        final d = today.subtract(Duration(days: offset));
        xLabels.add(dayNames[d.weekday - 1]);
        final dayEntries = filtered.where((e) =>
            e.entryDate.year == d.year &&
            e.entryDate.month == d.month &&
            e.entryDate.day == d.day);
        if (dayEntries.isEmpty) {
          points.add(-1);
        } else {
          final avg = dayEntries
                  .map((e) => _valenceForMood(moodById[e.moodId]))
                  .reduce((a, b) => a + b) /
              dayEntries.length;
          points.add(avg);
        }
      }
    } else {
      final bucketCount = 7;
      final totalSpan = _period == InsightsPeriod.thisMonth
          ? 30
          : math.max(
              7,
              filtered.isEmpty
                  ? 30
                  : today.difference(filtered.last.entryDate).inDays + 1,
            );
      final step = math.max(1, (totalSpan / bucketCount).ceil());
      for (var b = bucketCount - 1; b >= 0; b--) {
        final end = today.subtract(Duration(days: b * step));
        final start = end.subtract(Duration(days: step - 1));
        xLabels.add('${end.month}/${end.day}');
        final bucketEntries = filtered.where((e) {
          final d = DateTime(e.entryDate.year, e.entryDate.month, e.entryDate.day);
          return !d.isBefore(start) && !d.isAfter(end);
        });
        if (bucketEntries.isEmpty) {
          points.add(-1);
        } else {
          final avg = bucketEntries
                  .map((e) => _valenceForMood(moodById[e.moodId]))
                  .reduce((a, b) => a + b) /
              bucketEntries.length;
          points.add(avg);
        }
      }
    }

    // Most frequent mood & days count
    final moodFreq = <String, int>{};
    for (final e in filtered) {
      if (e.moodId != null && moodById.containsKey(e.moodId)) {
        moodFreq[e.moodId!] = (moodFreq[e.moodId!] ?? 0) + 1;
      }
    }
    String topMoodName = 'No mood yet';
    int topMoodCount = 0;
    for (final kv in moodFreq.entries) {
      if (kv.value > topMoodCount) {
        topMoodCount = kv.value;
        topMoodName = moodById[kv.key]?.name ?? 'Calm';
      }
    }

    final highlightText = filtered.isEmpty
        ? 'Write your first entry in this period to reveal personal mood highlights.'
        : topMoodCount > 0
            ? 'You logged ${filtered.length} entr${filtered.length == 1 ? 'y' : 'ies'} and felt $topMoodName most often ($topMoodCount time${topMoodCount == 1 ? '' : 's'}).'
            : 'You wrote ${filtered.length} entr${filtered.length == 1 ? 'y' : 'ies'} in ${_period.label.toLowerCase()}. Add moods to spot emotional trends.';

    final surfaceColor = useSanctuary ? tokens.surface : theme.colorScheme.surface;
    final borderColor = useSanctuary
        ? tokens.border.withValues(alpha: 0.78)
        : theme.dividerColor.withValues(alpha: 0.6);
    final accent = useSanctuary ? tokens.primaryAccent : theme.colorScheme.primary;
    final primaryText =
        useSanctuary ? tokens.textPrimary : theme.colorScheme.onSurface;
    final secondaryText =
        useSanctuary ? tokens.textSecondary : theme.colorScheme.onSurfaceVariant;

    return Column(
      key: const Key('sanctuary_insights_overview'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Theme-Illustrated Insights Header Banner (Row 2 Col 3)
        if (useSanctuary)
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: SizedBox(
              height: 112,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    sanctuaryDef.assets.heroFor(isNight),
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) =>
                        Container(color: tokens.deepAccent),
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.35),
                          Colors.black.withValues(alpha: 0.60),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(
                          'Insights',
                          style: TextStyle(
                            fontFamily: sanctuaryDef.headingFontFamily ?? 'serif',
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                        Text(
                          'Your Emotional Landscape',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: Colors.white.withValues(alpha: 0.90),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

        const SizedBox(height: 12),

        // 2. Period Segmented Pills (This Week / This Month / All Time)
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            children: [
              for (final p in InsightsPeriod.values)
                Expanded(
                  child: GestureDetector(
                    key: ValueKey('insights_period_${p.name}'),
                    onTap: () => setState(() => _period = p),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        color: _period == p ? accent : Colors.transparent,
                      ),
                      child: Text(
                        p.label,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight:
                              _period == p ? FontWeight.w700 : FontWeight.w500,
                          color: _period == p ? Colors.white : primaryText,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        // 3. Your Mood Flow Plot
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Your Mood Flow',
                style: TextStyle(
                  fontFamily:
                      useSanctuary ? (sanctuaryDef.headingFontFamily ?? 'serif') : null,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: primaryText,
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 136,
                child: Row(
                  children: [
                    const Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('😊', style: TextStyle(fontSize: 14)),
                        Text('🌿', style: TextStyle(fontSize: 14)),
                        Text('😴', style: TextStyle(fontSize: 14)),
                        Text('🌧️', style: TextStyle(fontSize: 14)),
                      ],
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: CustomPaint(
                        key: const Key('insights_mood_flow_chart'),
                        painter: _MoodFlowChartPainter(
                          points: points,
                          labels: xLabels,
                          lineColor: accent,
                          gridColor: borderColor,
                          labelColor: secondaryText,
                        ),
                        size: Size.infinite,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 12),

        // 4. Two Summary Metric Cards (Entries & Top Mood)
        Row(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: surfaceColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderColor),
                ),
                child: Row(
                  children: [
                    Icon(Icons.edit_note_rounded, size: 26, color: accent),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${filtered.length}',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: primaryText,
                            ),
                          ),
                          Text(
                            'Entries (${_period.label})',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11, color: secondaryText),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: surfaceColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderColor),
                ),
                child: Row(
                  children: [
                    Icon(Icons.eco_outlined, size: 26, color: accent),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            topMoodCount > 0 ? '$topMoodCount' : '—',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: primaryText,
                            ),
                          ),
                          Text(
                            topMoodName,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11, color: secondaryText),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 12),

        // 5. Your Highlights Card
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Your Highlights',
                style: TextStyle(
                  fontFamily:
                      useSanctuary ? (sanctuaryDef.headingFontFamily ?? 'serif') : null,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: primaryText,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.star_rounded,
                    color: Color(0xFFF59E0B),
                    size: 22,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      highlightText,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.4,
                        color: primaryText,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MoodFlowChartPainter extends CustomPainter {
  const _MoodFlowChartPainter({
    required this.points,
    required this.labels,
    required this.lineColor,
    required this.gridColor,
    required this.labelColor,
  });

  final List<double> points;
  final List<String> labels;
  final Color lineColor;
  final Color gridColor;
  final Color labelColor;

  @override
  void paint(Canvas canvas, Size size) {
    final chartH = size.height - 20;
    final chartW = size.width;
    if (chartH <= 10 || chartW <= 10 || points.isEmpty) return;

    // Subtle horizontal guide lines
    final gridPaint = Paint()
      ..color = gridColor.withValues(alpha: 0.45)
      ..strokeWidth = 0.8;
    for (var i = 0; i < 4; i++) {
      final y = (chartH / 3) * i;
      canvas.drawLine(Offset(0, y), Offset(chartW, y), gridPaint);
    }

    final stepX = points.length > 1 ? chartW / (points.length - 1) : chartW / 2;
    final plotted = <Offset>[];
    for (var i = 0; i < points.length; i++) {
      final x = points.length > 1 ? i * stepX : chartW / 2;
      if (points[i] >= 0) {
        final y = chartH - (points[i].clamp(0.05, 0.96) * chartH);
        plotted.add(Offset(x, y));
      }
      // X-axis label
      if (i < labels.length) {
        final tp = TextPainter(
          text: TextSpan(
            text: labels[i],
            style: TextStyle(
              fontFamily: 'Roboto',
              fontSize: 10,
              fontWeight: FontWeight.w500,
              color: labelColor,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(
          canvas,
          Offset((x - tp.width / 2).clamp(0, chartW - tp.width), chartH + 5),
        );
      }
    }

    if (plotted.isEmpty) {
      final emptyTp = TextPainter(
        text: TextSpan(
          text: 'No mood entries logged in this range yet',
          style: TextStyle(
            fontFamily: 'Roboto',
            fontSize: 11.5,
            color: labelColor,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: chartW);
      emptyTp.paint(
        canvas,
        Offset((chartW - emptyTp.width) / 2, (chartH - emptyTp.height) / 2),
      );
      return;
    }

    if (plotted.length >= 2) {
      final linePath = Path()..moveTo(plotted.first.dx, plotted.first.dy);
      for (var i = 1; i < plotted.length; i++) {
        final prev = plotted[i - 1];
        final curr = plotted[i];
        final midX = (prev.dx + curr.dx) / 2;
        linePath.cubicTo(midX, prev.dy, midX, curr.dy, curr.dx, curr.dy);
      }

      final areaPath = Path.from(linePath)
        ..lineTo(plotted.last.dx, chartH)
        ..lineTo(plotted.first.dx, chartH)
        ..close();

      canvas.drawPath(
        areaPath,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              lineColor.withValues(alpha: 0.34),
              lineColor.withValues(alpha: 0.02),
            ],
          ).createShader(Rect.fromLTWH(0, 0, chartW, chartH)),
      );
      canvas.drawPath(
        linePath,
        Paint()
          ..color = lineColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round,
      );
    }

    // Crisp data nodes
    for (final pt in plotted) {
      canvas.drawCircle(pt, 4.4, Paint()..color = Colors.white);
      canvas.drawCircle(pt, 3.0, Paint()..color = lineColor);
    }
  }

  @override
  bool shouldRepaint(covariant _MoodFlowChartPainter oldDelegate) =>
      oldDelegate.points != points ||
      oldDelegate.lineColor != lineColor ||
      oldDelegate.gridColor != gridColor;
}
