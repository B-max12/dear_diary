import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/routing/route_names.dart';
import '../../../core/theme/app_gif_icons.dart';
import '../../../core/theme_engine/sanctuary_theme_id.dart';
import '../../../core/theme_engine/sanctuary_theme_provider.dart';
import '../../../core/utils/date_format.dart';
import '../../../domain/entities/app_customizations.dart';
import '../../../domain/entities/category.dart';
import '../../../domain/entities/diary_entry.dart';
import '../../../domain/entities/diary_entry_patch.dart';
import '../../../domain/entities/mood.dart';
import '../../providers/customization_providers.dart';
import '../../providers/diary_providers.dart';
import '../../providers/diary_screen_providers.dart';
import '../../providers/gratitude_providers.dart';
import '../../providers/lookup_providers.dart';
import '../../providers/memory_providers.dart';
import '../../providers/session_provider.dart';
import '../../providers/streak_providers.dart';
import '../../widgets/app_error.dart';
import '../../widgets/app_loading.dart';
import '../../widgets/bunbun_theme_icon.dart';
import '../../widgets/entry_card.dart';
import '../../widgets/floating_music_pill.dart';
import '../../widgets/on_this_day_card.dart';
import '../../widgets/relax_sounds_sheet.dart';
import '../../widgets/streak_flame_badge.dart';
import '../../widgets/writing_templates_sheet.dart';
import 'sanctuary_timeline_view.dart';

