import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/routing/route_names.dart';
import '../../../core/theme/app_gif_icons.dart';
import '../../../core/theme_engine/sanctuary_theme_provider.dart';
import '../../../core/theme_engine/sanctuary_theme_tokens.dart';
import '../../../core/utils/haptics.dart';
import '../../../domain/entities/app_customizations.dart';
import '../../../services/update/website_update_coordinator.dart';
import '../../providers/companion_providers.dart';
import '../../providers/customization_providers.dart';
import 'nav_items.dart';

class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(websiteUpdateProvider.notifier).runAutomaticCheckIfDue();
      }
    });
  }

  String _capitalize(String value) {
    if (value.isEmpty) return value;
    return value[0].toUpperCase() + value.substring(1);
  }

  @override
  Widget build(BuildContext context) {
    final child = widget.child;
    final updateState = ref.watch(websiteUpdateProvider);
    final updateNotifier = ref.read(websiteUpdateProvider.notifier);
    final showUpdateNotice =
        updateState.shouldShowNoticeAt(DateTime.now().toUtc());
    final location = GoRouterState.of(context).uri.path;
    final locale = ref.watch(appCustomizationsProvider).localeCode;
    final rawCompanion =
        ref.watch(companionProfileProvider).value?.effectiveName ?? 'Safina';
    final companion = _capitalize(rawCompanion.trim());
    final theme = Theme.of(context);

    final labels = [
      AppLocalizations.tr(locale, 'timeline'),
      AppLocalizations.tr(locale, 'calendar'),
      companion,
      AppLocalizations.tr(locale, 'more'),
    ];
    final routes = [
      for (final item in mobileNavItems) item.route,
      RouteNames.more,
    ];

    final index = mobileNavItems.indexWhere(
      (item) =>
          location == item.route || location.startsWith('${item.route}/'),
    );
    final selected = index < 0 ? mobileNavItems.length : index;
    final width = MediaQuery.sizeOf(context).width;

    void navigate(String route) => context.go(route);

    Future<void> choose(int idx) async {
      AppHaptics.selection();
      if (idx < mobileNavItems.length) {
        navigate(mobileNavItems[idx].route);
        return;
      }
      navigate(RouteNames.more);
    }

    final isHome =
        location == RouteNames.today || location.startsWith('${RouteNames.today}/');

    return PopScope(
      canPop: isHome,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.go(RouteNames.today);
      },
      child: Scaffold(
        body: Row(
          children: [
            if (width >= AppConstants.desktopBreakpoint)
              SizedBox(
                width: 272,
                child: SafeArea(
                  child: _CategorizedJournalDirectory(
                    location: location,
                    onSelect: navigate,
                  ),
                ),
              )
            else if (width >= AppConstants.tabletBreakpoint)
              NavigationRail(
                selectedIndex: selected,
                onDestinationSelected: choose,
                labelType: NavigationRailLabelType.all,
                destinations: [
                  for (var i = 0; i < labels.length; i++)
                    NavigationRailDestination(
                      icon: AnimatedGifIcon(
                        _gifForBottomRoute(routes[i]),
                        size: 28,
                        circular: true,
                        padding: 2,
                        fallbackIcon: _fallbackForBottomRoute(routes[i]),
                      ),
                      label: Text(labels[i]),
                    ),
                ],
              ),
            if (width >= AppConstants.tabletBreakpoint)
              VerticalDivider(width: 1, color: theme.colorScheme.outlineVariant),
            Expanded(
              child: Column(
                children: [
                  if (showUpdateNotice && updateState.availableRelease != null)
                    SafeArea(
                      bottom: false,
                      child: Material(
                        key: const Key('website_update_notice_banner'),
                        color: theme.colorScheme.primaryContainer,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.system_update_alt_rounded,
                                size: 18,
                                color: theme.colorScheme.onPrimaryContainer,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'Dear Diary v${updateState.availableRelease!.versionName} available',
                                      style: theme.textTheme.labelLarge?.copyWith(
                                        fontWeight: FontWeight.w700,
                                        color: theme.colorScheme.onPrimaryContainer,
                                      ),
                                    ),
                                    if (updateState
                                        .availableRelease!.changelog.isNotEmpty)
                                      Text(
                                        updateState.availableRelease!.changelog,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.bodySmall?.copyWith(
                                          color: theme.colorScheme.onPrimaryContainer,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              TextButton(
                                key: const Key('website_update_later_btn'),
                                onPressed: () =>
                                    updateNotifier.dismissCurrentNotice(),
                                child: const Text('Later'),
                              ),
                              FilledButton(
                                key: const Key('website_update_download_btn'),
                                onPressed: updateState.isDownloading
                                    ? null
                                    : () => updateNotifier
                                        .downloadAvailableRelease(),
                                child: Text(
                                  updateState.isDownloading
                                      ? 'Downloading…'
                                      : 'Download',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  Expanded(child: child),
                ],
              ),
            ),
          ],
        ),
        bottomNavigationBar: width >= AppConstants.tabletBreakpoint
            ? null
            : _CompactAnimatedBottomBar(
                selectedIndex: selected,
                items: [
                  for (var i = 0; i < labels.length; i++)
                    (route: routes[i], label: labels[i]),
                ],
                onTap: choose,
              ),
      ),
    );
  }
}

String? _gifForBottomRoute(String route) => switch (route) {
      RouteNames.today => AppGifIcons.diary,
      RouteNames.calendar => AppGifIcons.calendar,
      RouteNames.ai => AppGifIcons.safina,
      RouteNames.more || 'more' => AppGifIcons.more,
      _ => null,
    };

IconData _fallbackForBottomRoute(String route) => switch (route) {
      RouteNames.today => Icons.auto_stories_outlined,
      RouteNames.calendar => Icons.calendar_month_outlined,
      RouteNames.ai => Icons.auto_awesome_outlined,
      RouteNames.more || 'more' => Icons.grid_view_rounded,
      _ => Icons.circle_outlined,
    };

/// Compact, short, structured 3D glassmorphic bottom dock with animated GIF icons,
/// adapting seamlessly to the active Personal Sanctuary theme.
class _CompactAnimatedBottomBar extends ConsumerWidget {
  const _CompactAnimatedBottomBar({
    required this.selectedIndex,
    required this.items,
    required this.onTap,
  });

  final int selectedIndex;
  final List<({String route, String label})> items;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final sanctuaryDef = ref.watch(activeSanctuaryThemeProvider);
    final atmosphere = ref.watch(sanctuaryAtmosphereProvider);
    final custom = ref.watch(appCustomizationsProvider);
    final isNight = atmosphere.resolveIsNight(theme.brightness, DateTime.now());
    final useSanctuary = sanctuaryDef.id.usesSanctuaryChrome;
    final tokens = sanctuaryDef.tokensFor(isNight);

    final useBlur = custom.shouldUseBlur;
    final lighter = custom.lighterLiquidGlass;

    Color applyGlassStyle(Color base, {required bool isEnd}) {
      if (!custom.liquidGlassFloatingBars || custom.reduceDynamicBlur || custom.effectiveLiteMode) {
        return base.withValues(alpha: 1.0);
      }
      return switch (custom.glassStyle) {
        LiquidGlassStyle.clear =>
          base.withValues(alpha: lighter ? 0.62 : 0.74),
        LiquidGlassStyle.frost =>
          base.withValues(alpha: lighter ? 0.72 : (isEnd ? 0.88 : 0.82)),
        LiquidGlassStyle.smoke => Color.lerp(
            base,
            isDark ? const Color(0xFF0E1014) : const Color(0xFF343942),
            lighter ? 0.18 : 0.34,
          )!
              .withValues(alpha: lighter ? 0.78 : 0.88),
        LiquidGlassStyle.tinted => Color.lerp(
            base,
            tokens.primaryAccent,
            lighter ? 0.08 : 0.16,
          )!
              .withValues(alpha: lighter ? 0.76 : 0.86),
      };
    }

    final rawStart = useSanctuary
        ? tokens.dockStart
        : (isDark ? const Color(0xFF28231E) : const Color(0xFFFFFCF7));
    final rawEnd = useSanctuary
        ? tokens.dockEnd
        : (isDark ? const Color(0xFF191613) : const Color(0xFFF3EAD9));

    final dockStart = applyGlassStyle(rawStart, isEnd: false);
    final dockEnd = applyGlassStyle(rawEnd, isEnd: true);

    final dockBody = Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [dockStart, dockEnd],
        ),
        border: Border.all(
          color: useSanctuary
              ? tokens.border.withValues(alpha: 0.72)
              : (isDark
                  ? Colors.white.withValues(alpha: 0.14)
                  : Colors.white.withValues(alpha: 0.80)),
          width: 1.1,
        ),
      ),
      child: Row(
        children: [
          for (var i = 0; i < items.length; i++)
            Expanded(
              child: _CompactBottomNavItem(
                label: items[i].label,
                gifAsset: _gifForBottomRoute(items[i].route),
                fallbackIcon: _fallbackForBottomRoute(items[i].route),
                isSelected: i == selectedIndex,
                sanctuaryTokens: useSanctuary ? tokens : null,
                onTap: () => onTap(i),
              ),
            ),
        ],
      ),
    );

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 2, 12, 6),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            boxShadow: custom.effectiveLiteMode
                ? null
                : [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.12),
                      blurRadius: 14,
                      offset: const Offset(0, 5),
                    ),
                  ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: useBlur
                ? BackdropFilter(
                    filter: ImageFilter.blur(
                      sigmaX: lighter ? 10 : 16,
                      sigmaY: lighter ? 10 : 16,
                    ),
                    child: dockBody,
                  )
                : dockBody,
          ),
        ),
      ),
    );
  }
}

