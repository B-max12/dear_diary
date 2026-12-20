import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/route_names.dart';
import '../../../core/theme_engine/sanctuary_theme_id.dart';
import '../../../core/theme_engine/sanctuary_theme_provider.dart';
import '../../../core/theme_engine/sanctuary_theme_tokens.dart';
import '../../../core/utils/date_format.dart';
import '../../../domain/entities/app_customizations.dart';
import '../../../domain/entities/mood.dart';
import '../../providers/customization_providers.dart';
import '../../providers/diary_screen_providers.dart';
import '../../providers/favorite_entries_provider.dart';
import '../../providers/security_providers.dart';
import '../../providers/session_provider.dart';
import '../../widgets/relax_sounds_sheet.dart';
import '../../widgets/sanctuary/sanctuary_widgets.dart';

/// Pixel-faithful Personal Sanctuary Timeline screen powering:
/// Storybook, The Typewriter, Jade Serenity, Ethereal Glass, and My World.
///
/// Uses 100% real local diary entries, profile display name, real moods,
/// real favorite persistence, real search, and real security lock controls.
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
    final cleaned = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
    return cleaned;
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

    final now = DateTime.now();
    final isNight = atmosphere.resolveIsNight(Theme.of(context).brightness, now);
    final tokens = def.tokensFor(isNight);

    final rawName = (session?.displayName ?? '').trim();
    final greeting = rawName.isEmpty || rawName == 'My journal'
        ? DiaryDateFormat.greeting(now)
        : '${DiaryDateFormat.greeting(now)}, $rawName';

    final showQuote = def.myWorldConfig?.showQuotePanel ?? true;
    final showArt = def.myWorldConfig?.showCardArtwork ?? true;

    return Scaffold(
      backgroundColor: tokens.background,
      body: Stack(
        children: [
          // Subtle paper/ambient surface texture behind scroll view
          if (!tokens.isGlass)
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

          // Main natural scrolling timeline (PageStorageKey restores exact scroll position on return)
          CustomScrollView(
            key: PageStorageKey<String>('sanctuary_timeline_scroll_${def.id.name}'),
            slivers: [
              // ── Illustrated Hero Header + Overlapping Greeting Card (single Stack so card never clips under header) ──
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

              // ── "How are you feeling today?" 5 Illustrated Moods ──
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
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
                        color: tokens.textPrimary,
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
                          foregroundColor: tokens.textPrimary,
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

              // ── Real Diary Entries Rendered as Handcrafted Book Cards ──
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
                        padding: const EdgeInsets.fromLTRB(16, 2, 16, 14),
                        child: SanctuarySurfaceCard(
                          def: def,
                          isNight: isNight,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 22,
                          ),
                          child: Column(
                            children: [
                              Icon(
                                Icons.menu_book_rounded,
                                size: 36,
                                color: tokens.ornamentGold,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                _selectedMoodKey != null
                                    ? 'No chapters with this mood yet.'
                                    : 'Your first chapter awaits.',
                                style: TextStyle(
                                  fontFamily: def.headingFontFamily ?? 'serif',
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  color: tokens.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Tap below to begin writing today\'s page.',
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

                  final activeShortcuts = custom.homeShortcuts
                      .map(HomeQuickShortcut.byId)
                      .whereType<HomeQuickShortcut>()
                      .take(HomeQuickShortcut.maxActive)
                      .toList();

                  return SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    sliver: SliverToBoxAdapter(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (activeShortcuts.isNotEmpty) ...[
                            _LeftTimelineShortcutRail(
                              shortcuts: activeShortcuts,
                              tokens: tokens,
                              isNight: isNight,
                              onTap: _openHomeShortcut,
                            ),
                            const SizedBox(width: 8),
                          ],
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                for (var index = 0; index < visible.length; index++) ...[
                                  if (index > 0) const SizedBox(height: 12),
                                  Builder(
                                    builder: (context) {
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
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),

              // ── Signature Leather / Jade / Glass "Write a new page" Button ──
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
                  child: SanctuaryWriteButton(
                    def: def,
                    isNight: isNight,
                    onTap: () => _openNewPage(def.id, moods),
                  ),
                ),
              ),

              // ── Quick Sanctuary Actions Row (Gratitude Jar, Templates, Studio) ──
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _QuickSanctuaryChip(
                        icon: Icons.auto_awesome_outlined,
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

              // ── Inspirational Quote Parchment Panel ──
              if (showQuote)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                    child: SanctuaryQuotePanel(
                      def: def,
                      isNight: isNight,
                    ),
                  ),
                ),

              const SliverToBoxAdapter(child: SizedBox(height: 84)),
            ],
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
  });

  final IconData icon;
  final String label;
  final dynamic tokens;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      avatar: Icon(icon, size: 16, color: tokens.primaryAccent),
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

/// Compact left-side rail displaying the user's chosen & ordered 4 shortcuts
/// on the left of Timeline without crowding or obscuring chapter cards.
class _LeftTimelineShortcutRail extends StatelessWidget {
  const _LeftTimelineShortcutRail({
    required this.shortcuts,
    required this.tokens,
    required this.isNight,
    required this.onTap,
  });

  final List<HomeQuickShortcut> shortcuts;
  final SanctuaryColorTokens tokens;
  final bool isNight;
  final ValueChanged<HomeQuickShortcut> onTap;

  IconData _iconFor(HomeQuickShortcut s) => switch (s) {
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
    return Column(
      key: const Key('timeline_left_shortcuts_rail'),
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < shortcuts.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          Tooltip(
            message: shortcuts[i].label,
            child: Semantics(
              button: true,
              label: shortcuts[i].label,
              child: Material(
                color: tokens.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(
                    color: tokens.border.withValues(alpha: 0.8),
                  ),
                ),
                elevation: isNight ? 0 : 1,
                child: InkWell(
                  key: ValueKey('timeline_shortcut_${shortcuts[i].id}'),
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => onTap(shortcuts[i]),
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: Icon(
                      _iconFor(shortcuts[i]),
                      size: 20,
                      color: tokens.primaryAccent,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
