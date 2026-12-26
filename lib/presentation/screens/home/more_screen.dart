import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/route_names.dart';
import '../../../core/theme/app_gif_icons.dart';
import '../../../core/theme_engine/sanctuary_theme_id.dart';
import '../../../core/theme_engine/sanctuary_theme_provider.dart';
import '../../../core/theme_engine/sanctuary_theme_tokens.dart';
import '../../../core/utils/haptics.dart';
import '../../widgets/bunbun_theme_icon.dart';
import 'nav_items.dart';

/// Dedicated full-screen "More" tab matching the updated wireframe:
/// stacked thumb-friendly rounded cards for:
///   1. Journal & Memories
///   2. Insights & Rituals
///   3. Keepsakes
///   4. Tools & Privacy
///   5. Settings (direct top-level card)
/// with instant drill-in and live search across all pages.
class MoreScreen extends ConsumerStatefulWidget {
  const MoreScreen({super.key});

  @override
  ConsumerState<MoreScreen> createState() => _MoreScreenState();
}

class _MoreScreenState extends ConsumerState<MoreScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  NavSection? _selectedSection;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String _gifForSection(String title) => switch (title) {
        'Journal & Memories' => AppGifIcons.journalMemories,
        'Insights & Rituals' => AppGifIcons.rituals,
        'Keepsakes' => AppGifIcons.keepsakes,
        'Tools & Privacy' => AppGifIcons.toolsPrivacy,
        _ => AppGifIcons.more,
      };

  IconData _fallbackForSection(String title) => switch (title) {
        'Journal & Memories' => Icons.menu_book_rounded,
        'Insights & Rituals' => Icons.insights_rounded,
        'Keepsakes' => Icons.favorite_outline_rounded,
        'Tools & Privacy' => Icons.shield_outlined,
        _ => Icons.grid_view_rounded,
      };

  Color _accentForSection(String title, ThemeData theme) => switch (title) {
        'Journal & Memories' => const Color(0xFFD97706),
        'Insights & Rituals' => const Color(0xFF7C3AED),
        'Keepsakes' => const Color(0xFFDB2777),
        'Tools & Privacy' => const Color(0xFF0D9488),
        _ => theme.colorScheme.primary,
      };

  List<NavItem> _itemsForSection(NavSection section) {
    // Settings has its own dedicated top-level card on MoreScreen, so avoid
    // duplicating it inside "Tools & Privacy" when browsing via MoreScreen.
    if (section.title == 'Tools & Privacy') {
      return section.items
          .where((item) => item.route != RouteNames.settings)
          .toList();
    }
    return section.items;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final sanctuaryDef = ref.watch(activeSanctuaryThemeProvider);
    final atmosphere = ref.watch(sanctuaryAtmosphereProvider);
    final isNight = atmosphere.resolveIsNight(theme.brightness, DateTime.now());
    final useSanctuary = sanctuaryDef.id.usesSanctuaryChrome;
    final tokens = sanctuaryDef.tokensFor(isNight);
    final trimmed = _query.trim().toLowerCase();

    final searchMatches = trimmed.isEmpty
        ? const <NavItem>[]
        : allNavItems
            .where((item) => item.label.toLowerCase().contains(trimmed))
            .toList();

    return PopScope(
      canPop: _selectedSection == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _selectedSection != null) {
          setState(() => _selectedSection = null);
        }
      },
      child: Scaffold(
        key: ValueKey('more_screen_${sanctuaryDef.id.name}'),
        backgroundColor: useSanctuary ? tokens.background : null,
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ── Theme-Illustrated More Banner (Row 2 Col 4 across all 5 boards) ──
              if (useSanctuary && _selectedSection == null)
                SizedBox(
                  height: 126,
                  width: double.infinity,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.asset(
                        sanctuaryDef.assets.heroFor(isNight),
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) =>
                            Container(color: tokens.deepAccent),
                      ),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black.withValues(alpha: 0.34),
                              tokens.background.withValues(alpha: 0.92),
                            ],
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.end,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'More',
                                    style: theme.textTheme.headlineSmall?.copyWith(
                                      fontFamily:
                                          sanctuaryDef.headingFontFamily ?? 'serif',
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                      shadows: const [
                                        Shadow(color: Colors.black54, blurRadius: 8),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    sanctuaryDef.moreSubtitle,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: Colors.white.withValues(alpha: 0.92),
                                      shadows: const [
                                        Shadow(color: Colors.black54, blurRadius: 6),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            FilledButton.tonalIcon(
                              style: FilledButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                backgroundColor: tokens.surface.withValues(alpha: 0.92),
                                foregroundColor: tokens.textPrimary,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(20),
                                ),
                              ),
                              onPressed: () {
                                AppHaptics.selection();
                                context.push(RouteNames.chooseUi);
                              },
                              icon: const Icon(Icons.palette_outlined, size: 16),
                              label: const Text('UI'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                )
              else
                // ── Compact Top Header (Classic or drilled-in section) ──
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                  child: Row(
                    children: [
                      if (_selectedSection != null) ...[
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          icon: Icon(
                            Icons.arrow_back_rounded,
                            color: useSanctuary ? tokens.textPrimary : null,
                          ),
                          onPressed: () {
                            AppHaptics.selection();
                            setState(() => _selectedSection = null);
                          },
                        ),
                        const SizedBox(width: 4),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _selectedSection?.title ?? 'More',
                              style: theme.textTheme.headlineSmall?.copyWith(
                                fontFamily: useSanctuary
                                    ? (sanctuaryDef.headingFontFamily ?? 'serif')
                                    : null,
                                fontWeight: FontWeight.w800,
                                color: useSanctuary ? tokens.textPrimary : null,
                              ),
                            ),
                            if (_selectedSection == null)
                              Text(
                                'Explore your journal library & settings',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (_selectedSection == null)
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                          onPressed: () {
                            AppHaptics.selection();
                            context.push(RouteNames.chooseUi);
                          },
                          icon: const Icon(Icons.palette_outlined, size: 16),
                          label: const Text('UI'),
                        ),
                    ],
                  ),
                ),

              Padding(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _query = v),
                  decoration: InputDecoration(
                    hintText: 'Find a page',
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                    suffixIcon: _query.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _query = '');
                            },
                          )
                        : null,
                    isDense: true,
                    filled: true,
                    fillColor: useSanctuary
                        ? tokens.surface
                        : (isDark
                            ? Colors.white.withValues(alpha: 0.06)
                            : Colors.black.withValues(alpha: 0.04)),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: useSanctuary
                          ? BorderSide(color: tokens.border.withValues(alpha: 0.7))
                          : BorderSide.none,
                    ),
                  ),
                ),
              ),

              // ── Body: Immediately Below Search (Gap Removed per Section 03) ──
              Expanded(
                child: trimmed.isNotEmpty
                    ? _buildItemList(
                        context,
                        searchMatches,
                        theme,
                        isDark,
                        useSanctuary ? tokens : null,
                        sanctuaryDef.id,
                      )
                    : _selectedSection != null
                        ? _buildItemList(
                            context,
                            _itemsForSection(_selectedSection!),
                            theme,
                            isDark,
                            useSanctuary ? tokens : null,
                            sanctuaryDef.id,
                          )
                        : _buildMainFiveCards(
                            context,
                            theme,
                            isDark,
                            useSanctuary ? tokens : null,
                            sanctuaryDef.id,
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Compact top-aligned cards immediately below More search (gap removed per
  /// Section 03; last row kept safely clear of floating bottom dock).
  Widget _buildMainFiveCards(
    BuildContext context,
    ThemeData theme,
    bool isDark,
    SanctuaryColorTokens? tokens,
    SanctuaryThemeId themeId,
  ) {
    return ListView(
      key: const PageStorageKey<String>('more_categories_scroll'),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
      children: [
        // Direct 1-tap BunBun Study Buddy card (no longer buried behind Rituals/Alarm)
        _MoreCategoryCard(
          key: const Key('more_bunbun_card'),
          title: 'BunBun Study Buddy',
          subtitle: 'Cozy focus timer, study companion & break room',
          gifAsset: AppGifIcons.reminder,
          customIcon: BunBunThemeIcon(themeId: themeId, size: 34),
          fallbackIcon: Icons.cruelty_free_rounded,
          accentColor: tokens?.primaryAccent ?? const Color(0xFF6B8E55),
          isDark: isDark,
          onTap: () {
            AppHaptics.selection();
            context.push(RouteNames.studyBuddy);
          },
        ),
        const SizedBox(height: 10),
        for (final section in navSections) ...[
          _MoreCategoryCard(
            title: section.title,
            subtitle: '${_itemsForSection(section).length} features',
            gifAsset: _gifForSection(section.title),
            fallbackIcon: _fallbackForSection(section.title),
            accentColor: _accentForSection(section.title, theme),
            isDark: isDark,
            onTap: () {
              AppHaptics.selection();
              setState(() => _selectedSection = section);
            },
          ),
          const SizedBox(height: 10),
        ],
        // 5th Top-Level Card: Settings
        _MoreCategoryCard(
          title: 'Settings',
          subtitle: 'Profile, appearance, backup, security & more',
          gifAsset: AppGifIcons.settings,
          fallbackIcon: Icons.settings_outlined,
          accentColor: tokens?.primaryAccent ?? theme.colorScheme.primary,
          isDark: isDark,
          onTap: () {
            AppHaptics.selection();
            context.push(RouteNames.settings);
          },
        ),
        const SizedBox(height: 10),
        // 6th Top-Level Card: Community (Section 09)
        _MoreCategoryCard(
          key: const Key('more_community_card'),
          title: 'Community',
          subtitle: 'Feedback, share Dear Diary, rate us, privacy & licenses',
          gifAsset: AppGifIcons.aboutDeveloper,
          fallbackIcon: Icons.volunteer_activism_outlined,
          accentColor: const Color(0xFF2563EB),
          isDark: isDark,
          onTap: () {
            AppHaptics.selection();
            context.push(RouteNames.community);
          },
        ),
      ],
    );
  }

  Widget _buildItemList(
    BuildContext context,
    List<NavItem> items,
    ThemeData theme,
    bool isDark,
    SanctuaryColorTokens? tokens,
    SanctuaryThemeId themeId,
  ) {
    if (items.isEmpty) {
      return Center(
        child: Text(
          'No matching pages found.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: tokens?.textSecondary ?? theme.colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }

    return ListView.separated(
      key: PageStorageKey<String>('more_items_${_selectedSection?.title ?? "search"}'),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
      itemCount: items.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final item = items[index];
        return Material(
          color: tokens?.surface ??
              (isDark
                  ? theme.colorScheme.surfaceContainerHigh
                  : theme.colorScheme.surfaceContainerLowest),
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () {
              AppHaptics.selection();
              // Push (never replace!) so Statistics → Back and every sub-screen
              // returns cleanly to its actual origin with scroll intact.
              context.push(item.route);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: theme.colorScheme.outlineVariant
                      .withValues(alpha: isDark ? 0.35 : 0.65),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white,
                      border: Border.all(
                        color: theme.colorScheme.outlineVariant
                            .withValues(alpha: 0.4),
                      ),
                    ),
                    child: Center(
                      child: item.route == RouteNames.studyBuddy
                          ? BunBunThemeIcon(themeId: themeId, size: 30)
                          : AnimatedGifIcon(
                              AppGifIcons.forRoute(item.route),
                              size: 32,
                              circular: true,
                              padding: 3,
                              fallbackIcon: item.icon,
                              fallbackColor: theme.colorScheme.primary,
                            ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      item.label,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _MoreCategoryCard extends StatelessWidget {
  const _MoreCategoryCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.gifAsset,
    required this.fallbackIcon,
    required this.accentColor,
    required this.isDark,
    required this.onTap,
    this.customIcon,
  });

  final String title;
  final String subtitle;
  final String gifAsset;
  final IconData fallbackIcon;
  final Color accentColor;
  final bool isDark;
  final VoidCallback onTap;
  final Widget? customIcon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            color: isDark
                ? theme.colorScheme.surfaceContainerHigh
                : theme.colorScheme.surfaceContainerLowest,
            border: Border.all(
              color: accentColor.withValues(alpha: isDark ? 0.34 : 0.28),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.05),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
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
                    color: accentColor.withValues(alpha: 0.45),
                    width: 1.4,
                  ),
                ),
                child: Center(
                  child: customIcon ??
                      AnimatedGifIcon(
                        gifAsset,
                        size: 34,
                        circular: true,
                        padding: 3,
                        fallbackIcon: fallbackIcon,
                        fallbackColor: accentColor,
                      ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
