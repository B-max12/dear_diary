import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/navigation_extensions.dart';
import '../../../core/routing/route_names.dart';
import '../../widgets/bunbun_theme_icon.dart';
import '../../../core/theme/app_gif_icons.dart';
import '../../../core/theme_engine/sanctuary_theme_id.dart';
import '../../../core/theme_engine/sanctuary_theme_provider.dart';
import '../../../domain/entities/app_customizations.dart';
import '../../providers/customization_providers.dart';
import '../../providers/theme_providers.dart';
import '../../widgets/vintage_theme_selector.dart';

/// StoryPad-inspired `Settings → General → Customizations` screen:
/// Theme Mode, Color Seed, App Icon & App Name, Font Size/Family/Weight,
/// Day Colors, List Style, and Home App Shortcuts.
class CustomizationsScreen extends ConsumerWidget {
  const CustomizationsScreen({super.key});

  static const List<String> _weekdays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final custom = ref.watch(appCustomizationsProvider);
    final notifier = ref.read(appCustomizationsProvider.notifier);
    final themeMode = ref.watch(themeModeProvider);
    final sanctuaryDef = ref.watch(activeSanctuaryThemeProvider);
    final atmosphere = ref.watch(sanctuaryAtmosphereProvider);
    final isNight = atmosphere.resolveIsNight(theme.brightness, DateTime.now());
    final useSanctuary = sanctuaryDef.id.usesSanctuaryChrome;
    final tokens = sanctuaryDef.tokensFor(isNight);

