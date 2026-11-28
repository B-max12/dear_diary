import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/routing/navigation_extensions.dart';
import '../../../core/routing/route_names.dart';
import '../../../services/ai/analysis/emotion_arc_service.dart';
import '../../engine/candlelight_engine.dart';
import '../../providers/analysis_providers.dart';
import '../../widgets/ai_status_banner.dart';
import '../../widgets/offline_feature_card.dart';

/// Screen visualizing the writer's emotional trajectory arc,
/// resilience scores, emotional trigger patterns, and Safina's psychological synthesis.
class EmotionArcScreen extends ConsumerWidget {
  const EmotionArcScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final reportAsync = ref.watch(emotionArcReportProvider);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const AppBackButton(),
        title: const Text('📈 Emotion Arc & Resilience'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Color(0xFFD4AF37)),
            tooltip: 'Regenerate Analysis',
            onPressed: () {
              ref.invalidate(emotionArcReportProvider);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Regenerating emotional arc analysis...'),
                  duration: Duration(milliseconds: 1000),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: CandlelightOverlay(
          config: AtmosphereConfig.presets[0],
          enabled: isDark,
          child: reportAsync.when(
            loading: () => Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(color: Color(0xFFD4AF37)),
                  const SizedBox(height: 16),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 24),
                    child: Text(
                      'Consulting Safina for emotional arc synthesis...',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Color(0xFFD4AF37),
                        fontFamily: 'CrimsonPro',
                        fontSize: 16,
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.arrow_back),
                    label: const Text('Go Back'),
                    onPressed: () => context.safePop(RouteNames.analysis),
                  ),
                ],
              ),
            ),
            error: (err, _) => OfflineFeatureCard(
              featureName: 'Emotion Arc & Resilience',
              onRetry: () => ref.invalidate(emotionArcReportProvider),
              onBack: () => context.safePop(RouteNames.analysis),
            ),
            data: (report) => _EmotionArcContent(
              report: report,
              onRefresh: () => ref.invalidate(emotionArcReportProvider),
            ),
          ),
        ),
      ),
    );
  }
}

class _EmotionArcContent extends StatelessWidget {
  final EmotionArcReport report;
  final VoidCallback onRefresh;

