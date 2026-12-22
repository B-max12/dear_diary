import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/route_names.dart';
import '../../../core/theme/app_gif_icons.dart';
import '../../../core/theme_engine/sanctuary_theme_id.dart';
import '../../../core/theme_engine/sanctuary_theme_provider.dart';
import '../../../core/theme_engine/sanctuary_theme_tokens.dart';
import '../../../core/utils/date_format.dart';
import '../../../domain/entities/app_customizations.dart';
import '../../../domain/entities/mood.dart';
import '../../providers/customization_providers.dart';
import '../../providers/diary_screen_providers.dart';
import '../../providers/favorite_entries_provider.dart';
import '../../providers/gratitude_providers.dart';
import '../../providers/security_providers.dart';
import '../../providers/session_provider.dart';
import '../../widgets/bunbun_theme_icon.dart';
import '../../widgets/relax_sounds_sheet.dart';
import '../../widgets/sanctuary/sanctuary_widgets.dart';

/// Personal Sanctuary Timeline screen powering Storybook, The Typewriter,
/// Jade Serenity, Ethereal Glass, and My World.
///
/// Combines each UI's illustrated Hero Header, colors, surfaces, accents, and
/// themed animated icons with Classic's clean floating left quick-action rail
/// and bottom-right circular Write button.
class SanctuaryTimelineView extends ConsumerStatefulWidget {
  const SanctuaryTimelineView({super.key});

  @override
  ConsumerState<SanctuaryTimelineView> createState() =>
      _SanctuaryTimelineViewState();
}

class _SanctuaryTimelineViewState extends ConsumerState<SanctuaryTimelineView> {
  String? _selectedMoodKey;

  void _openNewPage(SanctuaryThemeId sanctuaryId, List<Mood> moods) {
    final matchedMood = _selectedMoodKey == null
        ? null
        : moods
            .where((m) => m.name.toLowerCase().contains(_selectedMoodKey!))
            .firstOrNull;
    final moodQuery = matchedMood != null ? '?mood=${matchedMood.id}' : '';

    if (sanctuaryId == SanctuaryThemeId.typewriter) {
      context.push('${RouteNames.typewriterEntry}$moodQuery');
      return;
    }
    if (sanctuaryId == SanctuaryThemeId.jadeSerenity) {
      context.push('${RouteNames.calligraphyEntry}$moodQuery');
      return;
    }
    context.push('${RouteNames.diaryNew}$moodQuery');
  }

  Future<void> _toggleFavorite(String entryId) async {
    await ref.read(favoriteEntriesProvider.notifier).toggle(entryId);
  }

  Future<void> _handleLockAction() async {
    final lockEnabled = await ref.read(appLockServiceProvider).isEnabled();
    if (!mounted) return;
    if (lockEnabled) {
      ref.read(appLockStateProvider.notifier).state = true;
      context.go(RouteNames.lock);
    } else {
      context.push(RouteNames.securitySettings);
    }
  }

  void _openHomeShortcut(HomeQuickShortcut sc) {
    switch (sc) {
      case HomeQuickShortcut.gratitudeJar:
        context.push(RouteNames.gratitude);
      case HomeQuickShortcut.timeCapsules:
        context.push(RouteNames.timeCapsules);
      case HomeQuickShortcut.aiInsights:
        context.push(RouteNames.insightsHub);
      case HomeQuickShortcut.visitedMap:
        context.push(RouteNames.worldMap);
      case HomeQuickShortcut.studyBuddy:
        context.push('${RouteNames.reminders}?tab=study');
      case HomeQuickShortcut.templates:
        context.push(RouteNames.templates);
      case HomeQuickShortcut.voiceJournal:
        context.push(RouteNames.voiceJournal);
      case HomeQuickShortcut.waxSeal:
        context.push(RouteNames.waxSealWorkshop);
      case HomeQuickShortcut.relaxSounds:
        showRelaxSoundsSheet(context);
    }
  }

