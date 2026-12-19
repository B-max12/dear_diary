import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/navigation_extensions.dart';
import '../../../core/routing/route_names.dart';
import '../../../core/theme_engine/sanctuary_theme_provider.dart';
import '../../../core/utils/date_format.dart';
import '../../../domain/entities/category.dart';
import '../../../domain/entities/diary_entry.dart';
import '../../../domain/entities/diary_statistics.dart';
import '../../../domain/entities/mood.dart';
import '../../../domain/services/statistics_calculator.dart';
import '../../providers/diary_screen_providers.dart';
import '../../providers/statistics_providers.dart';
import '../../widgets/app_error.dart';
import '../../widgets/app_loading.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/statistics_charts.dart';

const List<String> _monthShort = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// Statistics dashboard (spec §26–§29): metrics, activity, writing
/// time, mood & category distributions — all from local data.
class StatisticsScreen extends ConsumerWidget {
  const StatisticsScreen({super.key});

  Future<void> _pickCustomRange(
      BuildContext context, WidgetRef ref) async {
    final now = DateTime.now();
    final from = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(1900),
      lastDate: now.add(const Duration(days: 1)),
    );
    if (from == null || !context.mounted) return;
    final to = await showDatePicker(
      context: context,
      initialDate: from,
      firstDate: from,
      lastDate: now.add(const Duration(days: 1)),
    );
    if (to == null) return;
    ref.read(statisticsRangeProvider.notifier).setCustom(from, to);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selection = ref.watch(statisticsRangeProvider);
    final stats = ref.watch(statisticsProvider);
    final theme = Theme.of(context);

    // Display lookups (incl. soft-deleted) for distribution labels.
    final displayCategories = ref
            .watch(displayCategoriesProvider)
            .value ??
        const <Category>[];
    final displayMoods =
        ref.watch(displayMoodsProvider).value ?? const <Mood>[];
    final sanctuaryDef = ref.watch(activeSanctuaryThemeProvider);
    final atmosphere = ref.watch(sanctuaryAtmosphereProvider);
    final isNight = atmosphere.resolveIsNight(theme.brightness, DateTime.now());
    final useSanctuary = sanctuaryDef.id.usesSanctuaryChrome;
    final tokens = sanctuaryDef.tokensFor(isNight);

