import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/date_format.dart';
import '../../../core/utils/date_iso.dart';
import '../../../core/utils/time_of_day_format.dart';
import '../../../domain/entities/routine_completion.dart';
import '../../../domain/entities/routine_task.dart';
import '../../../domain/services/routine_calendar.dart';
import '../../providers/routine_providers.dart';
import '../../providers/streak_providers.dart';
import '../../widgets/app_error.dart';
import '../../widgets/app_loading.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/life_score_gauge.dart';
import '../../widgets/routine_task_sheet.dart';
import '../../widgets/streak_flame_badge.dart';

/// Monthly Routine (spec §31–§34): month navigation, day strip with
/// daily progress, per-date checkboxes (reset daily, duplicate-proof),
/// monthly completion percentages + per-task streaks.
class RoutineScreen extends ConsumerWidget {
  const RoutineScreen({super.key});

  void _openSheet(BuildContext context, RoutineTask? existing) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => RoutineTaskSheet(existing: existing),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasksAsync = ref.watch(routineTasksProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Routine'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: Center(
              child: StreakFlameBadge(status: ref.watch(streakStatusProvider)),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openSheet(context, null),
        icon: const Icon(Icons.add),
        label: const Text('New Task'),
      ),
      body: SafeArea(
        child: tasksAsync.when(
          loading: () => const AppLoading(),
          error: (_, __) => AppError(
            message: "Couldn't load your routine.",
            onRetry: () => ref.invalidate(routineTasksProvider),
          ),
          data: (tasks) {
            if (tasks.isEmpty) {
              return const EmptyState(
                icon: Icons.checklist_outlined,
                message:
                    'No routine yet.\nBuild your day, one habit at a time.',
              );
            }
            return const _RoutineBody();
          },
        ),
      ),
    );
  }
}

class _RoutineBody extends ConsumerWidget {
  const _RoutineBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasks = ref.watch(routineTasksProvider).value ?? const <RoutineTask>[];
    final completions =
        ref.watch(routineCompletionsProvider).value ?? const <RoutineCompletion>[];
    final selectedDate = ref.watch(routineSelectedDateProvider);
    final today = DateTime.now();

    // taskId → set of ISO dates with completed = true.
    final completedByTask = <String, Set<String>>{};
    // ISO date → count of completed tasks.
    final completedCountByDate = <String, int>{};
    for (final completion in completions) {
      if (!completion.completed) continue;
      final iso = DateIso.format(completion.date);
      completedByTask
          .putIfAbsent(completion.taskId, () => <String>{})
          .add(iso);
      completedCountByDate[iso] = (completedCountByDate[iso] ?? 0) + 1;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _MonthHeader(selectedDate: selectedDate),
        _DayStrip(
          tasks: tasks,
          completedCountByDate: completedCountByDate,
          selectedDate: selectedDate,
          today: today,
        ),
        const Divider(height: 1),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 96),
            children: [
              _DateSummary(
                tasks: tasks,
                selectedDate: selectedDate,
                completedCountByDate: completedCountByDate,
                completions: completions,
              ),
              const SizedBox(height: 8),
              for (final task in tasks)
                _TaskTile(
                  task: task,
                  selectedDate: selectedDate,
                  completions: completions,
                ),
              const SizedBox(height: 24),
              _MonthStats(
                tasks: tasks,
                completedByTask: completedByTask,
                year: selectedDate.year,
                month: selectedDate.month,
                today: today,
              ),
              const SizedBox(height: 24),
              LifeScoreGauge(breakdown: ref.watch(lifeScoreProvider)),
            ],
          ),
        ),
      ],
    );
  }
}

// ── Month header ────────────────────────────────────────────────

class _MonthHeader extends ConsumerWidget {
  const _MonthHeader({required this.selectedDate});

  final DateTime selectedDate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.chevron_left),
            onPressed: () => _changeMonth(ref, -1),
          ),
          Expanded(
            child: Center(
              child: Text(
                DiaryDateFormat.monthYear(selectedDate),
                style: theme.textTheme.titleLarge,
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.chevron_right),
            onPressed: () => _changeMonth(ref, 1),
          ),
          TextButton(
            onPressed: () {
              final now = DateTime.now();
              ref.read(routineSelectedDateProvider.notifier).setDate(
                  DateTime(now.year, now.month, now.day));
            },
            child: const Text('Today'),
          ),
        ],
      ),
    );
  }

  void _changeMonth(WidgetRef ref, int delta) {
    final current = ref.read(routineSelectedDateProvider);
    ref.read(routineSelectedDateProvider.notifier).setDate(
        DateTime(current.year, current.month + delta, 1));
  }
}

