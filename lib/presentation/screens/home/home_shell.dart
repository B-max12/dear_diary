import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/routing/route_names.dart';
import '../../../core/theme/app_gif_icons.dart';
import '../../providers/companion_providers.dart';
import '../../providers/customization_providers.dart';
import 'nav_items.dart';

class HomeShell extends ConsumerWidget {
  const HomeShell({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final location = GoRouterState.of(context).uri.path;
    final locale = ref.watch(appCustomizationsProvider).localeCode;
    final companion = ref.watch(companionProfileProvider).value?.effectiveName ?? 'Safina';
    final theme = Theme.of(context);
    final labels = [AppLocalizations.tr(locale, 'timeline'), AppLocalizations.tr(locale, 'calendar'), companion, AppLocalizations.tr(locale, 'more')];
    final index = mobileNavItems.indexWhere((item) => location == item.route);
    final selected = index < 0 ? mobileNavItems.length : index;
    final width = MediaQuery.sizeOf(context).width;
    void navigate(String route) => context.go(route);
    Future<void> choose(int index) async {
      if (index < mobileNavItems.length) {
        navigate(mobileNavItems[index].route);
        return;
      }
      final route = await showModalBottomSheet<String>(
        context: context, isScrollControlled: true, useSafeArea: true, showDragHandle: true,
        builder: (sheet) => FractionallySizedBox(
          heightFactor: .85,
          child: _JournalDirectory(location: location, select: (route) => Navigator.pop(sheet, route)),
        ),
      );
      if (route != null && context.mounted) context.go(route);
    }
    final icons = [
      for (final item in mobileNavItems) Icon(item.icon),
      const Icon(Icons.grid_view_rounded),
    ];

    return PopScope(
      canPop: location == RouteNames.today,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.go(RouteNames.today);
      },
      child: Scaffold(
        body: Row(children: [
          if (width >= AppConstants.desktopBreakpoint)
            SizedBox(width: 260, child: SafeArea(child: _JournalDirectory(location: location, select: navigate)))
          else if (width >= AppConstants.tabletBreakpoint)
            NavigationRail(
              selectedIndex: selected, onDestinationSelected: choose,
              labelType: NavigationRailLabelType.all,
              destinations: [for (var i = 0; i < labels.length; i++) NavigationRailDestination(icon: icons[i], label: Text(labels[i]))],
            ),
          if (width >= AppConstants.tabletBreakpoint) VerticalDivider(width: 1, color: theme.colorScheme.outlineVariant),
          Expanded(child: child),
        ]),
        bottomNavigationBar: width >= AppConstants.tabletBreakpoint ? null : NavigationBar(
          selectedIndex: selected, onDestinationSelected: choose,
          destinations: [for (var i = 0; i < labels.length; i++) NavigationDestination(icon: icons[i], label: labels[i])],
        ),
      ),
    );
  }
}

class _JournalDirectory extends StatefulWidget {
  const _JournalDirectory({required this.location, required this.select});
  final String location;
  final ValueChanged<String> select;

  @override
  State<_JournalDirectory> createState() => _JournalDirectoryState();
}

class _JournalDirectoryState extends State<_JournalDirectory> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sections = [
      for (final section in navSections)
        NavSection(title: section.title, items: section.items.where((item) =>
          '${section.title} ${item.label}'.toLowerCase().contains(_query)).toList()),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
        child: Text('Journal library', style: theme.textTheme.headlineSmall)),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 16),
        child: TextField(
          onChanged: (value) => setState(() => _query = value.trim().toLowerCase()),
          decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Find a page'),
        )),
      const SizedBox(height: 8),
      Expanded(child: ListView(primary: false, padding: const EdgeInsets.fromLTRB(12, 0, 12, 24), children: [
        if (sections.every((section) => section.items.isEmpty))
          const ListTile(title: Text('No matching pages')),
        for (final section in sections.where((section) => section.items.isNotEmpty)) ...[
          Padding(padding: const EdgeInsets.fromLTRB(12, 16, 12, 6),
            child: Text(section.title, style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.primary))),
          for (final item in section.items)
            ListTile(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              selectedTileColor: theme.colorScheme.secondaryContainer,
              selected: widget.location == item.route,
              leading: item.route == RouteNames.timeCapsules
                  ? const AnimatedGifIcon(AppGifIcons.timeCapsule, size: 28, fallbackIcon: Icons.hourglass_bottom)
                  : Icon(item.icon),
              title: Text(item.label), onTap: () => widget.select(item.route),
            ),
        ],
      ])),
    ]);
  }
}