    return Scaffold(
      backgroundColor: useSanctuary ? tokens.background : null,
      appBar: AppBar(
        backgroundColor: useSanctuary ? tokens.surface : null,
        foregroundColor: useSanctuary ? tokens.textPrimary : null,
        leading: const AppBackButton(),
        title: Text(
          'Statistics',
          style: useSanctuary
              ? TextStyle(
                  fontFamily: sanctuaryDef.headingFontFamily ?? 'serif',
                  fontWeight: FontWeight.w700,
                )
              : null,
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh Statistics',
            onPressed: () {
              ref.invalidate(statisticsProvider);
              ref.invalidate(displayCategoriesProvider);
              ref.invalidate(displayMoodsProvider);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Statistics refreshed'),
                  duration: Duration(milliseconds: 900),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _RangeSelector(
              selection: selection,
              onRange: (range) => ref
                  .read(statisticsRangeProvider.notifier)
                  .setRange(range),
              onCustom: () => _pickCustomRange(context, ref),
            ),
            if (selection.range == StatisticsRange.custom &&
                selection.customFrom != null &&
                selection.customTo != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
                child: Text(
                  '${DiaryDateFormat.shortDate(selection.customFrom!)} to '
                  '${DiaryDateFormat.shortDate(selection.customTo!)}',
                  style: theme.textTheme.labelSmall,
                ),
              ),
            Expanded(
              child: stats.when(
                loading: () => const AppLoading(),
                error: (_, __) => AppError(
                  message: "Couldn't load your statistics.",
                  onRetry: () => ref.invalidate(statisticsProvider),
                ),
                data: (statistics) => _StatisticsBody(
                  statistics: statistics,
                  selection: selection,
                  categories: displayCategories,
                  moods: displayMoods,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Range selector (spec §29) ───────────────────────────────────

class _RangeSelector extends StatelessWidget {
  const _RangeSelector({
    required this.selection,
    required this.onRange,
    required this.onCustom,
  });

  final StatisticsRangeSelection selection;
  final ValueChanged<StatisticsRange> onRange;
  final VoidCallback onCustom;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    Widget chip(String label, StatisticsRange range) {
      final selected = selection.range == range;
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(
          label: Text(label),
          selected: selected,
          onSelected: (_) => onRange(range),
          selectedColor: theme.colorScheme.primary.withValues(alpha: 0.16),
        ),
      );
    }

    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
        children: [
          chip('This Week', StatisticsRange.week),
          chip('This Month', StatisticsRange.month),
          chip('This Year', StatisticsRange.year),
          chip('All Time', StatisticsRange.all),
          ChoiceChip(
            avatar: Icon(
              Icons.date_range_outlined,
              size: 16,
              color: theme.colorScheme.primary,
            ),
            label: const Text('Custom'),
            selected: selection.range == StatisticsRange.custom,
            onSelected: (_) => onCustom(),
            selectedColor: theme.colorScheme.primary.withValues(alpha: 0.16),
          ),
        ],
      ),
    );
  }
}

// ── Body ────────────────────────────────────────────────────────

class _StatisticsBody extends StatelessWidget {
  const _StatisticsBody({
    required this.statistics,
    required this.selection,
    required this.categories,
    required this.moods,
  });

  final DiaryStatistics statistics;
  final StatisticsRangeSelection selection;
  final List<Category> categories;
  final List<Mood> moods;

  @override
  Widget build(BuildContext context) {
    if (statistics.totalEntries == 0) {
      return const EmptyState(
        icon: Icons.insights_outlined,
        message:
            'No entries in this period.\nWrite something and your story will grow here.',
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 850;
        final metrics = _metrics();

        return SizedBox(
          width: constraints.maxWidth,
          height: constraints.maxHeight,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: constraints.maxWidth,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // 1. Metric Cards
                    if (isDesktop)
                      Row(
                        children: [
                          for (var i = 0; i < metrics.length; i++) ...[
                            if (i > 0) const SizedBox(width: 8),
                            Expanded(
                              child: _MetricCard(
                                icon: metrics[i].icon,
                                label: metrics[i].label,
                                value: metrics[i].value,
                              ),
                            ),
                          ],
                        ],
                      )
                    else ...[
                      Row(
                        children: [
                          for (var i = 0; i < 4; i++) ...[
                            if (i > 0) const SizedBox(width: 6),
                            Expanded(
                              child: _MetricCard(
                                icon: metrics[i].icon,
                                label: metrics[i].label,
                                value: metrics[i].value,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          for (var i = 4; i < metrics.length; i++) ...[
                            if (i > 4) const SizedBox(width: 6),
                            Expanded(
                              child: _MetricCard(
                                icon: metrics[i].icon,
                                label: metrics[i].label,
                                value: metrics[i].value,
                              ),
                            ),
                          ],
                          const SizedBox(width: 6),
                          const Spacer(),
                        ],
                      ),
                    ],

                    const SizedBox(height: 8),

                    // 2. Records
                    _RecordCards(statistics: statistics),

                    const SizedBox(height: 8),

                    // 3. Grid of Charts & Distributions
                    if (isDesktop)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: _ActivitySection(
                              statistics: statistics,
                              selection: selection,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _WritingTimeSection(
                              statistics: statistics,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _MoodSection(
                              statistics: statistics,
                              moods: moods,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _CategorySection(
                              statistics: statistics,
                              categories: categories,
                            ),
                          ),
                        ],
                      )
                    else ...[
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: _ActivitySection(
                              statistics: statistics,
                              selection: selection,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _WritingTimeSection(
                              statistics: statistics,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: _MoodSection(
                              statistics: statistics,
                              moods: moods,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _CategorySection(
                              statistics: statistics,
                              categories: categories,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  List<({IconData icon, String label, String value})> _metrics() {
    return [
      (
        icon: Icons.menu_book_outlined,
        label: 'Entries',
        value: '${statistics.totalEntries}',
      ),
      (
        icon: Icons.edit_note_outlined,
        label: 'Words',
        value: _compact(statistics.totalWords),
      ),
      (
        icon: Icons.calculate_outlined,
        label: 'Avg Words',
        value: '${statistics.averageWords.round()}',
      ),
      (
        icon: Icons.local_fire_department_outlined,
        label: 'Streak',
        value: '${statistics.currentStreak}d',
      ),
      (
        icon: Icons.emoji_events_outlined,
        label: 'Best Streak',
        value: '${statistics.longestStreak}d',
      ),
      (
        icon: Icons.photo_library_outlined,
        label: 'Photos',
        value: _compact(statistics.totalPhotos),
      ),
      (
        icon: Icons.mic_none_outlined,
        label: 'Voice Notes',
        value: _compact(statistics.totalAudios),
      ),
    ];
  }

  static String _compact(int value) {
    if (value >= 1000000) {
      return '${(value / 1000000).toStringAsFixed(1)}M';
    }
    if (value >= 10000) {
      return '${(value / 1000).toStringAsFixed(1)}k';
    }
    return '$value';
  }
}

// ── Metric card ─────────────────────────────────────────────────

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: theme.dividerColor.withValues(alpha: 0.6)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(icon, size: 16, color: theme.colorScheme.primary),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    label,
                    style: theme.textTheme.labelSmall?.copyWith(fontSize: 10.5),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 3),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                maxLines: 1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Longest / shortest entry ────────────────────────────────────

class _RecordCards extends StatelessWidget {
  const _RecordCards({required this.statistics});

  final DiaryStatistics statistics;

  @override
  Widget build(BuildContext context) {
    final longest = statistics.longestEntry;
    final shortest = statistics.shortestEntry;
    if (longest == null || shortest == null) return const SizedBox.shrink();

    final hasTwo = shortest.id != longest.id;

    if (hasTwo) {
      return Row(
        children: [
          Expanded(child: _EntryRecordCard(title: 'Longest Entry', entry: longest)),
          const SizedBox(width: 8),
          Expanded(child: _EntryRecordCard(title: 'Shortest Entry', entry: shortest)),
        ],
      );
    }
    return _EntryRecordCard(title: 'Longest Entry', entry: longest);
  }
}

class _EntryRecordCard extends StatelessWidget {
  const _EntryRecordCard({required this.title, required this.entry});

  final String title;
  final DiaryEntry entry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final entryTitle = (entry.title ?? '').trim();
    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: theme.dividerColor.withValues(alpha: 0.6)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => context.push(RouteNames.diaryEntryPath(entry.id)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(title, style: theme.textTheme.labelSmall?.copyWith(fontSize: 10, color: theme.colorScheme.primary)),
                    Text(
                      entryTitle.isEmpty ? '(untitled)' : entryTitle,
                      style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      '${DiaryDateFormat.shortDate(entry.entryDate)} · ${entry.wordCount} words',
                      style: theme.textTheme.bodySmall?.copyWith(fontSize: 10, color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, size: 16),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Activity Section ────────────────────────────────────────────

class _ActivitySection extends StatelessWidget {
  const _ActivitySection({
    required this.statistics,
    required this.selection,
  });

  final DiaryStatistics statistics;
  final StatisticsRangeSelection selection;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final spanDays = selection.range == StatisticsRange.custom
        ? (selection.customTo ?? DateTime.now())
            .difference(selection.customFrom ?? DateTime.now())
            .inDays
        : null;
    final useDaily = selection.range == StatisticsRange.week ||
        selection.range == StatisticsRange.month ||
        (spanDays != null && spanDays <= 62);

    final Map<String, int> counts =
        useDaily ? statistics.dailyCounts : statistics.monthlyCounts;
    final keys = counts.keys.toList()..sort();
    if (keys.isEmpty) return const SizedBox.shrink();

    final labels = <String>[];
    String? previousYear;
    for (var i = 0; i < keys.length; i++) {
      final key = keys[i];
      if (useDaily) {
        labels.add('${int.tryParse(key.substring(8, 10)) ?? key}');
      } else {
        final month = int.tryParse(key.substring(5, 7)) ?? 1;
        final year = key.substring(0, 4);
        var label = _monthShort[month - 1];
        if (previousYear != null && previousYear != year) {
          label = '$label ${year.substring(2)}';
        }
        previousYear = year;
        labels.add(label);
      }
    }

    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: theme.dividerColor.withValues(alpha: 0.6)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Activity', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                Text(
                  useDaily ? 'Daily' : 'Monthly',
                  style: theme.textTheme.labelSmall?.copyWith(fontSize: 10),
                ),
              ],
            ),
            const SizedBox(height: 6),
            SimpleBarChart(
              labels: labels,
              values: [for (final key in keys) counts[key]!],
              barColor: theme.colorScheme.primary,
              trackColor: theme.dividerColor.withValues(alpha: 0.3),
              labelColor: theme.textTheme.bodySmall?.color ?? Colors.grey,
              height: 75,
              labelEvery: keys.length > 14 ? (keys.length / 7).ceil() : 1,
            ),
          ],
        ),
      ),
    );
  }
}

// ── Writing Time Section ────────────────────────────────────────

class _WritingTimeSection extends StatelessWidget {
  const _WritingTimeSection({required this.statistics});

  final DiaryStatistics statistics;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    var peakHour = -1;
    var peakCount = -1;
    for (var hour = 0; hour < 24; hour++) {
      final count = statistics.entriesByHour[hour] ?? 0;
      if (count > peakCount) {
        peakCount = count;
        peakHour = hour;
      }
    }
    final hasData = peakCount > 0;

    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: theme.dividerColor.withValues(alpha: 0.6)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Writing Time', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                if (hasData)
                  Text(
                    'Peak $peakHour:00',
                    style: theme.textTheme.labelSmall?.copyWith(fontSize: 10, color: theme.colorScheme.primary),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            SimpleBarChart(
              labels: [for (var hour = 0; hour < 24; hour++) '$hour'],
              values: [
                for (var hour = 0; hour < 24; hour++)
                  statistics.entriesByHour[hour] ?? 0
              ],
              barColor: theme.colorScheme.secondary,
              trackColor: theme.dividerColor.withValues(alpha: 0.3),
              labelColor: theme.textTheme.bodySmall?.color ?? Colors.grey,
              height: 75,
              labelEvery: 6,
            ),
          ],
        ),
      ),
    );
  }
}

// ── Mood Section ────────────────────────────────────────────────

class _MoodSection extends StatelessWidget {
  const _MoodSection({required this.statistics, required this.moods});

  final DiaryStatistics statistics;
  final List<Mood> moods;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final entries = statistics.moodCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final maxCount = entries.isEmpty ? 0 : entries.first.value;
    final topEntries = entries.take(3).toList();

    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: theme.dividerColor.withValues(alpha: 0.6)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Moods', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            if (entries.isEmpty && statistics.entriesWithoutMood == 0)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12.0),
                child: Text('No mood data', style: theme.textTheme.bodySmall?.copyWith(fontSize: 11)),
              )
            else ...[
              for (final entry in topEntries)
                DistributionRow(
                  label: _moodName(moods, entry.key),
                  count: entry.value,
                  emoji: _moodEmoji(moods, entry.key),
                  fraction: maxCount == 0 ? 0 : entry.value / maxCount,
                  barColor: theme.colorScheme.primary,
                ),
              if (statistics.entriesWithoutMood > 0 && topEntries.length < 3)
                DistributionRow(
                  label: 'Unset',
                  count: statistics.entriesWithoutMood,
                  fraction: maxCount == 0 ? 0 : statistics.entriesWithoutMood / maxCount,
                  barColor: theme.dividerColor,
                ),
            ],
          ],
        ),
      ),
    );
  }