  String _plainSnippet(String raw) {
    return raw.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  @override
  Widget build(BuildContext context) {
    final def = ref.watch(activeSanctuaryThemeProvider);
    final atmosphere = ref.watch(sanctuaryAtmosphereProvider);
    final custom = ref.watch(appCustomizationsProvider);
    final session = ref.watch(sessionProvider).value;
    final allEntriesAsync = ref.watch(allEntriesProvider);
    final favoriteIds = ref.watch(favoriteEntriesProvider);
    final moods = ref.watch(displayMoodsProvider).value ?? const <Mood>[];
    final moodById = {for (final m in moods) m.id: m};
    final jarPalette = ref.watch(resolvedGratitudeJarPaletteProvider);
    final activeShortcuts = custom.homeShortcuts
        .map(HomeQuickShortcut.byId)
        .whereType<HomeQuickShortcut>()
        .take(HomeQuickShortcut.maxActive)
        .toList();
    final hasRailGratitude =
        activeShortcuts.contains(HomeQuickShortcut.gratitudeJar);

    final now = DateTime.now();
    final isNight = atmosphere.resolveIsNight(Theme.of(context).brightness, now);
    final tokens = def.tokensFor(isNight);

    final rawName = (session?.displayName ?? '').trim();
    final greeting = rawName.isEmpty || rawName == 'My journal'
        ? DiaryDateFormat.greeting(now)
        : '${DiaryDateFormat.greeting(now)}, $rawName';

    final showQuote = def.myWorldConfig?.showQuotePanel ?? true;
    final showArt = def.myWorldConfig?.showCardArtwork ?? true;
    final isEthereal = def.id == SanctuaryThemeId.etherealGlass;

    return Scaffold(
      backgroundColor: tokens.background,
      // Classic-style circular floating Write button themed with each UI's
      // accent, surface material, and themed animated write icon!
      floatingActionButton: Tooltip(
        message: def.writeCtaLabel,
        child: Semantics(
          button: true,
          label: def.writeCtaLabel,
          child: Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: isEthereal
                  ? const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(0xE6FFFFFF),
                        Color(0xD6E2E8F0),
                      ],
                    )
                  : null,
              color: isEthereal
                  ? null
                  : (isNight ? tokens.surface : Colors.white),
              border: Border.all(
                color: tokens.primaryAccent.withValues(
                  alpha: isNight ? 0.85 : 0.72,
                ),
                width: 2.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: tokens.primaryAccent.withValues(
                    alpha: isEthereal ? 0.44 : (isNight ? 0.42 : 0.28),
                  ),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
                BoxShadow(
                  color: Colors.black.withValues(alpha: isNight ? 0.36 : 0.12),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: const Key('sanctuary_write_fab'),
                customBorder: const CircleBorder(),
                onTap: () => _openNewPage(def.id, moods),
                child: Center(
                  child: AnimatedGifIcon(
                    AppGifIcons.write,
                    themeId: def.id,
                    size: 40,
                    circular: true,
                    padding: 4,
                    backgroundColor: Colors.transparent,
                    fallbackIcon: Icons.edit_outlined,
                    fallbackColor: tokens.primaryAccent,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      body: Stack(
        children: [
          // Ambient twilight glass gradient (Ethereal Glass) or paper texture
          if (tokens.isGlass)
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: isNight
                          ? const [
                              Color(0xFF0C0F24),
                              Color(0xFF1A1542),
                              Color(0xFF111834),
                            ]
                          : const [
                              Color(0xFF8B7EC8),
                              Color(0xFFD5D4F6),
                              Color(0xFFF3F0FC),
                            ],
                    ),
                  ),
                ),
              ),
            )
          else
            Positioned.fill(
              child: IgnorePointer(
                child: Opacity(
                  opacity: isNight ? 0.05 : 0.16,
                  child: Image.asset(
                    def.assets.paperFor(isNight),
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  ),
                ),
              ),
            ),

          // Main natural scrolling timeline (PageStorageKey restores scroll)
          CustomScrollView(
            key: PageStorageKey<String>(
              'sanctuary_timeline_scroll_${def.id.name}',
            ),
            slivers: [
              // ── Illustrated Hero Header + Overlapping Greeting Card ──
              SliverToBoxAdapter(
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    SanctuaryHeroHeader(
                      def: def,
                      isNight: isNight,
                      appTitle: custom.effectiveAppName,
                      onSearch: () => context.push(RouteNames.search),
                      onLock: _handleLockAction,
                      onSounds: () => showRelaxSoundsSheet(context),
                    ),
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        16,
                        216 + MediaQuery.paddingOf(context).top,
                        16,
                        12,
                      ),
                      child: SanctuaryGreetingCard(
                        def: def,
                        isNight: isNight,
                        dateLabel: DiaryDateFormat.longDate(now),
                        greeting: greeting,
                      ),
                    ),
                  ],
                ),
              ),

              // ── "How are you feeling today?" 5 Themed Moods ──
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
                  child: SanctuaryMoodSelector(
                    def: def,
                    isNight: isNight,
                    selectedMoodKey: _selectedMoodKey,
                    onSelectMood: (key) {
                      setState(() {
                        _selectedMoodKey = _selectedMoodKey == key ? null : key;
                      });
                    },
                  ),
                ),
              ),

