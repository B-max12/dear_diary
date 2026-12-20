import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/navigation_extensions.dart';
import '../../../core/routing/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme_engine/sanctuary_theme_provider.dart';
import '../../../core/utils/date_format.dart';
import '../../../domain/entities/mood_intelligence.dart';
import '../../providers/mood_intelligence_providers.dart';
import '../../widgets/app_loading.dart';
import '../../widgets/emotional_weather_card.dart';
import '../../widgets/mood_heatmap_grid.dart';
import '../../widgets/mood_trigger_tile.dart';
import '../../widgets/sanctuary_insights_overview.dart';

/// Screen showcasing the Mood Intelligence & Mental Health Dashboard.
class MoodIntelligenceScreen extends ConsumerWidget {
  const MoodIntelligenceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final heatmapDataAsync = ref.watch(moodHeatmapDataProvider);
    final triggersAsync = ref.watch(moodTriggersProvider);
    final weatherAsync = ref.watch(emotionalWeatherProvider);
    final selectedRange = ref.watch(heatmapRangeProvider);
    final sanctuaryDef = ref.watch(activeSanctuaryThemeProvider);
    final atmosphere = ref.watch(sanctuaryAtmosphereProvider);
    final isNight = atmosphere.resolveIsNight(
      Theme.of(context).brightness,
      DateTime.now(),
    );
    final useSanctuary = sanctuaryDef.id.usesSanctuaryChrome;
    final tokens = sanctuaryDef.tokensFor(isNight);

    return Scaffold(
      backgroundColor: useSanctuary ? tokens.background : null,
      appBar: AppBar(
        backgroundColor: useSanctuary ? tokens.surface : null,
        foregroundColor: useSanctuary ? tokens.textPrimary : null,
        leading: const AppBackButton(),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Mood Intelligence',
              style: TextStyle(
                fontFamily: useSanctuary
                    ? (sanctuaryDef.headingFontFamily ?? 'serif')
                    : 'serif',
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              'Emotional trends & psychological weather',
              style: TextStyle(
                fontSize: 11,
                color: useSanctuary
                    ? tokens.textSecondary
                    : (isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh Intelligence',
            onPressed: () {
              ref.invalidate(emotionalWeatherProvider);
              ref.invalidate(moodHeatmapDataProvider);
              ref.invalidate(moodTriggersProvider);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Mood intelligence refreshed'),
                  duration: Duration(milliseconds: 1000),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(emotionalWeatherProvider);
            ref.invalidate(moodHeatmapDataProvider);
            ref.invalidate(moodTriggersProvider);
          },
          child: Scrollbar(
            thumbVisibility: true,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              children: [
                // 0. Theme-faithful Insights header, period pills, Mood Flow,
                //    summary cards, and Your Highlights (v2 Insights spec).
                const SanctuaryInsightsOverview(),

                const SizedBox(height: 22),

                // 1. Emotional Weather Report
                weatherAsync.when(
                  data: (report) => EmotionalWeatherCard(
                    report: report,
                    onRefresh: () => ref.invalidate(emotionalWeatherProvider),
                  ),
                  loading: () => const Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 32),
                      child: AppLoading(message: 'Consulting Safina for emotional weather...'),
                    ),
                  ),
                  error: (e, _) => const SizedBox.shrink(),
                ),

                const SizedBox(height: 24),

                // 2. Heatmap Range Selector Pills
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Mood Heatmap',
                      style: TextStyle(
                        fontFamily: 'serif',
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                      ),
                    ),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: HeatmapRange.values.map((range) {
                        final isSelected = range == selectedRange;
                        return ChoiceChip(
                          label: Text(range.label),
                          selected: isSelected,
                          labelStyle: TextStyle(
                            fontSize: 11,
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                          ),
                          onSelected: (_) {
                            ref.read(heatmapRangeProvider.notifier).select(range);
                          },
                        );
                      }).toList(),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // 3. Heatmap Grid
                heatmapDataAsync.when(
                  data: (days) => MoodHeatmapGrid(
                    days: days,
                    onDayTap: (day) => _showDayDetailSheet(context, day),
                  ),
                  loading: () => const Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: AppLoading(message: 'Assembling emotional heatmap...'),
                    ),
                  ),
                  error: (_, __) => const Center(child: Text('Could not load heatmap.')),
                ),

                const SizedBox(height: 28),

                // 4. Mood Trigger Insights
                Row(
                  children: [
                    const Text('🔍 ', style: TextStyle(fontSize: 18)),
                    Expanded(
                      child: Text(
                        'Mood Triggers & Correlations',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'serif',
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
            const SizedBox(height: 4),
            Text(
              'How your journaling topics and life areas correlate with your mood state.',
              style: TextStyle(
                fontSize: 12.5,
                color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 14),

            triggersAsync.when(
              data: (insights) {
                if (insights.isEmpty) {
                  return Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.darkSurface : AppColors.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isDark ? AppColors.darkBorder : AppColors.border,
                      ),
                    ),
                    child: Column(
                      children: [
                        const Text('🌱', style: TextStyle(fontSize: 28)),
                        const SizedBox(height: 8),
                        Text(
                          'Gathering More Life Patterns',
                          style: TextStyle(
                            fontFamily: 'serif',
                            fontWeight: FontWeight.bold,
                            color: isDark
                                ? AppColors.darkTextPrimary
                                : AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Assign categories and moods to your entries regularly. Once 2 or more entries share a theme, trigger correlations will appear here.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            color: isDark
                                ? AppColors.darkTextSecondary
                                : AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  );
                }

                return Column(
                  children: insights
                      .map((insight) => MoodTriggerTile(insight: insight))
                      .toList(),
                );
              },
              loading: () => const Center(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: AppLoading(message: 'Analyzing mood correlations...'),
                ),
              ),
              error: (_, __) => const Center(child: Text('Could not analyze triggers.')),
            ),

            const SizedBox(height: 32),
          ],
        ),
      ),
    ),
  ),
);
}

  void _showDayDetailSheet(BuildContext context, MoodHeatmapDay day) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      DateFormatters.entryHeader(day.date),
                      style: const TextStyle(
                        fontFamily: 'serif',
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (day.primaryMood != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: day.dominantColor.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: day.dominantColor.withValues(alpha: 0.5),
                          ),
                        ),
                        child: Row(
                          children: [
                            Text(day.primaryMood!.icon),
                            const SizedBox(width: 4),
                            Text(
                              day.primaryMood!.name,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: isDark ? Colors.white : Colors.black87,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  day.hasEntries
                      ? 'You recorded ${day.entryCount} ${day.entryCount == 1 ? "entry" : "entries"} on this day.'
                      : 'No journal entries recorded on this day.',
                  style: TextStyle(
                    fontSize: 13.5,
                    color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    icon: const Icon(Icons.edit_note),
                    label: Text(day.hasEntries ? 'View Entries' : 'Write for this day'),
                    onPressed: () {
                      Navigator.pop(ctx);
                      context.push(RouteNames.diaryNew);
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