class _CompactBottomNavItem extends StatelessWidget {
  const _CompactBottomNavItem({
    required this.label,
    required this.gifAsset,
    required this.fallbackIcon,
    required this.isSelected,
    required this.onTap,
    this.sanctuaryTokens,
  });

  final String label;
  final String? gifAsset;
  final IconData fallbackIcon;
  final bool isSelected;
  final VoidCallback onTap;
  final SanctuaryColorTokens? sanctuaryTokens;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = sanctuaryTokens?.primaryAccent ?? theme.colorScheme.primary;
    final activePill = sanctuaryTokens?.dockActivePill ??
        primary.withValues(alpha: isDark ? 0.24 : 0.14);
    final activeFg = sanctuaryTokens?.dockActiveForeground ?? primary;
    final inactiveFg =
        sanctuaryTokens?.textSecondary ?? theme.colorScheme.onSurfaceVariant;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          margin: const EdgeInsets.symmetric(horizontal: 3),
          padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            color: isSelected ? activePill : Colors.transparent,
            border: isSelected
                ? Border.all(
                    color: primary.withValues(alpha: isDark ? 0.45 : 0.30),
                    width: 1.0,
                  )
                : null,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white,
                  border: Border.all(
                    color: isSelected
                        ? primary
                        : (isDark
                            ? Colors.white.withValues(alpha: 0.25)
                            : const Color(0xFFE2D4C0)),
                    width: isSelected ? 1.5 : 1.0,
                  ),
                ),
                child: Center(
                  child: sanctuaryTokens != null
                      ? Icon(
                          fallbackIcon,
                          size: 17,
                          color: const Color(0xFF3E2615),
                        )
                      : AnimatedGifIcon(
                          gifAsset,
                          size: 23,
                          circular: true,
                          padding: 2,
                          fallbackIcon: fallbackIcon,
                          fallbackColor: isSelected ? activeFg : inactiveFg,
                        ),
                ),
              ),
              const SizedBox(height: 3),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontSize: 11,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected ? activeFg : inactiveFg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 2-step categorized directory: displays the 4 compact category cards first,
