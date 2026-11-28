import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';

import '../../../core/utils/date_format.dart';
import '../../../core/utils/date_iso.dart';
import '../../../core/utils/month_grid.dart';
import '../../../domain/entities/calendar_day.dart';
import '../../../domain/entities/mood.dart';
import '../../providers/calendar_providers.dart';
import '../../providers/diary_screen_providers.dart';
import '../../providers/google_providers.dart';
import '../../providers/lookup_providers.dart';
import '../../widgets/app_error.dart';
import '../../widgets/app_loading.dart';
import '../../widgets/calendar_day_cell.dart';
import '../../widgets/day_details_panel.dart';

/// Diary activity calendar (spec §12–§14).
///
/// Desktop → calendar + persistent day panel.
/// Mobile  → calendar + bottom sheet on date tap.
class CalendarScreen extends ConsumerWidget {
  const CalendarScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Ensures default moods exist (for mood icons).
    ref.watch(lookupSeedingProvider);

    final month = ref.watch(calendarMonthProvider);
    final days = ref.watch(calendarDaysProvider);
    final selected = ref.watch(calendarSelectedDateProvider);
    final moods = ref.watch(moodsProvider).value ?? const <Mood>[];

    // Trigger Google Calendar fetch for the visible month on open / month change.
    final monthGoogleEvents = ref.watch(calendarMonthGoogleEventsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Calendar'),
        actions: [
          if (monthGoogleEvents.isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else
            IconButton(
              tooltip: 'Sync with Google Calendar',
              icon: const Icon(Icons.sync_rounded),
              onPressed: () {
                ref.invalidate(calendarMonthGoogleEventsProvider);
                ref.invalidate(googleCalendarEventsProvider);
              },
            ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final wide =
              constraints.maxWidth >= AppConstants.desktopBreakpoint;

          final calendar = _CalendarBoard(
            month: month,
            days: days,
            moods: moods,
            selected: selected,
            onSelect: (date) {
              ref.read(calendarSelectedDateProvider.notifier).select(date);
              if (!wide) _showDaySheet(context, date);
            },
            onPreviousMonth: () => _changeMonth(ref, -1),
            onNextMonth: () => _changeMonth(ref, 1),
            onToday: () {
              final now = DateTime.now();
              ref
                  .read(calendarMonthProvider.notifier)
                  .setMonth(DateTime(now.year, now.month));
              ref
                  .read(calendarSelectedDateProvider.notifier)
                  .select(DateTime(now.year, now.month, now.day));
            },
          );

          if (!wide) return calendar;

          return Row(
            children: [
              Expanded(child: calendar),
              VerticalDivider(
                width: 1,
                thickness: 1,
                color: Theme.of(context).dividerColor,
              ),
              SizedBox(
                width: 360,
                child: selected == null
                    ? const _NoSelectionHint()
                    : DayDetailsPanel(date: selected),
              ),
            ],
          );
        },
      ),
    );
  }

  void _changeMonth(WidgetRef ref, int delta) {
    ref.read(calendarMonthProvider.notifier).addMonths(delta);
  }

  Future<void> _showDaySheet(BuildContext context, DateTime date) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(sheetContext).size.height * 0.7,
          child: DayDetailsPanel(
            date: date,
            onClose: () => Navigator.of(sheetContext).pop(),
          ),
        ),
      ),
    );
  }
}

class _CalendarBoard extends StatelessWidget {
  const _CalendarBoard({
    required this.month,
    required this.days,
    required this.moods,
    required this.selected,
    required this.onSelect,
    required this.onPreviousMonth,
    required this.onNextMonth,
    required this.onToday,
  });

  final DateTime month;
  final AsyncValue<List<CalendarDay>> days;
  final List<Mood> moods;
  final DateTime? selected;
  final ValueChanged<DateTime> onSelect;
  final VoidCallback onPreviousMonth;
  final VoidCallback onNextMonth;
  final VoidCallback onToday;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cells = MonthGrid.cells(month.year, month.month);
    final now = DateTime.now();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Month navigation ────────────────────────────────────
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left),
                onPressed: onPreviousMonth,
              ),
              Expanded(
                child: Center(
                  child: Text(
                    DiaryDateFormat.monthYear(month),
                    style: theme.textTheme.titleLarge,
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right),
                onPressed: onNextMonth,
              ),
            ],
          ),
          Center(
            child: TextButton(onPressed: onToday, child: const Text('Today')),
          ),
          const SizedBox(height: 8),

          // ── Weekday header (Monday-first) ───────────────────────
          Row(
            children: [
              for (final label in MonthGrid.weekdayLabels)
                Expanded(
                  child: Center(
                    child: Text(label, style: theme.textTheme.labelSmall),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),

          // ── Day grid ────────────────────────────────────
          days.when(
            loading: () => const AppLoading(),
            error: (_, __) =>
                const AppError(message: "Couldn't load calendar."),
            data: (dayList) {
              final byDate = <String, CalendarDay>{
                for (final day in dayList) DateIso.format(day.date): day,
              };
              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate:
                    const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  childAspectRatio: 1,
                  mainAxisSpacing: 4,
                  crossAxisSpacing: 4,
                ),
                itemCount: cells.length,
                itemBuilder: (context, index) {
                  final date = cells[index];
                  if (date == null) return const SizedBox.shrink();

                  final day = byDate[DateIso.format(date)];
                  final isToday = date.year == now.year &&
                      date.month == now.month &&
                      date.day == now.day;
                  final isSelected = selected != null &&
                      date.year == selected!.year &&
                      date.month == selected!.month &&
                      date.day == selected!.day;

                  return CalendarDayCell(
                    key: ValueKey('dd-cal-${DateIso.format(date)}'),
                    date: date,
                    day: day,
                    mood: moodById(moods, day?.moodId),
                    isToday: isToday,
                    isSelected: isSelected,
                    onTap: () => onSelect(date),
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }
}

class _NoSelectionHint extends StatelessWidget {
  const _NoSelectionHint();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.touch_app_outlined,
                size: 40, color: theme.colorScheme.primary),
            const SizedBox(height: 12),
            Text(
              'Select a day to see its memories.',
              style: theme.textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