/// Home timeline screen: simple clean greeting, floating quick actions,
/// round icon-only write button, and today's entries with batch selection.
class TodayScreen extends ConsumerStatefulWidget {
  const TodayScreen({super.key});

  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends ConsumerState<TodayScreen> {
  final _timelineScroll = ScrollController();

  @override
  void dispose() {
    _timelineScroll.dispose();
    super.dispose();
  }

  final Set<String> _selectedIds = <String>{};

  bool get _isSelecting => _selectedIds.isNotEmpty;

  void _toggleSelection(String id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
      } else {
        _selectedIds.add(id);
      }
    });
  }

  void _clearSelection() {
    if (_selectedIds.isEmpty) return;
    setState(() => _selectedIds.clear());
  }

  Future<void> _assignCategoryBatch(List<Category> categories) async {
    if (categories.isEmpty || _selectedIds.isEmpty) return;

    final chosen = await showModalBottomSheet<Category>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) {
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Text(
                  'Assign Category to ${_selectedIds.length} Entries',
                  style: Theme.of(sheetCtx).textTheme.titleMedium,
                ),
              ),
              for (final cat in categories)
                ListTile(
                  leading: const Icon(Icons.label_outline),
                  title: Text(cat.name),
                  onTap: () => Navigator.pop(sheetCtx, cat),
                ),
            ],
          ),
        );
      },
    );

    if (chosen == null || !mounted) return;
    final repo = ref.read(diaryRepositoryProvider);
    final ids = _selectedIds.toList();
    for (final id in ids) {
      await repo.update(
        id,
        DiaryEntryPatch(categoryId: FieldPatch.set(chosen.id)),
      );
    }
    _clearSelection();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Updated ${ids.length} entries to "${chosen.name}".'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _trashSelectedBatch() async {
    if (_selectedIds.isEmpty) return;
    final count = _selectedIds.length;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text('Move $count ${count == 1 ? 'entry' : 'entries'} to Trash?'),
        content: const Text(
          'Selected entries will be moved to Trash and can be restored later.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogCtx).colorScheme.error,
              foregroundColor: Theme.of(dialogCtx).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: const Text('Move to Trash'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    final repo = ref.read(diaryRepositoryProvider);
    final ids = _selectedIds.toList();
    for (final id in ids) {
      await repo.delete(id);
    }
    _clearSelection();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Moved $count ${count == 1 ? 'entry' : 'entries'} to Trash.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // Ensures default categories/moods are seeded (idempotent).
    ref.watch(lookupSeedingProvider);

    final activeSanctuary = ref.watch(activeSanctuaryIdProvider);
    if (activeSanctuary.usesSanctuaryChrome) {
      return const SanctuaryTimelineView();
    }

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final now = DateTime.now();

    final session = ref.watch(sessionProvider).value;
    final name = (session?.displayName ?? '').trim();
    final greeting = name.isEmpty || name == 'My journal'
        ? DiaryDateFormat.greeting(now)
        : '${DiaryDateFormat.greeting(now)}, $name';

    final entries = ref.watch(allEntriesProvider);
    final displayCategories =
        ref.watch(displayCategoriesProvider).value ?? const <Category>[];
    final displayMoods =
        ref.watch(displayMoodsProvider).value ?? const <Mood>[];
    final onThisDayMemories = ref.watch(onThisDayMemoriesProvider);
    final custom = ref.watch(appCustomizationsProvider);
    final moodLookup = {for (final m in displayMoods) m.id: m};
    final activeShortcuts = custom.homeShortcuts
        .map(
          (id) => HomeQuickShortcut.values
              .where((s) => s.id == id)
              .firstOrNull,
        )
        .whereType<HomeQuickShortcut>()
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (custom.appIcon.previewAsset != null) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.asset(
                  custom.appIcon.previewAsset!,
                  width: 28,
                  height: 28,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Text(
                custom.effectiveAppName != 'Dear Diary'
                    ? custom.effectiveAppName
                    : AppLocalizations.tr(custom.localeCode, 'timeline'),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          const Padding(
            padding: EdgeInsets.only(right: 6),
            child: Center(child: FloatingMusicPill()),
          ),
          IconButton(
            icon: const AnimatedGifIcon(
              AppGifIcons.music,
              size: 28,
              circular: true,
              padding: 3,
              fallbackIcon: Icons.music_note_rounded,
            ),
            tooltip: 'Relaxing Sounds',
            onPressed: () => showRelaxSoundsSheet(context),
          ),
          IconButton(
            icon: const AnimatedGifIcon(
              AppGifIcons.search,
              size: 28,
              circular: true,
              padding: 3,
              fallbackIcon: Icons.search_rounded,
            ),
            tooltip: 'Search Memories',
            onPressed: () => context.push(RouteNames.search),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Center(
              child: StreakFlameBadge(
                status: ref.watch(streakStatusProvider),
                compact: true,
              ),
            ),
          ),
          IconButton(
            icon: const AnimatedGifIcon(
              AppGifIcons.settings,
              size: 28,
              circular: true,
              padding: 3,
              fallbackIcon: Icons.settings_outlined,
            ),
            tooltip: 'Settings',
            onPressed: () => context.push(RouteNames.settings),
          ),
        ],
      ),
      floatingActionButton: _isSelecting
          ? null
          : Tooltip(
              message: 'Write',
              child: Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white,
                  border: Border.all(
                    color: theme.colorScheme.primary.withValues(
                      alpha: isDark ? 0.75 : 0.45,
                    ),
                    width: 2.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: theme.colorScheme.primary.withValues(
                        alpha: isDark ? 0.45 : 0.25,
                      ),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                    BoxShadow(
                      color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.10),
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
                    customBorder: const CircleBorder(),
                    onTap: () => context.push(RouteNames.diaryNew),
                    child: const Center(
                      child: AnimatedGifIcon(
                        AppGifIcons.write,
                        size: 40,
                        circular: true,
                        padding: 4,
                        fallbackIcon: Icons.edit_outlined,
                      ),
                    ),
                  ),
                ),
              ),
            ),
      bottomNavigationBar: _isSelecting
          ? Container(
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHigh,
                border: Border(top: BorderSide(color: theme.dividerColor)),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: SafeArea(
                top: false,
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.close),
                      tooltip: 'Cancel selection',
                      onPressed: _clearSelection,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${_selectedIds.length} selected',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Spacer(),
                    IconButton.outlined(
                      tooltip: 'Set Category',
                      icon: const Icon(Icons.label_outline),
                      onPressed: displayCategories.isEmpty
                          ? null
                          : () => _assignCategoryBatch(displayCategories),
                    ),
                    const SizedBox(width: 8),
                    IconButton.outlined(
                      color: theme.colorScheme.error,
                      tooltip: 'Move to Trash (${_selectedIds.length})',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: _trashSelectedBatch,
                    ),
                  ],
                ),
              ),
            )
          : null,
      body: SafeArea(
        child: Stack(
          children: [
            Scrollbar(
              controller: _timelineScroll,
              thumbVisibility: true,
              child: ListView(
                controller: _timelineScroll,
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 140),
                children: [
                  // ── Simple, Clean Greeting Header ────────────────────
                  Semantics(
                    header: true,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 4, bottom: 2),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            greeting,
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            DiaryDateFormat.longDate(now),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),

                  // ── On This Day Memories ──────────────────────────────
                  if (onThisDayMemories.isNotEmpty)
                    OnThisDayCard(
                      memories: onThisDayMemories,
                      moodLookup: moodLookup,
                    ),

                  // ── Recent & Today's entries (consistent with all other UIs) ──
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'TIMELINE ENTRIES',
                          style: theme.textTheme.labelLarge,
                        ),
                      ),
                      TextButton(
                        onPressed: () => context.push(RouteNames.diary),
                        child: const Text('View All'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  entries.when(
                    loading: () => const AppLoading(),
                    error: (_, __) => AppError(
                      message: "Couldn't load your entries.",
                      onRetry: () => ref.invalidate(allEntriesProvider),
                    ),
                    data: (list) {
                      if (list.isEmpty) {
                        return ClipRRect(
                          borderRadius: BorderRadius.circular(20),
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                vertical: 28,
                                horizontal: 20,
                              ),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    isDark
                                        ? Colors.white.withValues(alpha: 0.08)
                                        : Colors.white.withValues(alpha: 0.82),
                                    isDark
                                        ? Colors.white.withValues(alpha: 0.03)
                                        : Colors.white.withValues(alpha: 0.65),
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: isDark
                                      ? Colors.white.withValues(alpha: 0.12)
                                      : Colors.white.withValues(alpha: 0.85),
                                  width: 1.2,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: isDark
                                        ? Colors.black.withValues(alpha: 0.35)
                                        : const Color(0xFFD6C8B5)
                                            .withValues(alpha: 0.40),
                                    blurRadius: 14,
                                    offset: const Offset(0, 5),
                                  ),
                                ],
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const AnimatedGifIcon(
                                    AppGifIcons.bookOnHomeScreen,
                                    size: 72,
                                    circular: true,
                                    padding: 6,
                                    fallbackIcon: Icons.auto_stories_outlined,
                                  ),
                                  const SizedBox(height: 14),
                                  Text(
                                    'No memories yet.\nEvery great story starts with one page.',
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant,
                                      height: 1.4,
                                    ),
                                  ),
                                  const SizedBox(height: 20),
                                  Wrap(
                                    alignment: WrapAlignment.center,
                                    spacing: 12,
                                    runSpacing: 10,
                                    children: [
                                      FilledButton.icon(
                                        style: FilledButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 18,
                                            vertical: 12,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(14),
                                          ),
                                          elevation: 2,
                                        ),
                                        onPressed: () =>
                                            context.push(RouteNames.diaryNew),
                                        icon: const AnimatedGifIcon(
                                          AppGifIcons.write,
                                          size: 22,
                                          circular: true,
                                          padding: 2,
                                          fallbackIcon: Icons.edit_outlined,
                                        ),
                                        label: const Text("Write Today's Entry"),
                                      ),
                                      FilledButton.tonalIcon(
                                        style: FilledButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 16,
                                            vertical: 12,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(14),
                                          ),
                                        ),
                                        onPressed: () async {
                                          final tpl = await showWritingTemplatesSheet(
                                            context,
                                          );
                                          if (tpl != null && context.mounted) {
                                            context.push(
                                              RouteNames.guidedTemplate,
                                              extra: tpl,
                                            );
                                          }
                                        },
                                        icon: const Icon(
                                          Icons.auto_stories_rounded,
                                          size: 20,
                                        ),
                                        label: const Text('Browse Templates'),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }
                      final todayEntries = list
                          .where(
                            (e) =>
                                e.entryDate.year == now.year &&
                                e.entryDate.month == now.month &&
                                e.entryDate.day == now.day,
                          )
                          .toList();
                      final earlierEntries = list
                          .where(
                            (e) =>
                                e.entryDate.year != now.year ||
                                e.entryDate.month != now.month ||
                                e.entryDate.day != now.day,
                          )
                          .take(25)
                          .toList();

                      Widget buildEntryTile(DiaryEntry entry, {required bool showDate}) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: EntryCard(
                            entry: entry,
                            showDate: showDate,
                            category: _categoryOf(
                              displayCategories,
                              entry.categoryId,
                            ),
                            mood: _moodOf(displayMoods, entry.moodId),
                            selected: _selectedIds.contains(entry.id),
                            selectionMode: _isSelecting,
                            onLongPress: () => _toggleSelection(entry.id),
                            onTap: () => _isSelecting
                                ? _toggleSelection(entry.id)
                                : context.push(
                                    RouteNames.diaryEntryPath(entry.id),
                                  ),
                          ),
                        );
                      }

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (todayEntries.isNotEmpty) ...[
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Text(
                                'TODAY',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  letterSpacing: 1.1,
                                  fontWeight: FontWeight.w700,
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                            for (final entry in todayEntries)
                              buildEntryTile(entry, showDate: false),
                          ],
                          if (earlierEntries.isNotEmpty) ...[
                            if (todayEntries.isNotEmpty)
                              const SizedBox(height: 8),
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Text(
                                'RECENT MEMORIES',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  letterSpacing: 1.1,
                                  fontWeight: FontWeight.w700,
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                            for (final entry in earlierEntries)
                              buildEntryTile(entry, showDate: true),
                          ],
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
            if (!_isSelecting && activeShortcuts.isNotEmpty)
              Positioned(
                left: 14,
                bottom: 16,
                child: _HomeSideQuickButtons(
                  shortcuts: activeShortcuts,
                  gratitudeJarIconAsset:
                      ref.watch(resolvedGratitudeJarPaletteProvider).iconAssetPath,
                  onTapShortcut: (shortcut) {
                    switch (shortcut) {
                      case HomeQuickShortcut.gratitudeJar:
                        context.push(RouteNames.gratitude);
                      case HomeQuickShortcut.timeCapsules:
                        context.push(RouteNames.timeCapsules);
                      case HomeQuickShortcut.aiInsights:
                        context.push(RouteNames.analysis);
                      case HomeQuickShortcut.visitedMap:
                        context.push(RouteNames.footsteps);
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
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Vertical stack of circular quick-action buttons on the left side of Home,
/// where every icon fits seamlessly onto a uniform white circular surface.
class _HomeSideQuickButtons extends StatelessWidget {
  const _HomeSideQuickButtons({
    required this.shortcuts,
    required this.gratitudeJarIconAsset,
    required this.onTapShortcut,
  });

  final List<HomeQuickShortcut> shortcuts;
  final String gratitudeJarIconAsset;
  final ValueChanged<HomeQuickShortcut> onTapShortcut;

  String _gifForShortcut(HomeQuickShortcut s) => switch (s) {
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final border = isDark
        ? Colors.white.withValues(alpha: 0.35)
        : const Color(0xFFE2D4C0);
    final maxH = (MediaQuery.sizeOf(context).height * 0.50).clamp(150.0, 420.0);

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxH),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < shortcuts.length; i++) ...[
              if (i > 0) const SizedBox(height: 10),
              _MiniRoundSideButton(
                tooltip: shortcuts[i].label,
                assetPath: _gifForShortcut(shortcuts[i]),
                staticPngAssetPath: switch (shortcuts[i]) {
                  HomeQuickShortcut.gratitudeJar => gratitudeJarIconAsset,
                  HomeQuickShortcut.studyBuddy =>
                    BunBunThemeIcon.assetFor(SanctuaryThemeId.classic),
                  _ => null,
                },
                iconColor: shortcuts[i] == HomeQuickShortcut.aiInsights
                    ? theme.colorScheme.primary
                    : shortcuts[i].accentColor,
                borderColor: border,
                onTap: () => onTapShortcut(shortcuts[i]),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MiniRoundSideButton extends StatefulWidget {
  const _MiniRoundSideButton({
    required this.tooltip,
    required this.assetPath,
    required this.borderColor,
    required this.onTap,
    this.staticPngAssetPath,
    this.iconColor,
  });

  final String tooltip;
  final String assetPath;
  final String? staticPngAssetPath;
  final Color? iconColor;
  final Color borderColor;
  final VoidCallback onTap;

  @override
  State<_MiniRoundSideButton> createState() => _MiniRoundSideButtonState();
}

class _MiniRoundSideButtonState extends State<_MiniRoundSideButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );
    _scale = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.86), weight: 35),
      TweenSequenceItem(tween: Tween(begin: 0.86, end: 1.12), weight: 40),
      TweenSequenceItem(tween: Tween(begin: 1.12, end: 1.0), weight: 25),
    ]).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOut));
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Tooltip(
      message: widget.tooltip,
      child: ScaleTransition(
        scale: _scale,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white,
            border: Border.all(color: widget.borderColor, width: 1.5),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.14),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () {
                _ctrl.forward(from: 0.0);
                widget.onTap();
              },
              child: Center(
                child: widget.staticPngAssetPath != null
                    ? Image.asset(
                        widget.staticPngAssetPath!,
                        width: 32,
                        height: 32,
                        fit: BoxFit.contain,
                        semanticLabel: widget.tooltip,
                        errorBuilder: (_, __, ___) => AnimatedGifIcon(
                          widget.assetPath,
                          size: 34,
                          circular: true,
                          padding: 3,
                          fallbackColor: widget.iconColor,
                        ),
                      )
                    : AnimatedGifIcon(
                        widget.assetPath,
                        size: 34,
                        circular: true,
                        padding: 3,
                        fallbackColor: widget.iconColor,
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Category? _categoryOf(List<Category> categories, String? id) {
  if (id == null) return null;
  for (final category in categories) {
    if (category.id == id) return category;
  }
  return null;
}

Mood? _moodOf(List<Mood> moods, String? id) {
  if (id == null) return null;
  for (final mood in moods) {
    if (mood.id == id) return mood;
  }
  return null;
}