// ── Day strip (spec §12-style indicators for routines) ───────────

class _DayStrip extends ConsumerWidget {
  const _DayStrip({
    required this.tasks,
    required this.completedCountByDate,
    required this.selectedDate,
    required this.today,
  });

  final List<RoutineTask> tasks;
  final Map<String, int> completedCountByDate;
  final DateTime selectedDate;
  final DateTime today;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final daysInMonth =
        DateTime(selectedDate.year, selectedDate.month + 1, 0).day;

    return SizedBox(
      height: 64,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        itemCount: daysInMonth,
        itemBuilder: (context, index) {
          final day = index + 1;
          final date = DateTime(selectedDate.year, selectedDate.month, day);
          final iso = DateIso.format(date);
          final isSelected = date.year == selectedDate.year &&
              date.month == selectedDate.month &&
              date.day == selectedDate.day;
          final isToday = date.year == today.year &&
              date.month == today.month &&
              date.day == today.day;

          final activeCount = tasks
              .where((task) =>
                  RoutineCalendar.isScheduledOnDate(task, date) &&
                  task.enabled)
              .length;
          final doneCount = completedCountByDate[iso] ?? 0;
          final allDone = activeCount > 0 && doneCount >= activeCount;

          return GestureDetector(
            onTap: () => ref
                .read(routineSelectedDateProvider.notifier)
                .setDate(date),
            child: Container(
              width: 44,
              margin: const EdgeInsets.symmetric(horizontal: 3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                color: isSelected
                    ? theme.colorScheme.primary.withValues(alpha: 0.16)
                    : null,
                border: isToday
                    ? Border.all(
                        color: theme.colorScheme.primary, width: 1.4)
                    : null,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('$day',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: isToday ? FontWeight.w700 : null,
                      )),
                  const SizedBox(height: 4),
                  Container(
                    width: allDone ? 10 : 6,
                    height: allDone ? 10 : 6,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: doneCount > 0
                          ? theme.colorScheme.primary
                          : theme.dividerColor,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

// ── Selected date summary (spec §33: daily list) ─────────────────

class _DateSummary extends StatelessWidget {
  const _DateSummary({
    required this.tasks,
    required this.selectedDate,
    required this.completedCountByDate,
    required this.completions,
  });

  final List<RoutineTask> tasks;
  final DateTime selectedDate;
  final Map<String, int> completedCountByDate;
  final List<RoutineCompletion> completions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final iso = DateIso.format(selectedDate);

    final activeCount = tasks
        .where((task) =>
            RoutineCalendar.isScheduledOnDate(task, selectedDate) &&
            task.enabled)
        .length;
    final doneCount =
        (completedCountByDate[iso] ?? 0).clamp(0, activeCount);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(DiaryDateFormat.longDate(selectedDate),
            style: theme.textTheme.titleMedium),
        const SizedBox(height: 4),
        if (activeCount == 0)
          Text('Nothing scheduled for this day.',
              style: theme.textTheme.bodySmall)
        else ...[
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: activeCount == 0 ? 0 : doneCount / activeCount,
                    minHeight: 6,
                    backgroundColor: theme.dividerColor,
                    valueColor: AlwaysStoppedAnimation<Color>(
                        theme.colorScheme.primary),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '$doneCount of $activeCount done'
                ' · ${(doneCount * 100 ~/ activeCount)}%',
                style: theme.textTheme.labelMedium,
              ),
            ],
          ),
        ],
        const SizedBox(height: 12),
      ],
    );
  }
}

// ── Task tile (checkbox resets daily — spec §33) ──────────────────

class _TaskTile extends ConsumerWidget {
  const _TaskTile({
    required this.task,
    required this.selectedDate,
    required this.completions,
  });

  final RoutineTask task;
  final DateTime selectedDate;
  final List<RoutineCompletion> completions;

  RoutineCompletion? get _completion {
    final iso = DateIso.format(selectedDate);
    for (final completion in completions) {
      if (completion.taskId == task.id &&
          DateIso.format(completion.date) == iso) {
        return completion;
      }
    }
    return null;
  }