/// and drills into items when tapped (or filters across all items on search).
class _CategorizedJournalDirectory extends StatefulWidget {
  const _CategorizedJournalDirectory({
    required this.location,
    required this.onSelect,
  });

  final String location;
  final ValueChanged<String> onSelect;

  @override
  State<_CategorizedJournalDirectory> createState() =>
      _CategorizedJournalDirectoryState();
}

class _CategorizedJournalDirectoryState
    extends State<_CategorizedJournalDirectory> {
  String _query = '';
  NavSection? _selectedSection;
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String _sectionGif(String title) => switch (title) {
        'Journal & Memories' => AppGifIcons.journalMemories,
        'Insights & Rituals' => AppGifIcons.rituals,
        'Keepsakes' => AppGifIcons.keepsakes,
        'Tools & Privacy' => AppGifIcons.toolsPrivacy,
        _ => AppGifIcons.diary,
      };

  IconData _sectionFallback(String title) => switch (title) {
        'Journal & Memories' => Icons.auto_stories_outlined,
        'Insights & Rituals' => Icons.insights_outlined,
        'Keepsakes' => Icons.card_giftcard_outlined,
        'Tools & Privacy' => Icons.shield_outlined,
        _ => Icons.folder_outlined,
      };

  String _sectionSubtitle(NavSection section) =>
      section.items.take(4).map((e) => e.label).join(' · ');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isSearching = _query.isNotEmpty;

    final searchMatches = isSearching
        ? [
            for (final section in navSections)
              for (final item in section.items)
                if ('${section.title} ${item.label}'
                    .toLowerCase()
                    .contains(_query))
                  (sectionTitle: section.title, item: item),
          ]
        : const <({String sectionTitle, NavItem item})>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 12, 8),
          child: Row(
            children: [
              if (_selectedSection != null && !isSearching)
                IconButton(
                  icon: const Icon(Icons.arrow_back_rounded),
                  tooltip: 'All Categories',
                  onPressed: () => setState(() => _selectedSection = null),
                )
              else
                const SizedBox(width: 4),
              Expanded(
                child: Text(
                  isSearching
                      ? 'Search Results'
                      : (_selectedSection?.title ?? 'Journal Library'),
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                icon: const AnimatedGifIcon(
                  AppGifIcons.settings,
                  size: 26,
                  circular: true,
                  padding: 2,
                  fallbackIcon: Icons.settings_outlined,
                ),
                tooltip: 'Settings',
                onPressed: () => widget.onSelect(RouteNames.settings),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: SizedBox(
            height: 44,
            child: TextField(
              controller: _searchCtrl,
              onChanged: (value) =>
                  setState(() => _query = value.trim().toLowerCase()),
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded, size: 18),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _query = '');
                        },
                      )
                    : null,
                hintText: 'Find a page',
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              ),
            ),
          ),
        ),
        Expanded(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: isSearching
                ? (searchMatches.isEmpty
                    ? const Center(child: Text('No matching pages'))
                    : ListView.separated(
                        key: const ValueKey('search_results'),
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        itemCount: searchMatches.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 6),
                        itemBuilder: (context, idx) {
                          final match = searchMatches[idx];
                          return _AnimatedDirectoryItemTile(
                            item: match.item,
                            subtitle: match.sectionTitle,
                            isSelected: widget.location == match.item.route,
                            onTap: () => widget.onSelect(match.item.route),
                          );
                        },
                      ))
                : (_selectedSection == null
                    ? ListView.separated(
                        key: const ValueKey('category_cards'),
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                        itemCount: navSections.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, idx) {
                          final section = navSections[idx];
                          return Material(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.06)
                                : Colors.white.withValues(alpha: 0.78),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                              side: BorderSide(
                                color: isDark
                                    ? Colors.white.withValues(alpha: 0.12)
                                    : const Color(0xFFE5DAC8),
                              ),
                            ),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(18),
                              onTap: () {
                                AppHaptics.selection();
                                setState(() => _selectedSection = section);
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 14,
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 44,
                                      height: 44,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: Colors.white,
                                        border: Border.all(
                                          color: theme.colorScheme.primary
                                              .withValues(alpha: 0.25),
                                        ),
                                      ),
                                      child: Center(
                                        child: AnimatedGifIcon(
                                          _sectionGif(section.title),
                                          size: 34,
                                          circular: true,
                                          padding: 3,
                                          fallbackIcon:
                                              _sectionFallback(section.title),
                                          fallbackColor:
                                              theme.colorScheme.primary,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            section.title,
                                            style: theme.textTheme.titleMedium
                                                ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            _sectionSubtitle(section),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(
                                              color: theme.colorScheme
                                                  .onSurfaceVariant,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: theme.colorScheme.primary
                                            .withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        '${section.items.length}',
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                          color: theme.colorScheme.primary,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    const Icon(
                                      Icons.chevron_right_rounded,
                                      size: 22,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      )
                    : ListView.separated(
                        key: ValueKey('section_${_selectedSection!.title}'),
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        itemCount: _selectedSection!.items.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 6),
                        itemBuilder: (context, idx) {
                          final item = _selectedSection!.items[idx];
                          return _AnimatedDirectoryItemTile(
                            item: item,
                            isSelected: widget.location == item.route,
                            onTap: () => widget.onSelect(item.route),
                          );
                        },
                      )),
          ),
        ),
      ],
    );
  }
}