              // ── "Your Chapters" + "View All >" Header ──
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 2, 14, 10),
                  child: Row(
                    children: [
                      Icon(
                        Icons.auto_stories_outlined,
                        size: 22,
                        color: tokens.primaryAccent,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Your Chapters',
                          style: TextStyle(
                            fontFamily: def.headingFontFamily ?? 'serif',
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                            color: tokens.textPrimary,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => context.push(RouteNames.diary),
                        style: TextButton.styleFrom(
                          foregroundColor: tokens.primaryAccent,
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'View All',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            SizedBox(width: 2),
                            Icon(Icons.chevron_right_rounded, size: 19),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // ── Real Diary Entries Rendered as Handcrafted Cards ──
              allEntriesAsync.when(
                loading: () => const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                ),
                error: (_, __) => SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: SanctuarySurfaceCard(
                      def: def,
                      isNight: isNight,
                      child: Text(
                        'Could not load your chapters right now.',
                        style: TextStyle(color: tokens.textSecondary),
                      ),
                    ),
                  ),
                ),
                data: (entries) {
                  final filtered = _selectedMoodKey == null
                      ? entries
                      : entries.where((e) {
                          final mName =
                              moodById[e.moodId]?.name.toLowerCase() ?? '';
                          return mName.contains(_selectedMoodKey!);
                        }).toList();
                  final visible = filtered.take(5).toList();

                  if (visible.isEmpty) {
                    return SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(68, 2, 16, 14),
                        child: SanctuarySurfaceCard(
                          def: def,
                          isNight: isNight,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 22,
                          ),
                          child: Column(
                            children: [
                              AnimatedGifIcon(
                                AppGifIcons.bookOnHomeScreen,
                                themeId: def.id,
                                size: 58,
                                circular: true,
                                padding: 4,
                                backgroundColor: Colors.transparent,
                                fallbackIcon: Icons.menu_book_rounded,
                                fallbackColor: tokens.ornamentGold,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                _selectedMoodKey != null
                                    ? 'No chapters with this mood yet.'
                                    : 'Your first chapter awaits.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontFamily: def.headingFontFamily ?? 'serif',
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  color: tokens.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Tap the write button to begin today\'s page.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: tokens.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }

                  return SliverPadding(
                    padding: const EdgeInsets.fromLTRB(68, 0, 16, 0),
                    sliver: SliverList.separated(
                      itemCount: visible.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final entry = visible[index];
                        final mood = moodById[entry.moodId];
                        return SanctuaryChapterCard(
                          def: def,
                          isNight: isNight,
                          entryId: entry.id,
                          date: entry.entryDate,
                          title: entry.title ?? 'Untitled Page',
                          preview: _plainSnippet(entry.content),
                          moodName: mood?.name,
                          isFavorite: favoriteIds.contains(entry.id),
                          showArtwork: showArt,
                          onToggleFavorite: () => _toggleFavorite(entry.id),
                          onTap: () => context.push(
                            RouteNames.diaryEntryPath(entry.id),
                          ),
                        );
                      },
                    ),
                  );
                },
              ),

              // ── Quick Sanctuary Actions (Templates, My World Studio, & Jar fallback) ──
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(68, 14, 16, 12),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (!hasRailGratitude)
                        _QuickSanctuaryChip(
                          icon: Icons.auto_awesome_outlined,
                          assetIconPath: jarPalette.iconAssetPath,
                          label: 'Gratitude Jar',
                          tokens: tokens,
                          onTap: () => context.push(RouteNames.gratitude),
                        ),
                      _QuickSanctuaryChip(
                        icon: Icons.dashboard_customize_outlined,
                        label: 'Templates',
                        tokens: tokens,
                        onTap: () => context.push(RouteNames.templates),
                      ),
                      if (def.id == SanctuaryThemeId.myWorld)
                        _QuickSanctuaryChip(
                          icon: Icons.palette_outlined,
                          label: 'Edit My World',
                          tokens: tokens,
                          onTap: () => context.push(RouteNames.myWorldStudio),
                        ),
                    ],
                  ),
                ),
              ),

              // ── Inspirational Quote Panel ──
              if (showQuote)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(68, 0, 16, 20),
                    child: SanctuaryQuotePanel(
                      def: def,
                      isNight: isNight,
                    ),
                  ),
                ),

              const SliverToBoxAdapter(child: SizedBox(height: 112)),
            ],
          ),

          // ── Classic-style Always-Visible Left Quick-Action Rail (Themed Icons) ──
          if (activeShortcuts.isNotEmpty)
            Positioned(
              left: 12,
              bottom: 16,
              child: _LeftTimelineShortcutRail(
                shortcuts: activeShortcuts,
                themeId: def.id,
                tokens: tokens,
                isNight: isNight,
                gratitudeJarIconAsset: jarPalette.iconAssetPath,
                onTap: _openHomeShortcut,
              ),
            ),
        ],
      ),
    );
  }
}