  Future<void> _toggle(WidgetRef ref) async {
    await ref.read(routineRepositoryProvider).toggle(
          task.id,
          selectedDate,
        );
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Delete "${task.title}"?'),
        content: const Text(
            'The task disappears from your routine. Past completion '
            'history stays in your records.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(routineRepositoryProvider).deleteTask(task.id);
    } on Exception {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not delete the task.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheduled =
        RoutineCalendar.isScheduledOnDate(task, selectedDate);
    final interactive = scheduled && task.enabled;
    final done = _completion?.completed ?? false;

    final timeDisplay = DiaryTimeFormat.display(task.timeOfDay);
    final repeatLabel =
        task.repeatRule == 'weekdays' ? 'Weekdays' : 'Every day';

    final subtitle = [
      if (timeDisplay != null) timeDisplay,
      if ((task.description ?? '').isNotEmpty) task.description!,
      if (!task.enabled)
        'Paused'
      else if (!scheduled)
        'Not scheduled ($repeatLabel)'
      else
        repeatLabel,
    ].join(' · ');

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 8),
      color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: theme.dividerColor),
      ),
      child: Opacity(
        opacity: interactive ? 1 : 0.55,
        child: CheckboxListTile(
          value: interactive ? done : false,
          onChanged: interactive ? (_) => _toggle(ref) : null,
          controlAffinity: ListTileControlAffinity.leading,
          title: Text(task.title, style: theme.textTheme.titleSmall),
          subtitle: Text(subtitle,
              maxLines: 1, overflow: TextOverflow.ellipsis),
          secondary: PopupMenuButton<String>(
            onSelected: (value) async {
              switch (value) {
                case 'edit':
                  showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    showDragHandle: true,
                    builder: (sheetContext) =>
                        RoutineTaskSheet(existing: task),
                  );
                case 'toggle-enabled':
                  await ref.read(routineRepositoryProvider).updateTask(
                        task.copyWith(
                            enabled: !task.enabled,
                            updatedAt: DateTime.now()),
                      );
                case 'delete':
                  await _delete(context, ref);
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(
                  value: 'edit', child: Text('Edit')),
              PopupMenuItem(
                value: 'toggle-enabled',
                child: Text(task.enabled ? 'Pause' : 'Resume'),
              ),
              const PopupMenuItem(
                  value: 'delete', child: Text('Delete')),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Monthly stats (spec §34: completion % + streaks) ─────────────

class _MonthStats extends StatelessWidget {
  const _MonthStats({
    required this.tasks,
    required this.completedByTask,
    required this.year,
    required this.month,
    required this.today,
  });

  final List<RoutineTask> tasks;
  final Map<String, Set<String>> completedByTask;
  final int year;
  final int month;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('${DiaryDateFormat.monthYear(DateTime(year, month))} Overview',
            style: theme.textTheme.titleMedium),
        const SizedBox(height: 4),
        Text('Completion by task (eligible days'
            '${year == today.year && month == today.month ? ' so far' : ''})',
            style: theme.textTheme.labelSmall),
        const SizedBox(height: 8),
        for (final task in tasks)
          _TaskStat(
            task: task,
            completedIso:
                completedByTask[task.id] ?? const <String>{},
            year: year,
            month: month,
            today: today,
          ),
      ],
    );
  }
}

class _TaskStat extends StatelessWidget {
  const _TaskStat({
    required this.task,
    required this.completedIso,
    required this.year,
    required this.month,
    required this.today,
  });

  final RoutineTask task;
  final Set<String> completedIso;
  final int year;
  final int month;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final stats =
        RoutineCalendar.monthlyStats(task, completedIso, year, month, today);
    final streak = RoutineCalendar.taskStreak(task, completedIso, today);
    final percent = stats.eligible > 0
        ? (stats.completed * 100 ~/ stats.eligible)
        : null;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  task.title,
                  style: theme.textTheme.bodyMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (streak > 0) ...[
                Text('🔥 $streak ${streak == 1 ? 'day' : 'days'}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.bold,
                    )),
                const SizedBox(width: 8),
              ],
              Text(
                stats.eligible > 0
                    ? '${stats.completed}/${stats.eligible} ($percent%)'
                    : '0%',
                style: theme.textTheme.labelMedium,
              ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: stats.eligible > 0 ? stats.completed / stats.eligible : 0.0,
              minHeight: 6,
              backgroundColor: theme.dividerColor,
              valueColor: AlwaysStoppedAnimation<Color>(theme.colorScheme.primary),
            ),
          ),
        ],
      ),
    );
  }
}
