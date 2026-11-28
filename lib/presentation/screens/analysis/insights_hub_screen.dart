import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/route_names.dart';
import 'mood_intelligence_screen.dart';
import 'emotion_arc_screen.dart';
import 'sunday_summary_screen.dart';

/// Unified Insights Hub merging Statistics, Mood Intelligence, Emotion Arc,
/// Life Correlator, Sunday Summary, and Diary Wrapped into 3 calm tabs.
class InsightsHubScreen extends StatelessWidget {
  const InsightsHubScreen({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DefaultTabController(
      length: 3,
      initialIndex: initialTab.clamp(0, 2),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Insights'),
          actions: [
            IconButton(
              icon: const Icon(Icons.bar_chart_rounded),
              tooltip: 'Full Statistics',
              onPressed: () => context.push(RouteNames.statistics),
            ),
            IconButton(
              icon: const Icon(Icons.bubble_chart_outlined),
              tooltip: 'Life Correlator',
              onPressed: () => context.push(RouteNames.lifeCorrelator),
            ),
            IconButton(
              icon: const Icon(Icons.card_giftcard_outlined),
              tooltip: 'Diary Wrapped',
              onPressed: () => context.push(RouteNames.wrapped),
            ),
          ],
          bottom: TabBar(
            labelColor: theme.colorScheme.primary,
            indicatorColor: theme.colorScheme.primary,
            tabs: const [
              Tab(text: 'Mood & Weather'),
              Tab(text: 'Emotion Arc'),
              Tab(text: 'Sunday Recap'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            _EmbeddedBody(child: MoodIntelligenceScreen()),
            _EmbeddedBody(child: EmotionArcScreen()),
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

