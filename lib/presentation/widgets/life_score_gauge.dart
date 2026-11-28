import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../domain/entities/streak_and_score.dart';

/// A card displaying the weekly Life Score (0-100) and its 4 pillars.
class LifeScoreGauge extends StatelessWidget {
  const LifeScoreGauge({
    super.key,
    required this.breakdown,
  });

  final LifeScoreBreakdown breakdown;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final score = breakdown.totalScore;

    final scoreColor = score >= 80
        ? const Color(0xFF6A8E7F) // Sage Green
        : score >= 60
            ? const Color(0xFFE5A93C) // Warm Gold
            : score >= 35
                ? const Color(0xFFD97736) // Terracotta
                : Colors.grey;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark
              ? AppColors.darkBorder.withValues(alpha: 0.6)
              : AppColors.border.withValues(alpha: 0.8),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Text('🌿 ', style: TextStyle(fontSize: 18)),
                  Text(
                    'Weekly Life Score',
                    style: TextStyle(
                      fontFamily: 'serif',
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: scoreColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: scoreColor.withValues(alpha: 0.3)),
                ),
                child: Text(
                  breakdown.statusLabel,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                    color: scoreColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Central Score Meter
          Row(
            children: [
              SizedBox(
                width: 72,
                height: 72,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CircularProgressIndicator(
                      value: score / 100,
                      strokeWidth: 7,
                      backgroundColor: isDark
                          ? Colors.white.withValues(alpha: 0.08)
                          : Colors.black.withValues(alpha: 0.06),
                      valueColor: AlwaysStoppedAnimation<Color>(scoreColor),
                      strokeCap: StrokeCap.round,
                    ),
                    Center(
                      child: Text(
                        '$score',
                        style: TextStyle(
                          fontFamily: 'serif',
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: scoreColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _pillarBar(
                      context,
                      '✍️ Journaling',
                      breakdown.journalingScore,
                      40,
                      isDark,
                    ),
                    const SizedBox(height: 6),
                    _pillarBar(
                      context,
                      '📋 Routines',
                      breakdown.routinesScore,
                      30,
                      isDark,
                    ),
                    const SizedBox(height: 6),
                    _pillarBar(
                      context,
                      '💭 Reflections',
                      breakdown.reflectionsScore,
                      20,
                      isDark,
                    ),
                    const SizedBox(height: 6),
                    _pillarBar(
                      context,
                      '✨ Mindfulness',
                      breakdown.mindfulnessScore,
                      10,
                      isDark,
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),
          // Advice quote
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.04)
                  : const Color(0xFFFAF7F0),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              breakdown.adviceMessage,
              style: TextStyle(
                fontSize: 12,
                fontStyle: FontStyle.italic,
                color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _pillarBar(
    BuildContext context,
    String label,
    int current,
    int max,
    bool isDark,
  ) {
    final progress = (current / max).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
              ),
            ),
            Text(
              '$current / $max',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 4,
            backgroundColor: isDark
                ? Colors.white.withValues(alpha: 0.08)
                : Colors.black.withValues(alpha: 0.06),
            valueColor: AlwaysStoppedAnimation<Color>(
              progress >= 0.7
                  ? const Color(0xFF6A8E7F)
                  : progress >= 0.4
                      ? const Color(0xFFE5A93C)
                      : const Color(0xFFD97736),
            ),
          ),
        ),
      ],
    );
  }
}
