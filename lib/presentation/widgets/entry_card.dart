
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/date_format.dart';
import '../../../domain/entities/category.dart';
import '../../../domain/entities/diary_entry.dart';
import '../../../domain/entities/mood.dart';
import '../providers/customization_providers.dart';
import 'storypad_emoji_icon.dart';

/// A diary entry as it appears in lists (Today + Diary),
/// styled with full frosted glassmorphism and tactile feedback.
class EntryCard extends ConsumerWidget {
  const EntryCard({
    super.key,
    required this.entry,
    this.category,
    this.mood,
    this.onTap,
    this.onLongPress,
    this.selected = false,
    this.selectionMode = false,
    this.showDate = false,
  });

  final DiaryEntry entry;
  final Category? category;
  final Mood? mood;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool selected;
  final bool selectionMode;
  final bool showDate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final custom = ref.watch(appCustomizationsProvider);
    final dayColor = custom.dayColorFor(entry.entryDate);
    final title = (entry.title ?? '').trim();
    final snippet = entry.content
        .replaceAll('**', '')
        .replaceAll('__', '')
        .trim();
    final moodIcon = mood?.icon ?? '📝';

    final metaParts = <String>[
      if (showDate) DiaryDateFormat.shortDate(entry.entryDate),
      if (custom.listShowTime) DiaryDateFormat.time(entry.createdAt),
      if (custom.listShowWordCount) '${entry.wordCount} words',
    ];

    final glassStart = isDark
        ? Colors.white.withValues(alpha: selected ? 0.14 : 0.07)
        : Colors.white.withValues(alpha: selected ? 0.90 : 0.78);
    final glassEnd = isDark
        ? Colors.white.withValues(alpha: selected ? 0.08 : 0.03)
        : Colors.white.withValues(alpha: selected ? 0.78 : 0.62);

    final borderColor = selected
        ? theme.colorScheme.primary
        : (isDark
            ? Colors.white.withValues(alpha: 0.12)
            : Colors.white.withValues(alpha: 0.85));

    final shadowColor = isDark
        ? Colors.black.withValues(alpha: 0.40)
        : const Color(0xFFD6C8B5).withValues(alpha: 0.45);

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [glassStart, glassEnd],
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: borderColor,
              width: selected ? 1.6 : 1.1,
            ),
            boxShadow: [
              BoxShadow(
                color: shadowColor,
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              onLongPress: onLongPress,
              borderRadius: BorderRadius.circular(16),
              child: Container(
                decoration: BoxDecoration(
                  border: BorderDirectional(
                    start: BorderSide(
                      color: selected ? theme.colorScheme.primary : dayColor,
                      width: 4,
                    ),
                  ),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (selectionMode) ...[
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 10, top: 2),
                        child: Icon(
                          selected
                              ? Icons.check_circle_rounded
                              : Icons.radio_button_unchecked,
                          color: selected
                              ? theme.colorScheme.primary
                              : theme.colorScheme.outline,
                          size: 22,
                        ),
                      ),
                    ],
                    if (custom.listShowMood) ...[
                      AnimatedStoryPadEmoji(
                        emoji: moodIcon,
                        size: 28,
                        interactive: true,
                      ),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  title.isEmpty ? '(untitled)' : title,
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: custom.fontWeight.weight,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (custom.listShowCategory && category != null) ...[
                                const SizedBox(width: 8),
                                CategoryChip(label: category!.name),
                              ],
                            ],
                          ),
                          if (snippet.isNotEmpty && custom.listPreviewLines > 0) ...[
                            const SizedBox(height: 4),
                            Text(
                              snippet,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                              maxLines: custom.listPreviewLines,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                          if (metaParts.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              metaParts.join(' · '),
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.outline,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ),
    );
  }
}

class CategoryChip extends StatelessWidget {
  const CategoryChip({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: theme.colorScheme.primary
            .withValues(alpha: isDark ? 0.20 : 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: theme.colorScheme.primary
              .withValues(alpha: isDark ? 0.35 : 0.25),
          width: 0.8,
        ),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.primary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
