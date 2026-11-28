import 'package:flutter/material.dart';

import '../../domain/entities/streak_and_score.dart';

/// A dynamic flame badge displaying the user's active habit streak.
class StreakFlameBadge extends StatelessWidget {
  const StreakFlameBadge({
    super.key,
    required this.status,
    this.compact = false,
  });

  final StreakStatus status;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final tier = status.tier;
    final streak = status.currentStreak;
    final color = tier.accentColor;

    return InkWell(
      onTap: () => _showStreakDetails(context),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 8 : 12,
          vertical: compact ? 4 : 6,
        ),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: status.isAtRisk
                ? Colors.redAccent
                : color.withValues(alpha: 0.35),
            width: status.isAtRisk ? 1.5 : 1.0,
          ),
          boxShadow: streak > 0
              ? [
                  BoxShadow(
                    color: color.withValues(alpha: 0.2),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              tier.icon,
              style: TextStyle(fontSize: compact ? 13 : 15),
            ),
            const SizedBox(width: 4),
            Text(
              '$streak ${compact ? "" : (streak == 1 ? "day" : "days")}',
              style: TextStyle(
                fontSize: compact ? 12 : 13,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            if (status.isAtRisk) ...[
              const SizedBox(width: 4),
              const Icon(
                Icons.warning_amber_rounded,
                size: 13,
                color: Colors.redAccent,
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _showStreakDetails(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: status.tier.accentColor.withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Text(
                      status.tier.icon,
                      style: const TextStyle(fontSize: 32),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  '${status.currentStreak} Day Streak!',
                  style: const TextStyle(
                    fontFamily: 'serif',
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  'Current Tier: ${status.tier.title}',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: status.tier.accentColor,
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.05)
                        : Colors.black.withValues(alpha: 0.03),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _metricCol('Current', '${status.currentStreak} days'),
                      Container(height: 24, width: 1, color: Colors.grey.withValues(alpha: 0.3)),
                      _metricCol('Best Ever', '${status.longestStreak} days'),
                      Container(height: 24, width: 1, color: Colors.grey.withValues(alpha: 0.3)),
                      _metricCol('Today', status.completedToday ? 'Completed ✅' : 'Pending ⏳'),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Flame Tiers:\n'
                  '🔥 Spark (1-3d)  •  ⚡ Flame (4-7d)\n'
                  '🌟 Blaze (8-30d)  •  👑 Eternal Torch (31d+)',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, height: 1.5, color: Colors.grey),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Keep Journaling'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _metricCol(String label, String value) {
    return Column(
      children: [
        Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)),
        const SizedBox(height: 2),
        Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
      ],
    );
  }
}
