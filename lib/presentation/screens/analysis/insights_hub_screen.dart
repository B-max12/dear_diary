import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/navigation_extensions.dart';
import '../../../core/routing/route_names.dart';
import '../../../core/theme_engine/sanctuary_theme_provider.dart';
import '../statistics/statistics_screen.dart';
import 'mood_intelligence_screen.dart';
import 'sunday_summary_screen.dart';

/// Unified Insights Hub focusing on real local analytics:
/// Mood & Weather, Statistics, and Sunday Recap.
/// (Removed Life Correlator, Emotion Arc, Time Mirror, and Diary Wrapped per Section 06.)
class InsightsHubScreen extends ConsumerWidget {
  const InsightsHubScreen({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final sanctuaryDef = ref.watch(activeSanctuaryThemeProvider);
    final atmosphere = ref.watch(sanctuaryAtmosphereProvider);
    final isNight = atmosphere.resolveIsNight(theme.brightness, DateTime.now());
    final useSanctuary = sanctuaryDef.id.usesSanctuaryChrome;
    final tokens = sanctuaryDef.tokensFor(isNight);

    return DefaultTabController(
      length: 3,
      initialIndex: initialTab.clamp(0, 2),
      child: Scaffold(
        backgroundColor: useSanctuary ? tokens.background : null,
        appBar: AppBar(
          backgroundColor: useSanctuary ? tokens.surface : null,
          foregroundColor: useSanctuary ? tokens.textPrimary : null,
          leading: const AppBackButton(),
          title: Text(
            'Insights',
            style: useSanctuary
                ? TextStyle(
                    fontFamily: sanctuaryDef.headingFontFamily ?? 'serif',
                    fontWeight: FontWeight.w700,
                  )
                : null,
          ),
          actions: [
            IconButton(
              key: const Key('insights_open_statistics_button'),
              icon: const Icon(Icons.bar_chart_rounded),
              tooltip: 'Full Statistics',
              onPressed: () => context.push(RouteNames.statistics),
            ),
          ],
          bottom: TabBar(
            labelColor: useSanctuary ? tokens.primaryAccent : theme.colorScheme.primary,
            indicatorColor: useSanctuary ? tokens.primaryAccent : theme.colorScheme.primary,
            tabs: const [
              Tab(text: 'Mood Flow'),
              Tab(text: 'Statistics'),
              Tab(text: 'Sunday Recap'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            _EmbeddedBody(child: MoodIntelligenceScreen()),
            _EmbeddedBody(child: StatisticsScreen()),
            _EmbeddedBody(child: SundaySummaryScreen()),
          ],
        ),
      ),
    );
  }
}

class _EmbeddedBody extends StatelessWidget {
  const _EmbeddedBody({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context).copyWith(
        appBarTheme: Theme.of(context).appBarTheme.copyWith(toolbarHeight: 0),
      ),
      child: child,
    );
  }
}
