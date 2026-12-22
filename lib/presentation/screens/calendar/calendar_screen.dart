import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/routing/route_names.dart';
import '../../../core/theme_engine/sanctuary_theme_provider.dart';
import '../../../core/theme_engine/sanctuary_theme_tokens.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/utils/date_iso.dart';
import '../../../core/utils/month_grid.dart';
import '../../../domain/entities/calendar_day.dart';
import '../../../domain/entities/diary_entry.dart';
import '../../../domain/entities/mood.dart';
import '../../../services/ai/chat/safina_date_query_parser.dart';
import '../../providers/calendar_providers.dart';
import '../../providers/customization_providers.dart';
import '../../providers/diary_screen_providers.dart';
import '../../providers/google_providers.dart';
import '../../providers/lookup_providers.dart';
import '../../widgets/app_error.dart';
import '../../widgets/app_loading.dart';
import '../../widgets/calendar_day_cell.dart';
import '../../widgets/day_details_panel.dart';
import 'calendar_month_art.dart';

/// Diary activity calendar (Section 05 & all 5 Sanctuary Calendar panels):
///
/// - Mobile: Renders theme-faithful month grid with inline Stories immediately
///   below the grid for the selected local date (no blocking bottom sheet).
/// - Desktop: Month grid + persistent side DayDetailsPanel.
/// - Discards stale async results on rapid date taps via date-keyed streams.
/// - Never creates drafts automatically on empty days or exposes locked text.
class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _changeMonth(int delta) {
    ref.read(calendarMonthProvider.notifier).addMonths(delta);
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(lookupSeedingProvider);

    final month = ref.watch(calendarMonthProvider);
    final days = ref.watch(calendarDaysProvider);
    final selected = ref.watch(calendarSelectedDateProvider) ??
        DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
    final moods = ref.watch(displayMoodsProvider).value ?? const <Mood>[];
    final monthGoogleEvents = ref.watch(calendarMonthGoogleEventsProvider);

    final sanctuaryDef = ref.watch(activeSanctuaryThemeProvider);
    final atmosphere = ref.watch(sanctuaryAtmosphereProvider);
    final custom = ref.watch(appCustomizationsProvider);
    final isNight = atmosphere.resolveIsNight(
      Theme.of(context).brightness,
      DateTime.now(),
    );
    final useSanctuary = sanctuaryDef.id.usesSanctuaryChrome;
    final tokens = sanctuaryDef.tokensFor(isNight);
    final reduceBlur = custom.reduceDynamicBlur || custom.effectiveLiteMode;

