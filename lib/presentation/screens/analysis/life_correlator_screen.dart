import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/routing/navigation_extensions.dart';
import '../../../core/routing/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../domain/services/life_correlator.dart';
import '../../providers/analysis_providers.dart';
import '../../widgets/ai_status_banner.dart';
import '../../widgets/offline_feature_card.dart';

class LifeCorrelatorScreen extends ConsumerWidget {
  const LifeCorrelatorScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final resultAsync = ref.watch(lifeCorrelatorAnalysisProvider);

    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: const Row(
          children: [
            Text('📊 ', style: TextStyle(fontSize: 20)),
            Text(
              'Life Correlator',
              style: TextStyle(fontFamily: 'serif', fontWeight: FontWeight.bold),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Color(0xFFD97706)),
            tooltip: 'Regenerate Correlations',
            onPressed: () {
              ref.invalidate(lifeCorrelatorAnalysisProvider);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Recalculating life correlations...'),
                  duration: Duration(milliseconds: 1200),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: resultAsync.when(
          data: (result) => _buildContent(
            context,
            result,
            isDark,
            () => ref.invalidate(lifeCorrelatorAnalysisProvider),
          ),
          loading: () => Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(color: Color(0xFFD97706)),
                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Text(
                    'Safina is correlating your routines and life balance...',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'serif',
                      color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                      fontSize: 15,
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
            featureName: 'Life Correlator',
            onRetry: () => ref.invalidate(lifeCorrelatorAnalysisProvider),
            onBack: () => context.safePop(RouteNames.analysis),
          ),
        ),
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    LifeCorrelatorResult result,
    bool isDark,
    VoidCallback onRefresh,
  ) {
    return Scrollbar(
      thumbVisibility: true,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 48),
        children: [
          // AI Origin Banner
          AIStatusBanner(
            isAIGenerated: result.isAIGenerated,
            featureName: 'Life Balance Wheel',
            onRefresh: onRefresh,
          ),

          // Headline Insight Banner
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF2E261B) : const Color(0xFFFBF4E6),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isDark ? const Color(0xFF4C3C26) : const Color(0xFFEADBCE),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.06),
                  blurRadius: 10,
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: const BoxDecoration(
                    color: Color(0xFFD97706),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.auto_awesome, color: Colors.white, size: 20),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'SAFINA PATTERN RECOGNITION',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.2,
                          color: Color(0xFFD97706),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        result.headlineInsight,
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'serif',
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          height: 1.4,
                          color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

        const SizedBox(height: 24),

        // Life Balance Wheel Card
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF241F1A) : const Color(0xFFFFFDF9),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isDark ? const Color(0xFF3E3326) : const Color(0xFFE2D6C5),
              width: 1.2,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '🎡 Life Balance Wheel',
                    style: TextStyle(
                      fontFamily: 'serif',
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                    ),
                  ),
                  Text(
                    '${result.totalDaysAnalyzed} days tracked',
                    style: const TextStyle(fontSize: 11, color: Colors.grey),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Distribution of your active energy across core life dimensions.',
                style: TextStyle(
                  fontSize: 12.5,
                  color: isDark ? Colors.grey[400] : Colors.grey[600],
                ),
              ),
              const SizedBox(height: 16),
              Center(
                child: SizedBox(
                  width: 260,
                  height: 240,
                  child: CustomPaint(
                    painter: _RadarChartPainter(
                      scores: result.balanceScores,
                      isDark: isDark,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              // Dimension Score Pills
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  _dimensionPill('🧠 Mental', result.balanceScores.mental, isDark),
                  _dimensionPill('⚡ Physical', result.balanceScores.physical, isDark),
                  _dimensionPill('🕊️ Spiritual', result.balanceScores.spiritual, isDark),
                  _dimensionPill('🎨 Creative', result.balanceScores.creative, isDark),
                  _dimensionPill('🤝 Social', result.balanceScores.social, isDark),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 24),

        // Habit Mood Correlations List
        Text(
          '🌱 Habit vs. Mood Correlations',
          style: TextStyle(
            fontFamily: 'serif',
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'How each routine quantitatively shifts your emotional baseline.',
          style: TextStyle(
            fontSize: 12.5,
            color: isDark ? Colors.grey[400] : Colors.grey[600],
          ),
        ),
        const SizedBox(height: 12),

        if (result.correlations.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF221F1B) : const Color(0xFFF9F5EC),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Center(
              child: Text(
                'Complete your daily routines and log your moods to unlock correlation scores.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: Colors.grey),
              ),
            ),
          )
        else
          ...result.correlations.map((c) => _buildCorrelationCard(c, isDark)),
      ],
    ),
  );
}

  Widget _dimensionPill(String label, double val, bool isDark) {
    final pct = (val * 100).toInt();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.05) : const Color(0xFFF3ECE0),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? Colors.white12 : Colors.black12,
        ),
      ),
      child: Text(
        '$label: $pct%',
        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold),
      ),
    );
  }

  Widget _buildCorrelationCard(HabitMoodCorrelation c, bool isDark) {
    final isPositive = c.percentageBoost > 0;
    final color = isPositive ? const Color(0xFF16A34A) : Colors.amber[700]!;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF231E19) : const Color(0xFFFFFDF9),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? const Color(0xFF382F24) : const Color(0xFFEADBCE),
        ),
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
                    const Text('🌿 ', style: TextStyle(fontSize: 16)),
                    Expanded(
                      child: Text(
                        c.taskTitle,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${isPositive ? "+" : ""}${c.percentageBoost.toStringAsFixed(0)}% Mood',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            c.insight,
            style: TextStyle(
              fontSize: 13,
              height: 1.4,
              color: isDark ? Colors.grey[300] : Colors.grey[800],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Text(
                'With habit: ${c.avgMoodWithHabit}★',
                style: const TextStyle(fontSize: 11.5, color: Colors.grey),
              ),
              const SizedBox(width: 14),
              Text(
                'Without: ${c.avgMoodWithoutHabit}★',
                style: const TextStyle(fontSize: 11.5, color: Colors.grey),
              ),
              const Spacer(),
              Text(
                'Completed ${c.completedCount}x',
                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RadarChartPainter extends CustomPainter {
  _RadarChartPainter({required this.scores, required this.isDark});

  final LifeBalanceScores scores;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) * 0.38;

    final gridPaint = Paint()
      ..color = (isDark ? Colors.white12 : const Color(0xFFDECDB6).withValues(alpha: 0.6))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    const sides = 5;
    final angleStep = (math.pi * 2) / sides;
    const startAngle = -math.pi / 2;

    // Draw concentric pentagon grids (0.33, 0.66, 1.0)
    for (int step = 1; step <= 3; step++) {
      final r = radius * (step / 3);
      final path = Path();
      for (int i = 0; i < sides; i++) {
        final angle = startAngle + i * angleStep;
        final x = center.dx + r * math.cos(angle);
        final y = center.dy + r * math.sin(angle);
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      path.close();
      canvas.drawPath(path, gridPaint);
    }

    // Draw spoke lines & labels
    final labels = ['Mental', 'Physical', 'Spiritual', 'Creative', 'Social'];
    final labelPainter = TextPainter(textDirection: TextDirection.ltr);

    for (int i = 0; i < sides; i++) {
      final angle = startAngle + i * angleStep;
      final x = center.dx + radius * math.cos(angle);
      final y = center.dy + radius * math.sin(angle);
      canvas.drawLine(center, Offset(x, y), gridPaint);

      // Label text
      final lx = center.dx + (radius + 22) * math.cos(angle);
      final ly = center.dy + (radius + 14) * math.sin(angle);
      labelPainter.text = TextSpan(
        text: labels[i],
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: isDark ? Colors.grey[400] : const Color(0xFF7A583A),
        ),
      );
      labelPainter.layout();
      labelPainter.paint(
        canvas,
        Offset(lx - (labelPainter.width / 2), ly - (labelPainter.height / 2)),
      );
    }

    // Draw filled radar polygon
    final valList = [
      scores.mental,
      scores.physical,
      scores.spiritual,
      scores.creative,
      scores.social,
    ];

    final areaPath = Path();
    for (int i = 0; i < sides; i++) {
      final angle = startAngle + i * angleStep;
      final r = radius * valList[i];
      final x = center.dx + r * math.cos(angle);
      final y = center.dy + r * math.sin(angle);
      if (i == 0) {
        areaPath.moveTo(x, y);
      } else {
        areaPath.lineTo(x, y);
      }
    }
    areaPath.close();

    final fillPaint = Paint()
      ..color = const Color(0xFFD97706).withValues(alpha: 0.28)
      ..style = PaintingStyle.fill;
    canvas.drawPath(areaPath, fillPaint);

    final borderPaint = Paint()
      ..color = const Color(0xFFD97706)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    canvas.drawPath(areaPath, borderPaint);

    // Draw dots at vertices
    final dotPaint = Paint()..color = const Color(0xFFB45309);
    for (int i = 0; i < sides; i++) {
      final angle = startAngle + i * angleStep;
      final r = radius * valList[i];
      final x = center.dx + r * math.cos(angle);
      final y = center.dy + r * math.sin(angle);
      canvas.drawCircle(Offset(x, y), 3.5, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _RadarChartPainter oldDelegate) => true;
}