class _QuickSanctuaryChip extends StatelessWidget {
  const _QuickSanctuaryChip({
    required this.icon,
    required this.label,
    required this.tokens,
    required this.onTap,
    this.assetIconPath,
  });

  final IconData icon;
  final String? assetIconPath;
  final String label;
  final SanctuaryColorTokens tokens;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      avatar: assetIconPath != null
          ? Image.asset(
              assetIconPath!,
              width: 20,
              height: 20,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) =>
                  Icon(icon, size: 16, color: tokens.primaryAccent),
            )
          : Icon(icon, size: 16, color: tokens.primaryAccent),
      label: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: tokens.textPrimary,
        ),
      ),
      backgroundColor: tokens.surface,
      side: BorderSide(color: tokens.border),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      onPressed: onTap,
    );
  }
}

/// Classic-style floating vertical stack of circular quick-action buttons on
/// the left edge of Timeline, styled with each Sanctuary's own surface, accent,
/// glass frost, and color-matched animated GIF icon pack.
class _LeftTimelineShortcutRail extends StatelessWidget {
  const _LeftTimelineShortcutRail({
    required this.shortcuts,
    required this.themeId,
    required this.tokens,
    required this.isNight,
    required this.gratitudeJarIconAsset,
    required this.onTap,
  });

  final List<HomeQuickShortcut> shortcuts;
  final SanctuaryThemeId themeId;
  final SanctuaryColorTokens tokens;
  final bool isNight;
  final String gratitudeJarIconAsset;
  final ValueChanged<HomeQuickShortcut> onTap;