    return Scaffold(
      key: ValueKey('calendar_screen_${sanctuaryDef.id.name}'),
      backgroundColor: useSanctuary ? tokens.background : null,
      appBar: useSanctuary
          ? null
          : AppBar(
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
          final wide = constraints.maxWidth >= AppConstants.desktopBreakpoint;

          final calendarContent = _CalendarWithInlineStories(
            scrollController: _scrollController,
            month: month,
            days: days,
            moods: moods,
            selected: selected,
            showInlineStories: !wide,
            sanctuaryDef: useSanctuary ? sanctuaryDef : null,
            tokens: tokens,
            isNight: isNight,
            reduceBlur: reduceBlur,
            onSelect: (date) {
              ref.read(calendarSelectedDateProvider.notifier).select(date);
            },
            onPreviousMonth: () => _changeMonth(-1),
            onNextMonth: () => _changeMonth(1),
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

          if (!wide) return calendarContent;

          return Row(
            children: [
              Expanded(child: calendarContent),
              VerticalDivider(
                width: 1,
                thickness: 1,
                color: Theme.of(context).dividerColor,
              ),
              SizedBox(
                width: 360,
                child: DayDetailsPanel(date: selected),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _CalendarWithInlineStories extends ConsumerWidget {
  const _CalendarWithInlineStories({
    required this.scrollController,
    required this.month,
    required this.days,
    required this.moods,
    required this.selected,
    required this.showInlineStories,
    required this.sanctuaryDef,
    required this.tokens,
    required this.isNight,
    required this.reduceBlur,
    required this.onSelect,
    required this.onPreviousMonth,
    required this.onNextMonth,
    required this.onToday,
  });

  final ScrollController scrollController;
  final DateTime month;
  final AsyncValue<List<CalendarDay>> days;
  final List<Mood> moods;
  final DateTime selected;
  final bool showInlineStories;
  final SanctuaryThemeDefinition? sanctuaryDef;
  final SanctuaryColorTokens tokens;
  final bool isNight;
  final bool reduceBlur;
  final ValueChanged<DateTime> onSelect;
  final VoidCallback onPreviousMonth;
  final VoidCallback onNextMonth;
  final VoidCallback onToday;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cells = MonthGrid.cells(month.year, month.month);
    final now = DateTime.now();
    final selectedNormalized = DateTime(selected.year, selected.month, selected.day);
    final dayEntriesAsync = ref.watch(entriesForDateProvider(selectedNormalized));
    final moodMap = {for (final m in moods) m.id: m};
    final def = sanctuaryDef;

    Widget wrapSurface(Widget child, {EdgeInsetsGeometry? padding}) {
      if (def == null) return Padding(padding: padding ?? EdgeInsets.zero, child: child);
      final box = Container(
        padding: padding ?? const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: tokens.isGlass
              ? (reduceBlur
                  ? tokens.surface.withValues(alpha: 0.94)
                  : tokens.surface.withValues(alpha: isNight ? 0.64 : 0.78))
              : tokens.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: tokens.border.withValues(alpha: 0.8)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isNight ? 0.25 : 0.06),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: child,
      );
      if (!tokens.isGlass || reduceBlur) return box;
      return ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: box,
        ),
      );
    }

    return CustomScrollView(
      key: const PageStorageKey<String>('calendar_scroll_position'),
      controller: scrollController,
      slivers: [
        if (def != null)
          SliverToBoxAdapter(
            child: _SanctuaryTabBanner(
              def: def,
              visibleMonth: month,
              lite: ref.watch(
                appCustomizationsProvider.select((value) => value.effectiveLiteMode),
              ),
              isNight: isNight,
              title: 'Calendar',
              subtitle: def.calendarSubtitle,
            ),
          ),

        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            16,
            def != null ? 10 : 14,
            16,
            12,
          ),
          sliver: SliverToBoxAdapter(
            child: wrapSurface(
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      IconButton(
                        key: const Key('calendar_prev_month'),
                        icon: Icon(
                          Icons.chevron_left,
                          color: def != null ? tokens.textPrimary : null,
                        ),
                        onPressed: onPreviousMonth,
                      ),
                      Expanded(
                        child: Center(
                          child: Text(
                            DiaryDateFormat.monthYear(month),
                            style: (def != null
                                    ? TextStyle(
                                        fontFamily:
                                            def.headingFontFamily ?? 'serif',
                                        fontSize: 19,
                                        fontWeight: FontWeight.w700,
                                        color: tokens.textPrimary,
                                      )
                                    : theme.textTheme.titleLarge),
                          ),
                        ),
                      ),
                      IconButton(
                        key: const Key('calendar_next_month'),
                        icon: Icon(
                          Icons.chevron_right,
                          color: def != null ? tokens.textPrimary : null,
                        ),
                        onPressed: onNextMonth,
                      ),
                    ],
                  ),
                  Align(
                    alignment: Alignment.center,
                    child: TextButton(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        foregroundColor:
                            def != null ? tokens.primaryAccent : null,
                      ),
                      onPressed: onToday,
                      child: const Text('Today'),
                    ),
                  ),
                  const SizedBox(height: 4),

                  // Weekday header
                  Row(
                    children: [
                      for (final label in MonthGrid.weekdayLabels)
                        Expanded(
                          child: Center(
                            child: Text(
                              label,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: def != null ? tokens.textSecondary : null,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),

                  // Month Grid
                  days.when(
                    loading: () => const Padding(
                      padding: EdgeInsets.symmetric(vertical: 28),
                      child: AppLoading(),
                    ),
                    error: (_, __) => AppError(
                      message: "Couldn't load calendar.",
                      onRetry: () => ref.invalidate(calendarDaysProvider),
                    ),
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
                          final isSelected = date.year == selected.year &&
                              date.month == selected.month &&
                              date.day == selected.day;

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
            ),
          ),
        ),

        // ── Inline Stories Immediately Below Month Grid (Section 05) ──
        if (showInlineStories)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
            sliver: SliverToBoxAdapter(
              child: Column(
                key: ValueKey('calendar_stories_${DateIso.format(selectedNormalized)}'),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 2, 4, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Stories · ${DiaryDateFormat.longDate(selectedNormalized)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: def?.headingFontFamily ?? 'serif',
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: def != null
                                  ? tokens.textPrimary
                                  : theme.colorScheme.onSurface,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  dayEntriesAsync.when(
                    loading: () => const Padding(
                      padding: EdgeInsets.symmetric(vertical: 20),
                      child: Center(
                        child: SizedBox(
                          key: Key('calendar_stories_loading'),
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                    ),
                    error: (_, __) => wrapSurface(
                      Row(
                        children: [
                          const Icon(Icons.error_outline, color: Colors.redAccent),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Text('Could not load stories for this day.'),
                          ),
                          TextButton(
                            onPressed: () => ref.invalidate(
                              entriesForDateProvider(selectedNormalized),
                            ),
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                    data: (entries) {
                      if (entries.isEmpty) {
                        return wrapSurface(
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.menu_book_outlined,
                                  size: 22,
                                  color: def != null
                                      ? tokens.textSecondary
                                      : theme.colorScheme.onSurfaceVariant,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    'No stories written on this day yet.',
                                    key: const Key('calendar_stories_empty'),
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      color: def != null
                                          ? tokens.textSecondary
                                          : theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                                TextButton(
                                  onPressed: () => context.push(
                                    '${RouteNames.diaryNew}?date=${DateIso.format(selectedNormalized)}',
                                  ),
                                  child: const Text('Write'),
                                ),
                              ],
                            ),
                          ),
                        );
                      }

                      return Column(
                        children: [
                          for (var i = 0; i < entries.length; i++) ...[
                            if (i > 0) const SizedBox(height: 10),
                            _CompactCalendarStoryCard(
                              entry: entries[i],
                              mood: moodMap[entries[i].moodId],
                              def: def,
                              tokens: tokens,
                              isNight: isNight,
                              onTap: () => context.push(
                                RouteNames.diaryEntryPath(entries[i].id),
                              ),
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _CompactCalendarStoryCard extends StatelessWidget {
  const _CompactCalendarStoryCard({
    required this.entry,
    required this.mood,
    required this.def,
    required this.tokens,
    required this.isNight,
    required this.onTap,
  });

  final DiaryEntry entry;
  final Mood? mood;
  final SanctuaryThemeDefinition? def;
  final SanctuaryColorTokens tokens;
  final bool isNight;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final preview = SafinaDateQueryParser.safeExcerpt(entry.content, maxChars: 110);
    final title = (entry.title?.trim().isNotEmpty ?? false)
        ? entry.title!.trim()
        : 'Untitled Page';
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final monthShort = months[entry.entryDate.month - 1];

    return Material(
      key: ValueKey('calendar_story_${entry.id}'),
      color: def != null
          ? tokens.surface
          : (isNight
              ? theme.colorScheme.surfaceContainerHigh
              : theme.colorScheme.surfaceContainerLowest),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: def != null
                  ? tokens.border.withValues(alpha: 0.78)
                  : theme.colorScheme.outlineVariant.withValues(alpha: 0.55),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Compact date column matching all 5 reference boards
              Container(
                width: 46,
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                decoration: BoxDecoration(
                  color: def != null
                      ? tokens.surfaceSecondary
                      : theme.colorScheme.primaryContainer.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    Text(
                      monthShort,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: def != null
                            ? tokens.textSecondary
                            : theme.colorScheme.primary,
                      ),
                    ),
                    Text(
                      '${entry.entryDate.day}',
                      style: TextStyle(
                        fontFamily: def?.headingFontFamily ?? 'serif',
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: def != null
                            ? tokens.textPrimary
                            : theme.colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: def?.headingFontFamily ?? 'serif',
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: def != null
                                  ? tokens.textPrimary
                                  : theme.colorScheme.onSurface,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          DiaryDateFormat.time(entry.createdAt),
                          style: TextStyle(
                            fontSize: 11,
                            color: def != null
                                ? tokens.textSecondary
                                : theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    if (preview.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        preview,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.38,
                          color: def != null
                              ? tokens.textSecondary
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    if (mood != null) ...[
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: def != null
                              ? tokens.surfaceSecondary
                              : theme.colorScheme.secondaryContainer
                                  .withValues(alpha: 0.5),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '${mood!.icon} ${mood!.name}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: def != null
                                ? tokens.textPrimary
                                : theme.colorScheme.onSecondaryContainer,
                          ),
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
    );
  }
}

class _SanctuaryTabBanner extends StatelessWidget {
  const _SanctuaryTabBanner({
    required this.visibleMonth,
    required this.lite,
    required this.def,
    required this.isNight,
    required this.title,
    required this.subtitle,
  });

  final SanctuaryThemeDefinition def;
  final bool isNight;
  final String title;
  final String subtitle;
  final DateTime visibleMonth;
  final bool lite;

  @override
  Widget build(BuildContext context) {
    final tokens = def.tokensFor(isNight);
    final topInset = MediaQuery.paddingOf(context).top;
    return SizedBox(
      height: 132 + topInset,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          CalendarMonthArt(
            themeId: def.id,
            visibleMonth: visibleMonth,
            night: isNight,
            lite: lite,
            fallbackAsset: def.assets.heroFor(isNight),
            fallbackColor: tokens.deepAccent,
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  tokens.heroScrimTop,
                  Colors.transparent,
                  tokens.background,
                ],
                stops: const [0.0, 0.55, 1.0],
              ),
            ),
          ),
          Positioned(
            left: 20,
            right: 20,
            top: topInset + 14,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontFamily: def.headingFontFamily ?? 'serif',
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: tokens.heroTextColor,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: tokens.heroTextColor.withValues(alpha: 0.88),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
