import 'package:flutter/material.dart';

import '../../../core/utils/date_format.dart';
import '../../../core/utils/search_snippet.dart';
import '../../../domain/entities/category.dart';
import '../../../domain/entities/diary_entry.dart';
import '../../../domain/entities/mood.dart';
import 'entry_card.dart';

/// One search result (spec §65): mood · title · relevant preview ·
/// date/time/word count · category chip. Tap → the exact entry.
class SearchResultTile extends StatelessWidget {
  const SearchResultTile({
    super.key,
    required this.entry,
    required this.term,
    this.category,
    this.mood,
    this.onTap,
  });

  final DiaryEntry entry;
  final String term;
  final Category? category;
  final Mood? mood;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final title = (entry.title ?? '').trim();
    final snippet = SearchSnippet.build(content: entry.content, term: term);

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: theme.dividerColor),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(mood?.icon ?? '📝', style: const TextStyle(fontSize: 20)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            title.isEmpty ? '(untitled)' : title,
                            style: theme.textTheme.titleMedium,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (category != null) ...[
                          const SizedBox(width: 8),
                          CategoryChip(label: category!.name),
                        ],
                      ],
                    ),
                    if (snippet.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        snippet,
                        style: theme.textTheme.bodySmall,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    const SizedBox(height: 6),
                    Text(
                      '${DiaryDateFormat.shortDate(entry.entryDate)} · '
                      '${DiaryDateFormat.time(entry.createdAt)} · '
                      '${entry.wordCount} words',
                      style: theme.textTheme.labelSmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