    return Scaffold(
      backgroundColor: useSanctuary ? tokens.background : null,
      appBar: AppBar(
        backgroundColor: useSanctuary ? tokens.surface : null,
        foregroundColor: useSanctuary ? tokens.textPrimary : null,
        leading: const AppBackButton(fallbackRoute: RouteNames.settings),
        title: const Text('Customizations'),
        actions: [
          PopupMenuButton<String>(
            onSelected: (val) {
              if (val == 'reset') {
                notifier.resetAppearance();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Customizations reset to defaults.')),
                );
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'reset',
                child: Row(
                  children: [
                    Icon(Icons.refresh, size: 18),
                    SizedBox(width: 10),
                    Text('Reset to Defaults'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 48),
        children: [
          _SectionHeader(title: 'Appearance', theme: theme),
          ListTile(
            leading: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(9),
                color: custom.uiStyle.accentColor.withValues(alpha: 0.18),
                border: Border.all(color: custom.uiStyle.accentColor),
              ),
              child: Center(
                child: Text(
                  custom.uiStyle.emoji,
                  style: const TextStyle(fontSize: 16),
                ),
              ),
            ),
            title: const Text('Choose a UI (Personal Sanctuaries)'),
            subtitle: Text('${custom.uiStyle.label} (Active)'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push(RouteNames.chooseUi),
          ),
          ListTile(
            leading: const Icon(Icons.auto_fix_high_rounded),
            title: const Text('My World Studio'),
            subtitle: const Text(
              'Customize wallpaper, colors, typography, moods & materials',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push(RouteNames.myWorldStudio),
          ),
          ListTile(
            leading: Icon(ref.watch(sanctuaryAtmosphereProvider).icon),
            title: const Text('Sanctuary Atmosphere'),
            subtitle: Text(ref.watch(sanctuaryAtmosphereProvider).label),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _pickAtmosphere(context, ref),
          ),
          if (custom.uiStyle == AppUiStyle.classicDearDiary) ...[
            ListTile(
              key: const Key('consolidated_theme_mode_tile'),
              leading: themeMode == ThemeMode.system
                  ? Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFFF59E0B), Color(0xFF1E293B)],
                        ),
                      ),
                      child: const Icon(
                        Icons.brightness_auto_rounded,
                        size: 18,
                        color: Colors.white,
                      ),
                    )
                  : AnimatedGifIcon(
                      themeMode == ThemeMode.dark
                          ? AppGifIcons.nightMode
                          : AppGifIcons.lightMode,
                      size: 28,
                      fallbackIcon: Icons.brightness_6_outlined,
                    ),
              title: const Text('Theme Mode'),
              subtitle: Text(
                switch (themeMode) {
                  ThemeMode.light => 'Light',
                  ThemeMode.dark => 'Dark',
                  ThemeMode.system => 'System Default',
                },
              ),
              trailing: SegmentedButton<ThemeMode>(
                showSelectedIcon: false,
                style: const ButtonStyle(visualDensity: VisualDensity.compact),
                segments: const [
                  ButtonSegment(value: ThemeMode.light, icon: Icon(Icons.light_mode_outlined, size: 16)),
                  ButtonSegment(value: ThemeMode.dark, icon: Icon(Icons.dark_mode_outlined, size: 16)),
                  ButtonSegment(value: ThemeMode.system, icon: Icon(Icons.brightness_auto_outlined, size: 16)),
                ],
                selected: {themeMode},
                onSelectionChanged: (s) =>
                    ref.read(themeModeProvider.notifier).setThemeMode(s.first),
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: VintageThemeSelector(),
            ),
          ],
          ListTile(
            leading: CircleAvatar(
              radius: 14,
              backgroundColor: custom.colorSeed ?? theme.colorScheme.primary,
            ),
            title: const Text('Color Seed'),
            subtitle: Text(
              custom.colorSeedValue == null
                  ? 'Vintage Theme Default'
                  : 'Custom Accent Color',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _pickColorSeed(context, custom, notifier),
          ),
          ListTile(
            leading: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: custom.appIcon.accentColor.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: custom.appIcon.accentColor),
              ),
              clipBehavior: Clip.antiAlias,
              child: custom.appIcon.previewAsset != null
                  ? Image.asset(custom.appIcon.previewAsset!, fit: BoxFit.cover)
                  : Center(
                      child: Text(
                        custom.appIcon.emoji,
                        style: const TextStyle(fontSize: 16),
                      ),
                    ),
            ),
            title: const Text('App Icon'),
            subtitle: Text(custom.appIcon.label),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _pickAppIcon(context, custom, notifier),
          ),
          ListTile(
            leading: const AnimatedGifIcon(
              AppGifIcons.appName,
              size: 28,
              fallbackIcon: Icons.badge_outlined,
            ),
            title: const Text('App Name'),
            subtitle: Text('${custom.effectiveAppName} (in-app & home header)'),
            trailing: const Icon(Icons.edit_outlined, size: 18),
            onTap: () => _editAppName(context, custom, notifier),
          ),

          const Divider(height: 28),
          _SectionHeader(title: 'Text & Typography', theme: theme),
          ListTile(
            leading: const AnimatedGifIcon(
              AppGifIcons.fontSize,
              size: 28,
              fallbackIcon: Icons.format_size_rounded,
            ),
            title: const Text('Font Size'),
            subtitle: Text('${custom.fontScale.label} (${(custom.fontScale.factor * 100).round()}%)'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _pickFontScale(context, custom, notifier),
          ),
          ListTile(
            leading: const AnimatedGifIcon(
              AppGifIcons.fontFamily,
              size: 28,
              fallbackIcon: Icons.font_download_outlined,
            ),
            title: const Text('Font Family'),
            subtitle: Text(custom.fontFamily.label),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _pickFontFamily(context, custom, notifier),
          ),
          ListTile(
            leading: const AnimatedGifIcon(
              AppGifIcons.fontWeight,
              size: 28,
              fallbackIcon: Icons.format_bold_rounded,
            ),
            title: const Text('Font Weight'),
            subtitle: Text(custom.fontWeight.label),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _pickFontWeight(context, custom, notifier),
          ),

          const Divider(height: 28),
          _SectionHeader(title: 'Glass & Performance', theme: theme),
          SwitchListTile(
            secondary: const Icon(Icons.blur_on_rounded),
            title: const Text('Liquid Glass on Floating Bars'),
            subtitle: const Text('Translucent optical glass styling on floating navigation and tool bars'),
            value: custom.liquidGlassFloatingBars,
            onChanged: notifier.setLiquidGlassFloatingBars,
          ),
          ListTile(
            leading: const Icon(Icons.layers_outlined),
            title: const Text('Glass Style'),
            subtitle: Text('${custom.glassStyle.label} · ${custom.glassStyle.description}'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _pickGlassStyle(context, custom, notifier),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.gradient_rounded),
            title: const Text('Frosted Top Edge on Scroll'),
            subtitle: const Text('Subtle frosted header fade while scrolling long lists'),
            value: custom.frostedTopEdgeOnScroll,
            onChanged: notifier.setFrostedTopEdgeOnScroll,
          ),
          SwitchListTile(
            secondary: const Icon(Icons.blur_off_rounded),
            title: const Text('Reduce Dynamic Blur'),
            subtitle: const Text('Replace live blur passes with crisp solid fills'),
            value: custom.reduceDynamicBlur,
            onChanged: notifier.setReduceDynamicBlur,
          ),
          SwitchListTile(
            secondary: const Icon(Icons.wb_iridescent_outlined),
            title: const Text('Lighter Liquid Glass'),
            subtitle: const Text('Airier translucency with softer blur radius'),
            value: custom.lighterLiquidGlass,
            onChanged: notifier.setLighterLiquidGlass,
          ),
          ListTile(
            leading: const Icon(Icons.speed_rounded),
            title: const Text('Lite Mode'),
            subtitle: Text(
              custom.liteMode == LiteModeSetting.auto && custom.autoLiteEngaged
                  ? 'Automatic (Engaged due to frame drops)'
                  : '${custom.liteMode.label} · ${custom.liteMode.description}',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _pickLiteMode(context, custom, notifier),
          ),

          const Divider(height: 28),
          _SectionHeader(title: 'Advanced', theme: theme),
          ListTile(
            leading: const AnimatedGifIcon(
              AppGifIcons.dayColors,
              size: 28,
              fallbackIcon: Icons.palette_outlined,
            ),
            title: const Text('Day Colors'),
            subtitle: const Text('Customize weekday badge colors (Mon–Sun)'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (int d = 1; d <= 7; d++)
                  Container(
                    width: 10,
                    height: 10,
                    margin: const EdgeInsets.only(left: 3),
                    decoration: BoxDecoration(
                      color: Color(custom.dayColors[d]!),
                      shape: BoxShape.circle,
                    ),
                  ),
                const SizedBox(width: 6),
                const Icon(Icons.chevron_right),
              ],
            ),
            onTap: () => _showDayColorsSheet(context, custom, notifier),
          ),
          ListTile(
            leading: const AnimatedGifIcon(
              AppGifIcons.listStyle,
              size: 28,
              fallbackIcon: Icons.view_agenda_outlined,
            ),
            title: const Text('List Style'),
            subtitle: Text(
              '${custom.listPreviewLines} preview lines · '
              '${custom.listShowMood ? "Mood" : "No mood"} · '
              '${custom.listShowTime ? "Time" : "No time"}',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _showListStyleSheet(context, custom, notifier),
          ),
          ListTile(
            key: const Key('customizations_shortcuts_tile'),
            leading: const AnimatedGifIcon(
              AppGifIcons.appIcons,
              size: 28,
              circular: true,
              padding: 2,
              fallbackIcon: Icons.bolt_rounded,
            ),
            title: const Text('Home Shortcuts (Up to 4)'),
            subtitle: Text('${custom.homeShortcuts.take(4).length} of 4 shortcuts shown on left of Timeline · Tap to choose & reorder'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _showShortcutsSheet(context, custom, notifier),
          ),
          ListTile(
            leading: const Icon(Icons.waving_hand_outlined),
            title: const Text('Welcome & Profile Setup'),
            subtitle: const Text('Replay Welcome, Birthday/Gender, Profile & Choose UI flow'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push(RouteNames.onboarding),
          ),
        ],
      ),
    );
  }

  void _pickColorSeed(
    BuildContext context,
    AppCustomizations custom,
    AppCustomizationsNotifier notifier,
  ) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Color Seed', style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: 14),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  ChoiceChip(
                    label: const Text('Default'),
                    selected: custom.colorSeedValue == null,
                    onSelected: (_) {
                      notifier.setColorSeed(null);
                      Navigator.pop(ctx);
                    },
                  ),
                  for (final hex in AppCustomizations.colorSeedPalette)
                    GestureDetector(
                      onTap: () {
                        notifier.setColorSeed(hex);
                        Navigator.pop(ctx);
                      },
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: Color(hex),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: custom.colorSeedValue == hex
                                ? Colors.white
                                : Colors.transparent,
                            width: 3,
                          ),
                          boxShadow: [
                            if (custom.colorSeedValue == hex)
                              BoxShadow(
                                color: Color(hex).withValues(alpha: 0.6),
                                blurRadius: 8,
                              ),
                          ],
                        ),
                        child: custom.colorSeedValue == hex
                            ? const Icon(Icons.check, color: Colors.white, size: 18)
                            : null,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _pickAppIcon(
    BuildContext context,
    AppCustomizations custom,
    AppCustomizationsNotifier notifier,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: DraggableScrollableSheet(
          initialChildSize: 0.65,
          minChildSize: 0.4,
          maxChildSize: 0.9,
          expand: false,
          builder: (context, scrollCtrl) => Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Choose App Icon (${AppIconStyle.values.length} styles)',
                    style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                ),
              ),
              Expanded(
                child: GridView.builder(
                  controller: scrollCtrl,
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 0.82,
                  ),
                  itemCount: AppIconStyle.values.length,
                  itemBuilder: (context, idx) {
                    final icon = AppIconStyle.values[idx];
                    final isSelected = custom.appIcon == icon;
                    return InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () {
                        notifier.setAppIcon(icon);
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'App icon switched to ${icon.label}. Home screen launcher may take a moment to refresh.',
                            ),
                          ),
                        );
                      },
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 60,
                            height: 60,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              color: icon.accentColor.withValues(alpha: 0.16),
                              border: Border.all(
                                color: isSelected
                                    ? Theme.of(ctx).colorScheme.primary
                                    : Theme.of(ctx).dividerColor,
                                width: isSelected ? 3 : 1.2,
                              ),
                              boxShadow: isSelected
                                  ? [
                                      BoxShadow(
                                        color: Theme.of(ctx)
                                            .colorScheme
                                            .primary
                                            .withValues(alpha: 0.35),
                                        blurRadius: 8,
                                        offset: const Offset(0, 3),
                                      ),
                                    ]
                                  : null,
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: icon.previewAsset != null
                                ? Image.asset(
                                    icon.previewAsset!,
                                    fit: BoxFit.cover,
                                  )
                                : Center(
                                    child: Text(
                                      icon.emoji,
                                      style: const TextStyle(fontSize: 28),
                                    ),
                                  ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            icon.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(ctx).textTheme.labelSmall?.copyWith(
                                  fontWeight: isSelected
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _editAppName(
    BuildContext context,
    AppCustomizations custom,
    AppCustomizationsNotifier notifier,
  ) async {
    final ctrl = TextEditingController(text: custom.effectiveAppName);
    final next = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Customize App Name'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'e.g., Dear Diary, Safina, Dastaan',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (next != null) {
      await notifier.setCustomAppName(next.trim().isEmpty ? 'Dear Diary' : next.trim());
    }
  }

  void _pickFontScale(
    BuildContext context,
    AppCustomizations custom,
    AppCustomizationsNotifier notifier,
  ) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final s in AppFontScale.values)
              ListTile(
                title: Text(s.label),
                trailing: custom.fontScale == s ? const Icon(Icons.check) : null,
                onTap: () {
                  notifier.setFontScale(s);
                  Navigator.pop(ctx);
                },
              ),
          ],
        ),
      ),
    );
  }

  void _pickFontFamily(
    BuildContext context,
    AppCustomizations custom,
    AppCustomizationsNotifier notifier,
  ) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final f in AppFontFamilyOption.values)
              ListTile(
                title: Text(f.label, style: TextStyle(fontFamily: f.fontFamily)),
                trailing: custom.fontFamily == f ? const Icon(Icons.check) : null,
                onTap: () {
                  notifier.setFontFamily(f);
                  Navigator.pop(ctx);
                },
              ),
          ],
        ),
      ),
    );
  }

  void _pickFontWeight(
    BuildContext context,
    AppCustomizations custom,
    AppCustomizationsNotifier notifier,
  ) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final w in AppFontWeightOption.values)
              ListTile(
                title: Text(w.label, style: TextStyle(fontWeight: w.weight)),
                trailing: custom.fontWeight == w ? const Icon(Icons.check) : null,
                onTap: () {
                  notifier.setFontWeight(w);
                  Navigator.pop(ctx);
                },
              ),
          ],
        ),
      ),
    );
  }

  void _showDayColorsSheet(
    BuildContext context,
    AppCustomizations custom,
    AppCustomizationsNotifier notifier,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Consumer(
        builder: (ctx, ref, _) {
          final current = ref.watch(appCustomizationsProvider);
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Day Colors', style: Theme.of(ctx).textTheme.titleLarge),
                      TextButton(
                        onPressed: notifier.resetDayColors,
                        child: const Text('Reset'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  for (int d = 1; d <= 7; d++)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 96,
                            child: Text(
                              _weekdays[d - 1],
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                          Expanded(
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: [
                                  for (final hex in AppCustomizations.colorSeedPalette)
                                    GestureDetector(
                                      onTap: () => notifier.setDayColor(d, hex),
                                      child: Container(
                                        width: 26,
                                        height: 26,
                                        margin: const EdgeInsets.only(right: 8),
                                        decoration: BoxDecoration(
                                          color: Color(hex),
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: current.dayColors[d] == hex
                                                ? Colors.white
                                                : Colors.transparent,
                                            width: 2.5,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _showListStyleSheet(
    BuildContext context,
    AppCustomizations custom,
    AppCustomizationsNotifier notifier,
  ) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => Consumer(
        builder: (ctx, ref, _) {
          final current = ref.watch(appCustomizationsProvider);
          return SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SwitchListTile(
                  title: const Text('Show Time'),
                  value: current.listShowTime,
                  onChanged: (v) => notifier.setListStyle(showTime: v),
                ),
                SwitchListTile(
                  title: const Text('Show Word Count'),
                  value: current.listShowWordCount,
                  onChanged: (v) => notifier.setListStyle(showWordCount: v),
                ),
                SwitchListTile(
                  title: const Text('Show Mood Icon'),
                  value: current.listShowMood,
                  onChanged: (v) => notifier.setListStyle(showMood: v),
                ),
                SwitchListTile(
                  title: const Text('Show Category Chip'),
                  value: current.listShowCategory,
                  onChanged: (v) => notifier.setListStyle(showCategory: v),
                ),
                ListTile(
                  title: const Text('Preview Lines'),
                  trailing: SegmentedButton<int>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: 2, label: Text('2')),
                      ButtonSegment(value: 4, label: Text('4')),
                      ButtonSegment(value: 6, label: Text('6')),
                    ],
                    selected: {current.listPreviewLines},
                    onSelectionChanged: (s) =>
                        notifier.setListStyle(previewLines: s.first),
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ),
          );
        },
      ),
    );
  }

  void _showShortcutsSheet(
    BuildContext context,
    AppCustomizations custom,
    AppCustomizationsNotifier notifier,
  ) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => Consumer(
        builder: (ctx, ref, _) {
          final current = ref.watch(appCustomizationsProvider);
          final activeList = current.homeShortcuts
              .map(HomeQuickShortcut.byId)
              .whereType<HomeQuickShortcut>()
              .take(HomeQuickShortcut.maxActive)
              .toList();
          return SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.78,
              ),
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.only(bottom: 16),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
                    child: Text(
                      'Home Timeline Shortcuts (Up to 4)',
                      style: Theme.of(ctx).textTheme.titleLarge,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                    child: Text(
                      'Choose up to 4 shortcuts and reorder them for the left side of Timeline.',
                      style: Theme.of(ctx).textTheme.bodySmall,
                    ),
                  ),
                  if (activeList.isNotEmpty) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 2, 20, 4),
                      child: Text(
                        'ACTIVE ORDER (${activeList.length}/4)',
                        style: Theme.of(ctx).textTheme.labelSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: Theme.of(ctx).colorScheme.primary,
                            ),
                      ),
                    ),
                    for (var i = 0; i < activeList.length; i++)
                      ListTile(
                        dense: true,
                        key: ValueKey('active_shortcut_order_${activeList[i].id}'),
                        leading: CircleAvatar(
                          radius: 14,
                          backgroundColor:
                              activeList[i].accentColor.withValues(alpha: 0.18),
                          child: Text(
                            '${i + 1}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: activeList[i].accentColor,
                            ),
                          ),
                        ),
                        title: Text(activeList[i].label),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              key: ValueKey('shortcut_up_${activeList[i].id}'),
                              tooltip: 'Move up',
                              icon: const Icon(Icons.arrow_upward_rounded, size: 18),
                              onPressed: i == 0
                                  ? null
                                  : () => notifier.moveHomeShortcut(activeList[i].id, -1),
                            ),
                            IconButton(
                              key: ValueKey('shortcut_down_${activeList[i].id}'),
                              tooltip: 'Move down',
                              icon: const Icon(Icons.arrow_downward_rounded, size: 18),
                              onPressed: i == activeList.length - 1
                                  ? null
                                  : () => notifier.moveHomeShortcut(activeList[i].id, 1),
                            ),
                          ],
                        ),
                      ),
                    const Divider(),
                  ],
                  for (final sc in HomeQuickShortcut.values)
                    CheckboxListTile(
                      key: ValueKey('shortcut_toggle_${sc.id}'),
                      secondary: sc == HomeQuickShortcut.studyBuddy
                          ? const BunBunThemeIcon(size: 30)
                          : AnimatedGifIcon(
                              switch (sc) {
                                HomeQuickShortcut.gratitudeJar => AppGifIcons.gratitudeJar,
                                HomeQuickShortcut.timeCapsules => AppGifIcons.timeCapsule,
                                HomeQuickShortcut.aiInsights => AppGifIcons.aiInsight,
                                HomeQuickShortcut.visitedMap => AppGifIcons.location,
                                HomeQuickShortcut.studyBuddy => AppGifIcons.reminder,
                                HomeQuickShortcut.templates => AppGifIcons.diary,
                                HomeQuickShortcut.voiceJournal => AppGifIcons.musicNote,
                                HomeQuickShortcut.waxSeal => AppGifIcons.waxSeal,
                                HomeQuickShortcut.relaxSounds => AppGifIcons.musicBox,
                              },
                              size: 30,
                              circular: true,
                              padding: 2,
                              fallbackColor: sc.accentColor,
                            ),
                      title: Text(sc.label),
                      value: current.homeShortcuts.contains(sc.id),
                      onChanged: (_) => notifier.toggleHomeShortcut(sc.id),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _pickGlassStyle(
    BuildContext context,
    AppCustomizations custom,
    AppCustomizationsNotifier notifier,
  ) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                'Glass Style',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
            ),
            for (final style in LiquidGlassStyle.values)
              ListTile(
                title: Text(style.label),
                subtitle: Text(style.description),
                trailing: custom.glassStyle == style
                    ? Icon(Icons.check_circle,
                        color: Theme.of(ctx).colorScheme.primary)
                    : null,
                onTap: () {
                  notifier.setGlassStyle(style);
                  Navigator.pop(ctx);
                },
              ),
          ],
        ),
      ),
    );
  }

  void _pickLiteMode(
    BuildContext context,
    AppCustomizations custom,
    AppCustomizationsNotifier notifier,
  ) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                'Lite Mode (Performance)',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
            ),
            for (final mode in LiteModeSetting.values)
              ListTile(
                title: Text(mode.label),
                subtitle: Text(mode.description),
                trailing: custom.liteMode == mode
                    ? Icon(Icons.check_circle,
                        color: Theme.of(ctx).colorScheme.primary)
                    : null,
                onTap: () {
                  notifier.setLiteMode(mode);
                  Navigator.pop(ctx);
                },
              ),
          ],
        ),
      ),
    );
  }

  void _pickAtmosphere(BuildContext context, WidgetRef ref) {
    final current = ref.read(sanctuaryAtmosphereProvider);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                'Sanctuary Atmosphere',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
            ),
            for (final atm in SanctuaryAtmosphere.values)
              ListTile(
                leading: Icon(atm.icon),
                title: Text(atm.label),
                trailing: current == atm
                    ? Icon(Icons.check_circle,
                        color: Theme.of(ctx).colorScheme.primary)
                    : null,
                onTap: () {
                  ref
                      .read(sanctuaryAtmosphereProvider.notifier)
                      .setAtmosphere(atm);
                  Navigator.pop(ctx);
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.theme});
  final String title;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
      child: Text(
        title.toUpperCase(),
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.primary,
          fontWeight: FontWeight.bold,
          letterSpacing: 1.0,
        ),
      ),
    );
  }
}

