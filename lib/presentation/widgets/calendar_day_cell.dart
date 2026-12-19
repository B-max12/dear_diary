import 'package:flutter/material.dart';

import '../../../domain/entities/calendar_day.dart';
import '../../../domain/entities/mood.dart';
import 'storypad_emoji_icon.dart';

/// One day cell in the calendar grid (spec §12 indicators):
///  - entry present → dot(s) under the number
///  - multiple entries → stronger indicator (up to 3 dots)
///  - mood → emoji (latest entry of the day)
///  - media → tiny image badge (Task 10)
///  - today → primary border; selected → filled background
///  - future dates → dimmed but tappable
class CalendarDayCell extends StatelessWidget {
  const CalendarDayCell({
    super.key,
    required this.date,
    this.day,
    this.mood,
    this.isToday = false,
    this.isSelected = false,
    this.onTap,
  });

  final DateTime date;
  final CalendarDay? day;
  final Mood? mood;
  final bool isToday;
  final bool isSelected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isFuture = date.isAfter(DateTime.now());

    final count = day?.entryCount ?? 0;
    final dots = count.clamp(0, 3);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          color: isSelected
              ? theme.colorScheme.primary.withValues(alpha: 0.16)
              : null,
          border: isToday
              ? Border.all(color: theme.colorScheme.primary, width: 1.4)
              : null,
        ),
        padding: const EdgeInsets.all(4),
        child: Opacity(
          opacity: isFuture ? 0.45 : 1,
          child: Stack(
            children: [
              Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '${date.day}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: isToday || isSelected ? FontWeight.w700 : null,
                        ),
                      ),
                      if (count > 0)
                        mood != null
                            ? AnimatedStoryPadEmoji(
                                emoji: mood!.icon,
                                size: 15,
                              )
                            : const Text('•', style: TextStyle(fontSize: 12))
                      else
                        const SizedBox(height: 6),
                      if (dots > 0)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            for (var i = 0; i < dots; i++)
                              Container(
                                width: 4,
                                height: 4,
                                margin: const EdgeInsets.symmetric(horizontal: 1.5),
                                decoration: BoxDecoration(
                                  color: theme.colorScheme.primary,
                                  shape: BoxShape.circle,
                                ),
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
              if (day?.hasMedia == true)
                Positioned(
                  top: 0,
                  right: 0,
                  child: Icon(
                    Icons.image_outlined,
                    size: 10,
                    color: theme.textTheme.bodySmall?.color,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Resolves a mood id against the mood list (null-safe).
Mood? moodById(List<Mood> moods, String? id) {
  if (id == null) return null;
  for (final mood in moods) {
    if (mood.id == id) return mood;
  }
  return null;
}
