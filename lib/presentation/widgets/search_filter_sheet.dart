import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/date_format.dart';
import '../providers/diary_screen_providers.dart';
import '../providers/search_providers.dart';

String _triKey(bool? v) => switch (v) { true => 'yes', false => 'no', null => 'any' };
bool? _triFromKey(String k) => switch (k) { 'yes' => true, 'no' => false, _ => null };

/// Search filters (spec §66): category, mood, inclusive date range,
/// has-photo / has-audio tri-states. Changes write through instantly —
/// results behind the sheet update live.
class SearchFilterSheet extends ConsumerWidget {
  const SearchFilterSheet({super.key});

  Future<void> _pickDate(
    BuildContext context,
    WidgetRef ref, {
    required bool isFrom,
    DateTime? current,
  }) async {
    final notifier = ref.read(searchQueryProvider.notifier);
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: current ?? now,
      firstDate: DateTime(1900),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (picked == null) return;
    if (isFrom) {
      notifier.setDateFrom(picked);
    } else {
      notifier.setDateTo(picked);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final query = ref.watch(searchQueryProvider);
    final notifier = ref.read(searchQueryProvider.notifier);

    // Active items only — soft-deleted categories/moods are never
    // offered as filter choices (Task 07 semantics).
    final categories =
        ref.watch(categoriesProvider).value ?? const [];
    final moods = ref.watch(moodsProvider).value ?? const [];

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child:
                        Text('Filters', style: theme.textTheme.titleLarge),
                  ),
                  TextButton(
                    onPressed:
                        query.hasFilters ? notifier.clearFilters : null,
                    child: const Text('Clear All'),
                  ),
                ],
              ),

              // ── Category ─────────────────────────────────────────
              Text('Category', style: theme.textTheme.labelLarge),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: query.categoryId != null &&
                        categories.any((c) => c.id == query.categoryId)
                    ? query.categoryId
                    : '',
                items: [
                  const DropdownMenuItem(
                      value: '', child: Text('Any category')),
                  for (final category in categories)
                    DropdownMenuItem(
                      value: category.id,
                      child: Text(category.name,
                          overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (value) =>
                    notifier.setCategory(value == '' ? null : value),
                decoration:
                    const InputDecoration(isDense: true, hintText: 'Category'),
              ),
              const SizedBox(height: 16),

              // ── Mood ─────────────────────────────────────────────
              Text('Mood', style: theme.textTheme.labelLarge),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: query.moodId != null &&
                        moods.any((m) => m.id == query.moodId)
                    ? query.moodId
                    : '',
                items: [
                  const DropdownMenuItem(value: '', child: Text('Any mood')),
                  for (final mood in moods)
                    DropdownMenuItem(
                      value: mood.id,
                      child: Text('${mood.icon}  ${mood.name}'),
                    ),
                ],
                onChanged: (value) =>
                    notifier.setMood(value == '' ? null : value),
                decoration:
                    const InputDecoration(isDense: true, hintText: 'Mood'),
              ),
              const SizedBox(height: 20),

              // ── Date range (inclusive) ────────────────────────────
              Text('Date Range', style: theme.textTheme.labelLarge),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickDate(context, ref,
                          isFrom: true, current: query.dateFrom),
                      icon: const Icon(Icons.calendar_today_outlined,
                          size: 16),
                      label: Text(query.dateFrom == null
                          ? 'From'
                          : DiaryDateFormat.shortDate(query.dateFrom!)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickDate(context, ref,
                          isFrom: false, current: query.dateTo),
                      icon: const Icon(Icons.calendar_today_outlined,
                          size: 16),
                      label: Text(query.dateTo == null
                          ? 'To'
                          : DiaryDateFormat.shortDate(query.dateTo!)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // ── Photos (tri-state) ────────────────────────────────
              Text('Photos', style: theme.textTheme.labelLarge),
              const SizedBox(height: 8),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'any', label: Text('Any')),
                  ButtonSegment(value: 'yes', label: Text('Has Photo')),
                  ButtonSegment(value: 'no', label: Text('No Photo')),
                ],
                selected: {_triKey(query.hasPhoto)},
                onSelectionChanged: (selection) =>
                    notifier.setHasPhoto(_triFromKey(selection.first)),
              ),
              const SizedBox(height: 16),

              // ── Audio (tri-state) ─────────────────────────────────
              Text('Audio', style: theme.textTheme.labelLarge),
              const SizedBox(height: 8),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'any', label: Text('Any')),
                  ButtonSegment(value: 'yes', label: Text('Has Audio')),
                  ButtonSegment(value: 'no', label: Text('No Audio')),
                ],
                selected: {_triKey(query.hasAudio)},
                onSelectionChanged: (selection) =>
                    notifier.setHasAudio(_triFromKey(selection.first)),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Done'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