  const _EmotionArcContent({
    required this.report,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final cardBg = isDark
        ? const Color(0xFF292524).withValues(alpha: 0.9)
        : theme.cardColor;
    final borderColor = isDark
        ? const Color(0xFF44403C)
        : theme.dividerColor;
    final titleTextColor = isDark
        ? const Color(0xFFFFF8E7)
        : (theme.textTheme.titleMedium?.color ?? Colors.black87);
    final bodyTextColor = isDark
        ? const Color(0xFFE7E5E4)
        : (theme.textTheme.bodyMedium?.color ?? Colors.black87);
    final subtleTextColor = isDark
        ? const Color(0xFFA8A29E)
        : (theme.textTheme.bodySmall?.color ?? Colors.black54);

    if (report.points.isEmpty) {
      return Center(
        child: Text(
          'Write more journal entries to generate your emotional arc.',
          style: TextStyle(color: subtleTextColor),
        ),
      );
    }

    return Scrollbar(
      thumbVisibility: true,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
          // AI Status Banner
          AIStatusBanner(
            isAIGenerated: report.isAIGenerated,
            featureName: 'Emotion Arc',
            onRefresh: onRefresh,
          ),

          // Resilience Card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFD4AF37).withValues(alpha: 0.4)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.05),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              children: [
                Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 72,
                      height: 72,
                      child: CircularProgressIndicator(
                        value: (report.resilienceScore / 100.0).clamp(0.0, 1.0),
                        strokeWidth: 6.0,
                        backgroundColor: isDark ? const Color(0xFF44403C) : Colors.black12,
                        color: const Color(0xFFD4AF37),
                      ),
                    ),
                    Text(
                      '${report.resilienceScore.toInt()}%',
                      style: TextStyle(
                        color: titleTextColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Emotional Resilience Index',
                        style: TextStyle(
                          color: Color(0xFFD4AF37),
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Measures your psychological capacity to rebound toward optimism after vulnerable or sorrowful diary entries.',
                        style: TextStyle(
                          color: subtleTextColor,
                          fontSize: 12,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // Visual Trajectory Arc Canvas
          Container(
            height: 190,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderColor),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.05),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Emotional Arc Trajectory',
                      style: TextStyle(
                        color: titleTextColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    Text(
                      'Past → Present',
                      style: TextStyle(color: subtleTextColor, fontSize: 11),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: CustomPaint(
                    painter: _ArcTrajectoryPainter(
                      points: report.points,
                      isDark: isDark,
                      primaryColor: const Color(0xFFD4AF37),
                      gridColor: isDark ? const Color(0xFF44403C) : Colors.black12,
                    ),
                    child: Container(),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // Triggers Card
          if (report.triggers.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderColor),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.05),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Emotional Rhythm & Catalysts',
                    style: TextStyle(
                      color: titleTextColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ...report.triggers.map((t) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('• ', style: TextStyle(color: Color(0xFFD4AF37), fontSize: 16)),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    t.triggerKeyword.toUpperCase(),
                                    style: const TextStyle(
                                      color: Color(0xFFD4AF37),
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    t.insight,
                                    style: TextStyle(color: bodyTextColor, fontSize: 13),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      )),
                ],
              ),
            ),
            const SizedBox(height: 20),
          ],

          // Safina's Psychological Synthesis Card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: isDark
                    ? [
                        const Color(0xFF78350F).withValues(alpha: 0.4),
                        const Color(0xFF292524).withValues(alpha: 0.9),
                      ]
                    : [
                        const Color(0xFFFEF3C7).withValues(alpha: 0.7),
                        cardBg,
                      ],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFD4AF37).withValues(alpha: 0.5)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.05),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          const Text('📜', style: TextStyle(fontSize: 20)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Safina’s Psychological Synthesis',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: isDark ? const Color(0xFFD4AF37) : const Color(0xFFB45309),
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                                letterSpacing: 0.3,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (report.isAIGenerated)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFFD4AF37).withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: const Color(0xFFD4AF37).withValues(alpha: 0.6),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.auto_awesome, color: Color(0xFFD4AF37), size: 11),
                            const SizedBox(width: 4),
                            Text(
                              'AI Synthesized',
                              style: TextStyle(
                                color: isDark ? const Color(0xFFFFF8E7) : const Color(0xFF92400E),
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  report.narrativeWisdom,
                  style: TextStyle(
                    color: bodyTextColor,
                    fontSize: 14,
                    height: 1.55,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
}

class _ArcTrajectoryPainter extends CustomPainter {
  final List<EmotionArcPoint> points;
  final bool isDark;
  final Color primaryColor;
  final Color gridColor;

  const _ArcTrajectoryPainter({
    required this.points,
    this.isDark = true,
    this.primaryColor = const Color(0xFFD4AF37),
    this.gridColor = const Color(0xFF44403C),
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;

    final middleY = size.height / 2;
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1.0;

    // Baseline axis
    canvas.drawLine(Offset(0, middleY), Offset(size.width, middleY), gridPaint);

    final linePaint = Paint()
      ..color = primaryColor
      ..strokeWidth = 2.6
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final dotFillPaint = Paint()
      ..color = isDark ? const Color(0xFFFFF8E7) : Colors.white
      ..style = PaintingStyle.fill;

    final dotBorderPaint = Paint()
      ..color = primaryColor
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke;

    if (points.length == 1) {
      final y = (middleY - (points[0].valence * (size.height * 0.4))).clamp(8.0, size.height - 8.0);
      final center = Offset(size.width / 2, y);
      canvas.drawCircle(center, 5.5, dotFillPaint);
      canvas.drawCircle(center, 5.5, dotBorderPaint);
      return;
    }

    final stepX = size.width / (points.length - 1);
    final coords = <Offset>[];
    for (int i = 0; i < points.length; i++) {
      final x = i * stepX;
      final y = (middleY - (points[i].valence * (size.height * 0.4))).clamp(8.0, size.height - 8.0);
      coords.add(Offset(x, y));
    }

    final path = Path();
    final fillPath = Path();

    path.moveTo(coords[0].dx, coords[0].dy);
    fillPath.moveTo(coords[0].dx, coords[0].dy);

    for (int i = 1; i < coords.length; i++) {
      final prev = coords[i - 1];
      final curr = coords[i];
      final ctrlX = (prev.dx + curr.dx) / 2;
      path.cubicTo(ctrlX, prev.dy, ctrlX, curr.dy, curr.dx, curr.dy);
      fillPath.cubicTo(ctrlX, prev.dy, ctrlX, curr.dy, curr.dx, curr.dy);
    }

    // Gradient fill under the curve
    fillPath.lineTo(coords.last.dx, size.height);
    fillPath.lineTo(coords.first.dx, size.height);
    fillPath.close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          primaryColor.withValues(alpha: isDark ? 0.30 : 0.22),
          primaryColor.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height))
      ..style = PaintingStyle.fill;

    canvas.drawPath(fillPath, fillPaint);
    canvas.drawPath(path, linePaint);

    for (final pt in coords) {
      canvas.drawCircle(pt, 4.0, dotFillPaint);
      canvas.drawCircle(pt, 4.0, dotBorderPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _ArcTrajectoryPainter oldDelegate) => true;
}
