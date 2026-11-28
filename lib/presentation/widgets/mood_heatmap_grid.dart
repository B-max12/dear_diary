import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/date_format.dart';
import '../../domain/entities/mood_intelligence.dart';

/// An interactive, vintage-styled mood contribution heatmap grid.
class MoodHeatmapGrid extends StatelessWidget {
  const MoodHeatmapGrid({
    super.key,
    required this.days,
    this.onDayTap,
  });

  final List<MoodHeatmapDay> days;
  final ValueChanged<MoodHeatmapDay>? onDayTap;

  @override
  Widget build(BuildContext context) {
    if (days.isEmpty) {
      return const SizedBox.shrink();
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor = isDark
        ? AppColors.darkBorder.withValues(alpha: 0.6)
        : AppColors.border.withValues(alpha: 0.8);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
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
                  const Text('📊 ', style: TextStyle(fontSize: 18)),
                  Text(
                    'Emotional Heatmap',
                    style: TextStyle(
                      fontFamily: 'serif',
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
              Text(
                '${days.length} Days',
                style: TextStyle(
                  fontSize: 12,
                  color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Horizontal scrollable heatmap container for larger date ranges
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            reverse: true, // Show most recent days on the right
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: _buildColumns(context, isDark),
            ),
          ),

          const SizedBox(height: 16),
          // Legend
          _buildLegend(context, isDark),
        ],
      ),
    );
  }

  List<Widget> _buildColumns(BuildContext context, bool isDark) {
    // Group days into columns of 7 (Monday = 1 through Sunday = 7)
    final columns = <List<MoodHeatmapDay?>>[];
    List<MoodHeatmapDay?> currentColumn = [];

    // Pad first column so days align with their weekday
    final firstDay = days.first;
    final padCount = firstDay.date.weekday - 1; // 0 for Monday, 6 for Sunday
    for (var i = 0; i < padCount; i++) {
      currentColumn.add(null);
    }

    for (final day in days) {
      currentColumn.add(day);
      if (currentColumn.length == 7) {
        columns.add(currentColumn);
        currentColumn = [];
      }
    }
    if (currentColumn.isNotEmpty) {
      while (currentColumn.length < 7) {
        currentColumn.add(null);
      }
      columns.add(currentColumn);
    }

    return [
      // Weekday initials column
      Padding(
        padding: const EdgeInsets.only(right: 8),
        child: Column(
          children: const ['M', 'T', 'W', 'T', 'F', 'S', 'S'].map((dayInitial) {
            return SizedBox(
              width: 14,
              height: 22,
              child: Center(
                child: Text(
                  dayInitial,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),

      // Heatmap square columns
      ...columns.map((col) {
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Column(
            children: col.map((day) {
              if (day == null) {
                return const SizedBox(width: 20, height: 22);
              }
              return _buildCell(context, day, isDark);
            }).toList(),
          ),
        );
      }),
    ];
  }

  Widget _buildCell(BuildContext context, MoodHeatmapDay day, bool isDark) {
    final hasEntry = day.hasEntries;
    final color = hasEntry
        ? day.dominantColor
        : (isDark ? const Color(0xFF2B241E) : const Color(0xFFE8DFC9));

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.0),
      child: Tooltip(
        message: hasEntry
            ? '${DateFormatters.entryHeader(day.date)}: ${day.entryCount} ${day.entryCount == 1 ? "entry" : "entries"}\nMood: ${day.primaryMood?.icon ?? "📝"} ${day.primaryMood?.name ?? "Logged"}'
            : '${DateFormatters.entryHeader(day.date)}: No entries',
        waitDuration: const Duration(milliseconds: 200),
        child: InkWell(
          onTap: onDayTap != null ? () => onDayTap!(day) : null,
          borderRadius: BorderRadius.circular(4),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(
                color: hasEntry
                    ? Colors.black.withValues(alpha: 0.15)
                    : Colors.transparent,
                width: 0.8,
              ),
              boxShadow: hasEntry
                  ? [
                      BoxShadow(
                        color: color.withValues(alpha: 0.4),
                        blurRadius: 3,
                        offset: const Offset(0, 1),
                      ),
                    ]
                  : null,
            ),
            child: hasEntry && day.primaryMood != null
                ? Center(
                    child: Text(
                      day.primaryMood!.icon,
                      style: const TextStyle(fontSize: 8.5),
                    ),
                  )
                : null,
          ),
        ),
      ),
    );
  }

  Widget _buildLegend(BuildContext context, bool isDark) {
    return Wrap(
      spacing: 12,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          'Mood spectrum:',
          style: TextStyle(
            fontSize: 11,
            color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
        _legendItem('Melancholy', const Color(0xFF5B708A), '🌧️'),
        _legendItem('Tension', const Color(0xFFA44A3F), '⚡'),
        _legendItem('Neutral', const Color(0xFFBFB096), '📜'),
        _legendItem('Peaceful', const Color(0xFF6A8E7F), '🌿'),
        _legendItem('Joyful', const Color(0xFFE5A93C), '☀️'),
      ],
    );
  }

  Widget _legendItem(String label, Color color, String emoji) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 11,
          height: 11,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 4),
        Text(
          '$emoji $label',
          style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w500),
        ),
      ],
    );
  }
}
