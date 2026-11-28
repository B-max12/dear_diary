import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/route_names.dart';
import '../reflection/reflection_screen.dart';
import '../reminders/reminders_screen.dart';
import '../routine/routine_screen.dart';

/// Unified Daily Rituals Hub merging Routine, Reminders, and Daily Reflection.
class DailyRitualsScreen extends StatelessWidget {
  const DailyRitualsScreen({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DefaultTabController(
      length: 3,
      initialIndex: initialTab.clamp(0, 2),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Daily Rituals'),
          actions: [
            IconButton(
              icon: const Icon(Icons.history_rounded),
              tooltip: 'Reflection History',
              onPressed: () => context.push(RouteNames.reflectionHistory),
            ),
          ],
          bottom: TabBar(
            labelColor: theme.colorScheme.primary,
            indicatorColor: theme.colorScheme.primary,
            tabs: const [
              Tab(text: 'Routine'),
              Tab(text: 'Reminders'),
              Tab(text: 'Reflect'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            _EmbeddedTab(child: RoutineScreen()),
            _EmbeddedTab(child: RemindersScreen()),
            _EmbeddedTab(child: ReflectionScreen()),
          ],
        ),
      ),
    );
  }
}

class _EmbeddedTab extends StatelessWidget {
  const _EmbeddedTab({required this.child});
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