  String _moodName(List<Mood> moods, String id) {
    for (final mood in moods) {
      if (mood.id == id) return mood.name;
    }
    return 'Mood';
  }

  String? _moodEmoji(List<Mood> moods, String id) {
    for (final mood in moods) {
      if (mood.id == id) return mood.icon;
    }
    return null;
  }
}

// ── Category Section ────────────────────────────────────────────

class _CategorySection extends StatelessWidget {
  const _CategorySection({
    required this.statistics,
    required this.categories,
  });

  final DiaryStatistics statistics;
  final List<Category> categories;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final entries = statistics.categoryCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final maxCount = entries.isEmpty ? 0 : entries.first.value;
    final topEntries = entries.take(3).toList();

    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: theme.dividerColor.withValues(alpha: 0.6)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Categories', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            if (entries.isEmpty && statistics.entriesWithoutCategory == 0)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12.0),
                child: Text('No category data', style: theme.textTheme.bodySmall?.copyWith(fontSize: 11)),
              )
            else ...[
              for (final entry in topEntries)
                DistributionRow(
                  label: _categoryName(categories, entry.key),
                  count: entry.value,
                  fraction: maxCount == 0 ? 0 : entry.value / maxCount,
                  barColor: theme.colorScheme.primary,
                ),
              if (statistics.entriesWithoutCategory > 0 && topEntries.length < 3)
                DistributionRow(
                  label: 'Uncategorized',
                  count: statistics.entriesWithoutCategory,
                  fraction: maxCount == 0 ? 0 : statistics.entriesWithoutCategory / maxCount,
                  barColor: theme.dividerColor,
                ),
            ],
          ],
        ),
      ),
    );
  }

  String _categoryName(List<Category> categories, String id) {
    for (final category in categories) {
      if (category.id == id) return category.name;
    }
    return 'Category';
  }
}