class _AnimatedDirectoryItemTile extends StatelessWidget {
  const _AnimatedDirectoryItemTile({
    required this.item,
    required this.isSelected,
    required this.onTap,
    this.subtitle,
  });

  final NavItem item;
  final bool isSelected;
  final VoidCallback onTap;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      tileColor: isSelected
          ? theme.colorScheme.secondaryContainer
          : (isDark
              ? Colors.white.withValues(alpha: 0.04)
              : Colors.white.withValues(alpha: 0.65)),
      selectedTileColor: theme.colorScheme.secondaryContainer,
      selected: isSelected,
      leading: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white,
          border: Border.all(
            color: isSelected
                ? theme.colorScheme.primary
                : const Color(0xFFE2D4C0),
          ),
        ),
        child: Center(
          child: AnimatedGifIcon(
            AppGifIcons.forRoute(item.route),
            size: 28,
            circular: true,
            padding: 2,
            fallbackIcon: isSelected ? item.selectedIcon : item.icon,
            fallbackColor: isSelected ? theme.colorScheme.primary : null,
          ),
        ),
      ),
      title: Text(
        item.label,
        style: TextStyle(
          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
      subtitle: subtitle != null ? Text(subtitle!) : null,
      trailing: const Icon(Icons.chevron_right_rounded, size: 18),
      onTap: onTap,
    );
  }
}
