import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/date_format.dart';
import '../../domain/entities/mood_intelligence.dart';

/// Renders Safina's 7-day Emotional Weather Report in a vintage parchment card.
class EmotionalWeatherCard extends StatelessWidget {
  const EmotionalWeatherCard({
    super.key,
    required this.report,
    this.onRefresh,
    this.isRefreshing = false,
  });

  final EmotionalWeatherReport report;
  final VoidCallback? onRefresh;
  final bool isRefreshing;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).colorScheme.primary;

    return Container(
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
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header with gradient bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.04)
                  : const Color(0xFFF3ECE0),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(15)),
              border: Border(
                bottom: BorderSide(
                  color: isDark
                      ? AppColors.darkBorder.withValues(alpha: 0.4)
                      : AppColors.border.withValues(alpha: 0.5),
                ),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Text(
                        report.icon,
                        style: const TextStyle(fontSize: 22),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Emotional Weather Report',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.5,
                                color: primaryColor,
                              ),
                            ),
                            Text(
                              report.weatherCondition,
                              style: TextStyle(
                                fontFamily: 'serif',
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: isDark
                                    ? AppColors.darkTextPrimary
                                    : AppColors.textPrimary,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (onRefresh != null)
                  IconButton(
                    icon: isRefreshing
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.refresh, size: 20),
                    tooltip: 'Regenerate report',
                    onPressed: isRefreshing ? null : onRefresh,
                  ),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Headline
                Text(
                  '"${report.headline}"',
                  style: TextStyle(
                    fontFamily: 'serif',
                    fontSize: 15,
                    fontStyle: FontStyle.italic,
                    fontWeight: FontWeight.w600,
                    color: isDark ? const Color(0xFFE2D6C5) : const Color(0xFF5D4037),
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 12),

                // Summary
                Text(
                  report.summary,
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.5,
                    color: isDark
                        ? AppColors.darkTextPrimary.withValues(alpha: 0.9)
                        : AppColors.textPrimary.withValues(alpha: 0.9),
                  ),
                ),
                const SizedBox(height: 16),

                // Grounding encouragement callout
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.05)
                        : const Color(0xFFFAF6EE),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isDark
                          ? AppColors.darkBorder.withValues(alpha: 0.3)
                          : const Color(0xFFE5DAC7),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('🌱 ', style: TextStyle(fontSize: 15)),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          report.encouragement,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontStyle: FontStyle.italic,
                            height: 1.4,
                            color: isDark
                                ? AppColors.darkTextSecondary
                                : const Color(0xFF6B5848),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 12),
                // Footer date range & AI origin badge
                Align(
                  alignment: Alignment.centerRight,
                  child: Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    alignment: WrapAlignment.end,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            report.isAIGenerated ? Icons.auto_awesome : Icons.query_stats,
                            size: 13,
                            color: report.isAIGenerated
                                ? const Color(0xFFD4AF37)
                                : (isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            report.isAIGenerated ? 'Safina AI Synthesis' : 'Diary Statistics',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: report.isAIGenerated ? FontWeight.bold : FontWeight.normal,
                              color: report.isAIGenerated
                                  ? const Color(0xFFD4AF37)
                                  : (isDark
                                      ? AppColors.darkTextSecondary.withValues(alpha: 0.7)
                                      : AppColors.textSecondary.withValues(alpha: 0.8)),
                            ),
                          ),
                        ],
                      ),
                      Text(
                        ' • ${DateFormatters.entryHeader(report.startDate)} to ${DateFormatters.entryHeader(report.endDate)}',
                        style: TextStyle(
                          fontSize: 11,
                          color: isDark
                              ? AppColors.darkTextSecondary.withValues(alpha: 0.6)
                              : AppColors.textSecondary.withValues(alpha: 0.7),
                        ),
                      ),
                    ],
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