  String _gifFor(HomeQuickShortcut s) => switch (s) {
        HomeQuickShortcut.gratitudeJar => AppGifIcons.gratitudeJar,
        HomeQuickShortcut.timeCapsules => AppGifIcons.timeCapsule,
        HomeQuickShortcut.aiInsights => AppGifIcons.aiInsight,
        HomeQuickShortcut.visitedMap => AppGifIcons.location,
        HomeQuickShortcut.studyBuddy => AppGifIcons.reminder,
        HomeQuickShortcut.templates => AppGifIcons.diary,
        HomeQuickShortcut.voiceJournal => AppGifIcons.musicNote,
        HomeQuickShortcut.waxSeal => AppGifIcons.waxSeal,
        HomeQuickShortcut.relaxSounds => AppGifIcons.musicBox,
      };

  IconData _fallbackIconFor(HomeQuickShortcut s) => switch (s) {
        HomeQuickShortcut.gratitudeJar => Icons.volunteer_activism_outlined,
        HomeQuickShortcut.timeCapsules => Icons.hourglass_bottom_rounded,
        HomeQuickShortcut.aiInsights => Icons.insights_rounded,
        HomeQuickShortcut.visitedMap => Icons.public_rounded,
        HomeQuickShortcut.studyBuddy => Icons.cruelty_free_rounded,
        HomeQuickShortcut.templates => Icons.auto_awesome_mosaic_outlined,
        HomeQuickShortcut.voiceJournal => Icons.mic_none_rounded,
        HomeQuickShortcut.waxSeal => Icons.workspace_premium_outlined,
        HomeQuickShortcut.relaxSounds => Icons.music_note_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final maxH = (MediaQuery.sizeOf(context).height * 0.48).clamp(150.0, 380.0);
    final isGlass = tokens.isGlass;
    return ConstrainedBox(
      key: const Key('timeline_left_shortcuts_rail'),
      constraints: BoxConstraints(maxHeight: maxH),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < shortcuts.length; i++) ...[
              if (i > 0) const SizedBox(height: 10),
              Tooltip(
                message: shortcuts[i].label,
                child: Semantics(
                  button: true,
                  label: shortcuts[i].label,
                  child: ClipOval(
                    child: BackdropFilter(
                      filter: isGlass
                          ? ImageFilter.blur(sigmaX: 12, sigmaY: 12)
                          : ImageFilter.blur(sigmaX: 0, sigmaY: 0),
                      child: Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isGlass
                              ? tokens.surface.withValues(
                                  alpha: isNight ? 0.72 : 0.80,
                                )
                              : (isNight ? tokens.surface : Colors.white),
                          border: Border.all(
                            color: isGlass
                                ? tokens.border
                                : tokens.primaryAccent.withValues(
                                    alpha: isNight ? 0.55 : 0.42,
                                  ),
                            width: 1.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: isGlass
                                  ? tokens.primaryAccent.withValues(alpha: 0.22)
                                  : Colors.black.withValues(
                                      alpha: isNight ? 0.42 : 0.14,
                                    ),
                              blurRadius: 10,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Material(
                          color: Colors.transparent,
                          shape: const CircleBorder(),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            key: ValueKey('timeline_shortcut_${shortcuts[i].id}'),
                            customBorder: const CircleBorder(),
                            onTap: () => onTap(shortcuts[i]),
                            child: Center(
                              child: switch (shortcuts[i]) {
                                HomeQuickShortcut.gratitudeJar => Image.asset(
                                    gratitudeJarIconAsset,
                                    width: 31,
                                    height: 31,
                                    fit: BoxFit.contain,
                                    errorBuilder: (_, __, ___) => Icon(
                                      _fallbackIconFor(shortcuts[i]),
                                      size: 20,
                                      color: tokens.primaryAccent,
                                    ),
                                  ),
                                HomeQuickShortcut.studyBuddy => BunBunThemeIcon(
                                    themeId: themeId,
                                    size: 32,
                                  ),
                                _ => AnimatedGifIcon(
                                    _gifFor(shortcuts[i]),
                                    themeId: themeId,
                                    size: 32,
                                    circular: true,
                                    padding: 2,
                                    backgroundColor: Colors.transparent,
                                    fallbackIcon:
                                        _fallbackIconFor(shortcuts[i]),
                                    fallbackColor: tokens.primaryAccent,
                                  ),
                              },
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
