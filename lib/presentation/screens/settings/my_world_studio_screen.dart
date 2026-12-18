import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/theme_engine/my_world_config.dart';
import '../../../core/theme_engine/sanctuary_theme_id.dart';
import '../../../core/theme_engine/sanctuary_theme_provider.dart';
import '../../../core/theme_engine/sanctuary_theme_tokens.dart';
import '../../../core/utils/haptics.dart';
import '../../../services/security/app_lock_service.dart';
import '../../providers/customization_providers.dart';

/// Complete "My World Studio" configuration-driven theme creation studio
/// matching `my_world.png`: Live preview + Wallpaper/Custom Photo + Colors +
/// Typography + Mood Pack + Card Material + Dock Style + Effects + JSON Import/Export.
class MyWorldStudioScreen extends ConsumerStatefulWidget {
  const MyWorldStudioScreen({super.key});

  @override
  ConsumerState<MyWorldStudioScreen> createState() =>
      _MyWorldStudioScreenState();
}

class _MyWorldStudioScreenState extends ConsumerState<MyWorldStudioScreen> {
  late TextEditingController _nameController;
  bool _nameSeeded = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _pickCustomWallpaper(MyWorldConfig current) async {
    final picker = ImagePicker();
    final picked = await AppLockService.runWithPickerBypass(
      () => picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1440,
        maxHeight: 1440,
        imageQuality: 85,
      ),
    );
    if (picked == null) return;
    try {
      final dir = await getApplicationDocumentsDirectory();
      final outPath =
          '${dir.path}/my_world_bg_${DateTime.now().millisecondsSinceEpoch}.jpg';
      await File(outPath).writeAsBytes(await picked.readAsBytes(), flush: true);
      await ref
          .read(myWorldConfigProvider.notifier)
          .update(current.copyWith(customPhotoPath: outPath));
    } catch (_) {}
  }

  Future<void> _exportJson(MyWorldConfig cfg) async {
    await Clipboard.setData(ClipboardData(text: cfg.toPrettyJson()));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('My World theme JSON copied to clipboard.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _importJsonDialog() async {
    final ctrl = TextEditingController();
    final raw = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Import Theme JSON'),
        content: TextField(
          controller: ctrl,
          minLines: 5,
          maxLines: 10,
          decoration: const InputDecoration(
            hintText: 'Paste My World theme JSON...',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text),
            child: const Text('Import'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (raw == null || raw.trim().isEmpty) return;

    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final parsed = MyWorldConfig.fromJson(map);
      await ref.read(myWorldConfigProvider.notifier).update(parsed);
      _nameController.text = parsed.name;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Imported "${parsed.name}" successfully.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Invalid theme JSON — kept your current sanctuary.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _applyMyWorld(MyWorldConfig cfg) async {
    AppHaptics.mediumImpact();
    final trimmed = _nameController.text.trim();
    if (trimmed.isNotEmpty && trimmed != cfg.name) {
      await ref
          .read(myWorldConfigProvider.notifier)
          .update(cfg.copyWith(name: trimmed));
    }
    await ref
        .read(appCustomizationsProvider.notifier)
        .setUiStyle(SanctuaryThemeId.myWorld.uiStyle);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Applied "${trimmed.isEmpty ? cfg.name : trimmed}"!'),
        behavior: SnackBarBehavior.floating,
      ),
    );
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final cfg = ref.watch(myWorldConfigProvider);
    final notifier = ref.read(myWorldConfigProvider.notifier);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    if (!_nameSeeded) {
      _nameSeeded = true;
      _nameController.text = cfg.name;
    }

    final previewDef = SanctuaryThemeRegistry.buildMyWorld(cfg);
    final previewTokens = previewDef.tokensFor(isDark);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'My World Studio',
          style: TextStyle(fontFamily: 'serif', fontWeight: FontWeight.w800),
        ),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'export') await _exportJson(cfg);
              if (v == 'import') await _importJsonDialog();
              if (v == 'reset') {
                await notifier.reset();
                _nameController.text = const MyWorldConfig().name;
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'export', child: Text('Export Theme JSON')),
              PopupMenuItem(value: 'import', child: Text('Import Theme JSON')),
              PopupMenuItem(value: 'reset', child: Text('Reset to Defaults')),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
          children: [
            // ── Live Mini Sanctuary Preview ───────────────────────
            _LiveMyWorldPreview(
              cfg: cfg,
              def: previewDef,
              isNight: isDark,
              tokens: previewTokens,
            ),
            const SizedBox(height: 18),

            // Sanctuary Name
            TextField(
              controller: _nameController,
              decoration: InputDecoration(
                labelText: 'Sanctuary Name',
                prefixIcon: const Icon(Icons.auto_awesome_outlined),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              onSubmitted: (v) {
                if (v.trim().isNotEmpty) {
                  notifier.update(cfg.copyWith(name: v.trim()));
                }
              },
            ),
            const SizedBox(height: 22),

            // ── 1. Background & Atmosphere ────────────────────────
            _StudioSectionHeader(
              title: 'Background & Atmosphere',
              subtitle: 'Choose a bundled sanctuary scene or your own photo',
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 92,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: MyWorldConfig.bundledWallpapers.length + 1,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (context, idx) {
                  if (idx == 0) {
                    return GestureDetector(
                      onTap: () => _pickCustomWallpaper(cfg),
                      child: Container(
                        width: 82,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          color: theme.colorScheme.surfaceContainerHigh,
                          border: Border.all(
                            color: cfg.customPhotoPath != null
                                ? cfg.primaryColor
                                : theme.colorScheme.outlineVariant,
                            width: cfg.customPhotoPath != null ? 2.2 : 1,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.add_photo_alternate_outlined,
                                color: cfg.primaryColor),
                            const SizedBox(height: 4),
                            const Text(
                              'My Photo',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }
                  final wp = MyWorldConfig.bundledWallpapers[idx - 1];
                  final selected = cfg.customPhotoPath == null &&
                      cfg.wallpaperAsset == wp.asset;
                  return GestureDetector(
                    onTap: () {
                      AppHaptics.selection();
                      notifier.update(
                        cfg.copyWith(
                          wallpaperAsset: wp.asset,
                          clearCustomPhoto: true,
                        ),
                      );
                    },
                    child: Container(
                      width: 112,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: selected
                              ? cfg.primaryColor
                              : Colors.transparent,
                          width: 2.5,
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.asset(
                            wp.asset,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) =>
                                Container(color: cfg.primaryColor),
                          ),
                          Align(
                            alignment: Alignment.bottomCenter,
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 4,
                              ),
                              color: Colors.black.withValues(alpha: 0.45),
                              child: Text(
                                wp.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 22),

            // ── 2. Colors & Accents ───────────────────────────────
            const _StudioSectionHeader(
              title: 'Colors & Accents',
              subtitle: 'Pick your sanctuary primary and accent colors',
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final hex in MyWorldConfig.colorSwatches)
                  GestureDetector(
                    onTap: () {
                      AppHaptics.selection();
                      notifier.update(cfg.copyWith(primaryColorValue: hex));
                    },
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Color(hex),
                        border: Border.all(
                          color: cfg.primaryColorValue == hex
                              ? theme.colorScheme.onSurface
                              : Colors.white.withValues(alpha: 0.5),
                          width: cfg.primaryColorValue == hex ? 3 : 1.5,
                        ),
                      ),
                      child: cfg.primaryColorValue == hex
                          ? const Icon(Icons.check,
                              size: 18, color: Colors.white)
                          : null,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 22),

            // ── 3. Typography ─────────────────────────────────────
            const _StudioSectionHeader(
              title: 'Typography',
              subtitle: 'Choose your journal heading & writing voice',
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                for (final t in MyWorldTypographyStyle.values)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () {
                          AppHaptics.selection();
                          notifier.update(cfg.copyWith(typography: t));
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            vertical: 12,
                            horizontal: 8,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            color: cfg.typography == t
                                ? cfg.primaryColor.withValues(alpha: 0.16)
                                : theme.colorScheme.surfaceContainer,
                            border: Border.all(
                              color: cfg.typography == t
                                  ? cfg.primaryColor
                                  : theme.colorScheme.outlineVariant,
                            ),
                          ),
                          child: Column(
                            children: [
                              Text(
                                'Aa',
                                style: TextStyle(
                                  fontFamily: t.fontFamily,
                                  fontSize: 22,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                t.label.split(' ').first,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 22),

            // ── 4. Icons & Mood Style ─────────────────────────────
            const _StudioSectionHeader(
              title: 'Icons & Mood Style',
              subtitle: 'Choose which illustrated emotional art pack to display',
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final pack in const [
                  SanctuaryThemeId.storybook,
                  SanctuaryThemeId.typewriter,
                  SanctuaryThemeId.jadeSerenity,
                  SanctuaryThemeId.etherealGlass,
                ])
                  ChoiceChip(
                    selected: cfg.moodPack == pack,
                    label: Text('${pack.emoji} ${pack.shortLabel}'),
                    onSelected: (_) {
                      AppHaptics.selection();
                      notifier.update(cfg.copyWith(moodPack: pack));
                    },
                  ),
              ],
            ),
            const SizedBox(height: 22),

            // ── 5. Cards & Surfaces ───────────────────────────────
            const _StudioSectionHeader(
              title: 'Cards & Surfaces',
              subtitle: 'Pick your card and paper surface material',
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final mat in MyWorldSurfaceMaterial.values)
                  ChoiceChip(
                    selected: cfg.surfaceMaterial == mat,
                    label: Text(mat.label),
                    onSelected: (_) {
                      AppHaptics.selection();
                      notifier.update(cfg.copyWith(surfaceMaterial: mat));
                    },
                  ),
              ],
            ),
            const SizedBox(height: 22),

            // ── 6. Effects & Atmosphere Toggles ───────────────────
            const _StudioSectionHeader(
              title: 'Effects & Atmosphere',
              subtitle: 'Tune motion, inspirational quotes, and artwork',
            ),
            const SizedBox(height: 6),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('Ambient Motion'),
              subtitle: const Text('Gentle transitions and floating shimmer'),
              value: cfg.ambientMotion,
              onChanged: (v) => notifier.update(cfg.copyWith(ambientMotion: v)),
            ),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('Writing Sounds'),
              subtitle: const Text('Subtle paper & mechanical clicks'),
              value: cfg.writingSounds,
              onChanged: (v) => notifier.update(cfg.copyWith(writingSounds: v)),
            ),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('Decorative Entry Artwork'),
              subtitle: const Text('Show scenic illustrations on timeline cards'),
              value: cfg.showCardArtwork,
              onChanged: (v) =>
                  notifier.update(cfg.copyWith(showCardArtwork: v)),
            ),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('Inspirational Quote Panel'),
              subtitle: const Text('Show bottom manuscript quote card'),
              value: cfg.showQuotePanel,
              onChanged: (v) =>
                  notifier.update(cfg.copyWith(showQuotePanel: v)),
            ),
            const SizedBox(height: 22),

            // ── Apply Theme CTA ───────────────────────────────────
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: cfg.primaryColor,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              onPressed: () => _applyMyWorld(cfg),
              icon: const Icon(Icons.auto_awesome_rounded),
              label: const Text(
                'Apply My World Theme',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StudioSectionHeader extends StatelessWidget {
  const _StudioSectionHeader({
    required this.title,
    required this.subtitle,
  });

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: theme.textTheme.titleMedium?.copyWith(
            fontFamily: 'serif',
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          subtitle,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _LiveMyWorldPreview extends StatelessWidget {
  const _LiveMyWorldPreview({
    required this.cfg,
    required this.def,
    required this.isNight,
    required this.tokens,
  });

  final MyWorldConfig cfg;
  final SanctuaryThemeDefinition def;
  final bool isNight;
  final SanctuaryColorTokens tokens;

  @override
  Widget build(BuildContext context) {
    final hasFile =
        cfg.customPhotoPath != null && File(cfg.customPhotoPath!).existsSync();
    return Container(
      height: 204,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: cfg.primaryColor, width: 1.8),
        boxShadow: [
          BoxShadow(
            color: cfg.primaryColor.withValues(alpha: 0.22),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          hasFile
              ? Image.file(File(cfg.customPhotoPath!), fit: BoxFit.cover)
              : Image.asset(
                  cfg.wallpaperAsset,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) =>
                      Container(color: tokens.background),
                ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: 0.30),
                  tokens.background.withValues(alpha: 0.90),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  cfg.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: cfg.typography.fontFamily,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    shadows: const [Shadow(color: Colors.black54, blurRadius: 8)],
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: tokens.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: tokens.border),
                  ),
                  child: Row(
                    children: [
                      ClipOval(
                        child: Image.asset(
                          def.assets.moodAssetFor('calm'),
                          width: 30,
                          height: 30,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Icon(
                            Icons.auto_awesome,
                            color: cfg.primaryColor,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'A Peaceful Evening',
                              style: TextStyle(
                                fontFamily: cfg.typography.fontFamily,
                                fontWeight: FontWeight.w700,
                                color: tokens.textPrimary,
                              ),
                            ),
                            Text(
                              '${cfg.surfaceMaterial.label} · ${cfg.moodPack.shortLabel} moods',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: tokens.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: cfg.primaryColor,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Text(
                          'Live',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
