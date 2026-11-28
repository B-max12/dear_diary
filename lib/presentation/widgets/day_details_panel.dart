import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/route_names.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/utils/date_iso.dart';
import '../../../domain/entities/category.dart';
import '../../../domain/entities/google_calendar_event.dart';
import '../../../domain/entities/mood.dart';
import '../../../services/google/google_calendar_service.dart';
import '../providers/calendar_providers.dart';
import '../providers/diary_screen_providers.dart';
import '../providers/google_providers.dart';
import 'app_error.dart';
import 'app_loading.dart';
import 'calendar_day_cell.dart';
import 'empty_state.dart';
import 'entry_card.dart';


/// Details for one calendar date: its entries, or the "missing day"
/// invitation (spec §13, §14). Used as the desktop side panel AND
/// inside the mobile bottom sheet.
class DayDetailsPanel extends ConsumerWidget {
  const DayDetailsPanel({super.key, required this.date, this.onClose});

  final DateTime date;
  final VoidCallback? onClose;

  /// entry_date = the SELECTED date (possibly an old one) — spec §14.
  void _writeAboutThisDay(BuildContext context) {
    context.push('${RouteNames.diaryNew}?date=${DateIso.format(date)}');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final entries = ref.watch(selectedDayEntriesProvider);
    // Including soft-deleted items — resolution only (Task 07).
    final categories =
        ref.watch(displayCategoriesProvider).value ?? const <Category>[];
    final moods =
        ref.watch(displayMoodsProvider).value ?? const <Mood>[];

    final isGoogleSignedIn = ref.watch(isGoogleSignedInProvider).value ?? false;
    final dayRange = DateTimeRange(
      start: DateTime(date.year, date.month, date.day),
      end: DateTime(date.year, date.month, date.day, 23, 59, 59),
    );
    final googleEvents = isGoogleSignedIn
        ? (ref.watch(googleCalendarEventsProvider(dayRange)).value ?? const [])
        : const [];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 8, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  DiaryDateFormat.longDate(date),
                  style: theme.textTheme.titleMedium,
                ),
              ),
              if (onClose != null)
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: onClose,
                ),
            ],
          ),
        ),
        if (isGoogleSignedIn) ...[
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFF4285F4).withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: const Color(0xFF4285F4).withValues(alpha: 0.2),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.calendar_today_rounded,
                      size: 14,
                      color: Color(0xFF4285F4),
                    ),
                    const SizedBox(width: 6),
                    const Expanded(
                      child: Text(
                        'Google Calendar Events',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF4285F4),
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: () => _showEventDialog(context, ref, dayRange),
                      borderRadius: BorderRadius.circular(6),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.add, size: 14, color: Color(0xFF4285F4)),
                            SizedBox(width: 2),
                            Text(
                              'Add',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF4285F4),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                if (googleEvents.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: Text(
                      'No Google Calendar events on this day.',
                      style: TextStyle(fontSize: 12, color: Colors.black54),
                    ),
                  )
                else ...[
                  const SizedBox(height: 6),
                  for (final gEvent in googleEvents)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '• ${gEvent.title} (${gEvent.isAllDay ? "All day" : DiaryDateFormat.time(gEvent.startTime)})',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            iconSize: 16,
                            tooltip: 'Edit event',
                            icon: const Icon(Icons.edit_outlined),
                            onPressed: () => _showEventDialog(
                              context,
                              ref,
                              dayRange,
                              existing: gEvent,
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            iconSize: 16,
                            tooltip: 'Delete event',
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () async {
                              final ok = await GoogleCalendarService.instance
                                  .deleteEvent(gEvent.id);
                              if (ok) {
                                ref.invalidate(
                                  googleCalendarEventsProvider(dayRange),
                                );
                                ref.invalidate(
                                  calendarMonthGoogleEventsProvider,
                                );
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                ],
              ],
            ),
          ),
        ],
        const Divider(height: 1),
        Flexible(
          child: entries.when(
            loading: () => const AppLoading(),
            error: (_, __) => AppError(
              message: "Couldn't load this day's entries.",
              onRetry: () => ref.invalidate(selectedDayEntriesProvider),
            ),
            data: (list) {
              // ── Missing Day feature (spec §14) ───────────────────
              if (list.isEmpty) {
                return EmptyState(
                  icon: Icons.edit_note_outlined,
                  message: "You didn't write anything on this day.\n"
                      'Would you like to add a memory?',
                  actionLabel: 'Write About This Day',
                  onAction: () => _writeAboutThisDay(context),
                );
              }
              return ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                children: [
                  for (final entry in list)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: EntryCard(
                        entry: entry,
                        category: _categoryOf(categories, entry.categoryId),
                        mood: _moodOf(moods, entry.moodId),
                        onTap: () =>
                            context.push(RouteNames.diaryEntryPath(entry.id)),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
        // Multiple entries per day are allowed (spec §11) — always offer
        // to add one more for this date.
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: OutlinedButton.icon(
            onPressed: () => _writeAboutThisDay(context),
            icon: const Icon(Icons.add),
            label: const Text('Add Entry for This Day'),
          ),
        ),
      ],
    );
  }

  Future<void> _showEventDialog(
    BuildContext context,
    WidgetRef ref,
    DateTimeRange dayRange, {
    GoogleCalendarEvent? existing,
  }) async {
    final titleController = TextEditingController(text: existing?.title ?? '');
    final descController = TextEditingController(
      text: existing?.description ?? '',
    );

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          existing == null ? 'New Google Calendar Event' : 'Edit Event',
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleController,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Title'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: descController,
              decoration: const InputDecoration(
                labelText: 'Description (optional)',
              ),
              maxLines: 2,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(existing == null ? 'Create' : 'Save'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    final title = titleController.text.trim();
    if (title.isEmpty) return;

    final start = existing?.startTime ??
        DateTime(date.year, date.month, date.day, 9, 0);
    final end = existing?.endTime ?? start.add(const Duration(hours: 1));
    final desc = descController.text.trim().isEmpty
        ? null
        : descController.text.trim();

    if (existing != null && existing.id.isNotEmpty) {
      await GoogleCalendarService.instance.updateEvent(
        eventId: existing.id,
        title: title,
        description: desc,
        startTime: start,
        endTime: end,
      );
    } else {
      await GoogleCalendarService.instance.syncDiaryReminder(
        localRecordId: 'diary_day_${DateIso.format(date)}_${title.toLowerCase()}',
        title: title,
        description: desc,
        startTime: start,
        endTime: end,
      );
    }

    ref.invalidate(googleCalendarEventsProvider(dayRange));
    ref.invalidate(calendarMonthGoogleEventsProvider);
  }
}

Category? _categoryOf(List<Category> categories, String? id) {
  if (id == null) return null;
  for (final category in categories) {
    if (category.id == id) return category;
  }
  return null;
}

Mood? _moodOf(List<Mood> moods, String? id) => moodById(moods, id);
