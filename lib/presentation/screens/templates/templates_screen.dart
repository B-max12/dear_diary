import 'dart:convert';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/routing/navigation_extensions.dart';
import '../../../core/routing/route_names.dart';
import '../../../core/theme_engine/sanctuary_theme_provider.dart';
import '../../../core/utils/haptics.dart';
import '../../../domain/entities/writing_template.dart';
import '../../providers/customization_providers.dart';

/// Unified offline Guided Writing Templates Gallery (Section 04):
/// Compact categorized gallery → read-only preview (creates nothing) →
/// single double-tap-protected "Use this template" → independent editable draft.
class TemplatesScreen extends ConsumerStatefulWidget {
  const TemplatesScreen({super.key});

  @override
  ConsumerState<TemplatesScreen> createState() => _TemplatesScreenState();
}

class _TemplatesScreenState extends ConsumerState<TemplatesScreen>
    with SingleTickerProviderStateMixin {
  static const String _prefsKey = 'dear_diary.custom_templates.v1';

  late final TabController _tabController;
  List<WritingTemplate> _myTemplates = [];
  WritingTemplateCategory? _selectedCategory;

  static const List<WritingTemplate> _galleryTemplates =
      WritingTemplate.defaults;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadCustomTemplates();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadCustomTemplates() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null || raw.isEmpty) return;
      final list = jsonDecode(raw) as List<dynamic>;
      final parsed = list.whereType<Map<String, dynamic>>().map((m) {
        final catName = m['category'] as String? ?? 'daily';
        final cat = WritingTemplateCategory.values
                .where((c) => c.name == catName)
                .firstOrNull ??
            WritingTemplateCategory.daily;
        return WritingTemplate(
          id: m['id'] as String? ?? '',
          title: m['title'] as String? ?? 'Untitled Template',
          subtitle: m['subtitle'] as String? ?? '',
          emoji: m['emoji'] as String? ?? '📝',
          category: cat,
          defaultEntryTitle: m['defaultEntryTitle'] as String? ?? '',
          bodyPrompt: m['bodyPrompt'] as String? ?? '',
          note: m['note'] as String?,
        );
      }).toList();
      if (mounted) setState(() => _myTemplates = parsed);
    } catch (_) {}
  }

  Future<void> _saveCustomTemplates(List<WritingTemplate> next) async {
    setState(() => _myTemplates = next);
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode([
        for (final t in next)
          {
            'id': t.id,
            'title': t.title,
            'subtitle': t.subtitle,
            'emoji': t.emoji,
            'category': t.category.name,
            'defaultEntryTitle': t.defaultEntryTitle,
            'bodyPrompt': t.bodyPrompt,
            'note': t.note,
          },
      ]);
      await prefs.setString(_prefsKey, encoded);
    } catch (_) {}
  }

  bool _openingTemplate = false;

  /// Opens a strictly read-only preview of [template] (creates NO draft or entry).
  /// One double-tap-protected "Use this template" button launches an independent
  /// editable guided draft while preserving gallery scroll position.
  Future<void> _openPreview(WritingTemplate template) async {
    AppHaptics.selection();
    final locale = ref.read(appCustomizationsProvider).localeCode;
    final localized = template.localizedFor(locale);
    final isRtl = RegExp(r'[\u0600-\u06FF]').hasMatch(localized.title);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        var launching = false;
        return StatefulBuilder(
          builder: (ctx, setSheetState) => SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Text(localized.emoji, style: const TextStyle(fontSize: 28)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              localized.title,
                              textDirection:
                                  isRtl ? TextDirection.rtl : TextDirection.ltr,
                              style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              localized.subtitle,
                              textDirection:
                                  isRtl ? TextDirection.rtl : TextDirection.ltr,
                              style: Theme.of(ctx).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (localized.note != null && localized.note!.trim().isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Theme.of(ctx)
                            .colorScheme
                            .primaryContainer
                            .withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        localized.note!,
                        textDirection:
                            isRtl ? TextDirection.rtl : TextDirection.ltr,
                        style: Theme.of(ctx)
                            .textTheme
                            .bodySmall
                            ?.copyWith(fontStyle: FontStyle.italic),
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Text(
                    'Preview (Read-only)',
                    style: Theme.of(ctx).textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 8),
                  for (var i = 0; i < localized.promptSections.length; i++) ...[
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Theme.of(ctx)
                              .colorScheme
                              .outlineVariant
                              .withValues(alpha: 0.6),
                        ),
                      ),
                      child: Text(
                        '${i + 1}. ${localized.promptSections[i]}',
                        textDirection:
                            isRtl ? TextDirection.rtl : TextDirection.ltr,
                        style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 48,
                    child: FilledButton.icon(
                      key: const Key('template_preview_use_button'),
                      icon: const Icon(Icons.edit_note_rounded),
                      label: const Text('Use this template'),
                      onPressed: launching || _openingTemplate
                          ? null
                          : () {
                              setSheetState(() => launching = true);
                              _openingTemplate = true;
                              Navigator.of(ctx).pop();
                              AppHaptics.mediumImpact();
                              context
                                  .push(RouteNames.guidedTemplate, extra: localized)
                                  .whenComplete(() => _openingTemplate = false);
                            },
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _showEditTemplateSheet({WritingTemplate? existing}) async {
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final subtitleCtrl = TextEditingController(text: existing?.subtitle ?? '');
    final emojiCtrl = TextEditingController(text: existing?.emoji ?? '📝');
    final bodyCtrl = TextEditingController(text: existing?.bodyPrompt ?? '');
    var category = existing?.category ?? WritingTemplateCategory.daily;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheetState) {
          final isDark = Theme.of(context).brightness == Brightness.dark;
          return ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
              child: Container(
                padding: EdgeInsets.fromLTRB(
                  20,
                  12,
                  20,
                  MediaQuery.of(context).viewInsets.bottom + 20,
                ),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF231E19).withValues(alpha: 0.92)
                      : const Color(0xFFFAF7F0).withValues(alpha: 0.94),
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(28)),
                  border: Border.all(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.12)
                        : Colors.white.withValues(alpha: 0.85),
                    width: 1.2,
                  ),
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 44,
                          height: 4,
                          decoration: BoxDecoration(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.25)
                                : Colors.black.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        existing == null ? 'Create Custom Template' : 'Edit Template',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          SizedBox(
                            width: 68,
                            child: TextField(
                              controller: emojiCtrl,
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 22),
                              decoration: const InputDecoration(labelText: 'Icon'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextField(
                              controller: titleCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Template Name *',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: subtitleCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Short Purpose / Description',
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: WritingTemplateCategory.values.map((c) {
                          final sel = category == c;
                          return ChoiceChip(
                            label: Text('${c.icon} ${c.label}'),
                            selected: sel,
                            onSelected: (_) => setSheetState(() => category = c),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: bodyCtrl,
                        maxLines: 6,
                        decoration: const InputDecoration(
                          labelText: 'Template Prompts / Questions *',
                          alignLabelWithHint: true,
                        ),
                      ),
                      const SizedBox(height: 18),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: FilledButton.icon(
                          icon: const Icon(Icons.check_circle_outline, size: 20),
                          label: Text(
                            existing == null ? 'Save Template' : 'Update Template',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          onPressed: () {
                            final name = titleCtrl.text.trim();
                            final body = bodyCtrl.text.trim();
                            if (name.isEmpty || body.isEmpty) return;
                            final item = WritingTemplate(
                              id: existing?.id ??
                                  'custom_${DateTime.now().millisecondsSinceEpoch}',
                              title: name,
                              subtitle: subtitleCtrl.text.trim().isEmpty
                                  ? 'Custom journal template'
                                  : subtitleCtrl.text.trim(),
                              emoji: emojiCtrl.text.trim().isEmpty
                                  ? '📝'
                                  : emojiCtrl.text.trim(),
                              category: category,
                              defaultEntryTitle: name,
                              bodyPrompt: body,
                            );
                            final next = existing == null
                                ? [item, ..._myTemplates]
                                : _myTemplates
                                    .map((t) => t.id == existing.id ? item : t)
                                    .toList();
                            _saveCustomTemplates(next);
                            Navigator.pop(ctx);
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final custom = ref.watch(appCustomizationsProvider);
    final sanctuaryDef = ref.watch(activeSanctuaryThemeProvider);
    final atmosphere = ref.watch(sanctuaryAtmosphereProvider);
    final isNight = atmosphere.resolveIsNight(theme.brightness, DateTime.now());
    final useSanctuary = sanctuaryDef.id.usesSanctuaryChrome;
    final tokens = sanctuaryDef.tokensFor(isNight);

    final filteredGallery = (_selectedCategory == null
            ? _galleryTemplates
            : _galleryTemplates
                .where((t) => t.category == _selectedCategory)
                .toList())
        .map((t) => t.localizedFor(custom.localeCode))
        .toList();

    return Scaffold(
      backgroundColor: useSanctuary ? tokens.background : null,
      appBar: AppBar(
        backgroundColor: useSanctuary ? tokens.surface : null,
        foregroundColor: useSanctuary ? tokens.textPrimary : null,
        leading: const AppBackButton(),
        title: Text(
          'Guided Templates',
          style: useSanctuary
              ? TextStyle(
                  fontFamily: sanctuaryDef.headingFontFamily ?? 'serif',
                  fontWeight: FontWeight.w700,
                )
              : null,
        ),
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            Tab(text: 'Gallery (${_galleryTemplates.length})'),
            Tab(text: 'My Templates (${_myTemplates.length})'),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showEditTemplateSheet(),
        icon: const Icon(Icons.add),
        label: const Text('New Template'),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // ── Gallery Tab ─────────────────────────────────────────────
          Column(
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(
                  children: [
                    _FilterPill(
                      label: 'All',
                      icon: '🌟',
                      isSelected: _selectedCategory == null,
                      onTap: () {
                        AppHaptics.selection();
                        setState(() => _selectedCategory = null);
                      },
                    ),
                    for (final cat in WritingTemplateCategory.values) ...[
                      const SizedBox(width: 8),
                      _FilterPill(
                        label: cat.label,
                        icon: cat.icon,
                        isSelected: _selectedCategory == cat,
                        onTap: () {
                          AppHaptics.selection();
                          setState(
                            () => _selectedCategory =
                                _selectedCategory == cat ? null : cat,
                          );
                        },
                      ),
                    ],
                  ],
                ),
              ),
              Expanded(
                child: ListView.separated(
                  key: const PageStorageKey<String>('templates_gallery_scroll'),
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 92),
                  itemCount: filteredGallery.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, idx) =>
                      _buildGlassTemplateCard(theme, isDark, filteredGallery[idx], false),
                ),
              ),
            ],
          ),

          // ── My Templates Tab ─────────────────────────────────────────
          _myTemplates.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.article_outlined,
                          size: 56,
                          color: theme.colorScheme.outline,
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'No custom templates yet.\nTap "+ New Template" to craft your own reusable structure.',
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 92),
                  itemCount: _myTemplates.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, idx) =>
                      _buildGlassTemplateCard(theme, isDark, _myTemplates[idx], true),
                ),
        ],
      ),
    );
  }

  Widget _buildGlassTemplateCard(
    ThemeData theme,
    bool isDark,
    WritingTemplate template,
    bool isCustom,
  ) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          decoration: BoxDecoration(
            color: isDark
                ? Colors.white.withValues(alpha: 0.06)
                : Colors.white.withValues(alpha: 0.72),
            borderRadius: BorderRadius.circular(18),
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
                    : const Color(0xFFD3C7B5).withValues(alpha: 0.35),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: theme.colorScheme.primary.withValues(alpha: 0.25),
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        template.emoji,
                        style: const TextStyle(fontSize: 22),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  template.title,
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: theme.colorScheme.secondaryContainer
                                      .withValues(alpha: 0.5),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  template.category.label,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            template.subtitle,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (isCustom) ...[
                      IconButton(
                        icon: const Icon(Icons.edit_outlined, size: 20),
                        tooltip: 'Edit',
                        onPressed: () => _showEditTemplateSheet(existing: template),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline, size: 20),
                        tooltip: 'Delete',
                        onPressed: () => _saveCustomTemplates(
                          _myTemplates.where((t) => t.id != template.id).toList(),
                        ),
                      ),
                    ],
                  ],
                ),
                if (template.note != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.tips_and_updates_outlined, size: 14),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            template.note!,
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.black.withValues(alpha: 0.22)
                        : const Color(0xFFF3ECE0).withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.05)
                          : Colors.black.withValues(alpha: 0.04),
                    ),
                  ),
                  child: Text(
                    template.bodyPrompt.trim(),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(height: 1.4),
                  ),
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () => _openPreview(template),
                    icon: const Icon(Icons.visibility_outlined, size: 18),
                    label: const Text('Preview'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final String icon;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: isSelected
                ? theme.colorScheme.primary.withValues(alpha: isDark ? 0.35 : 0.20)
                : (isDark
                    ? Colors.white.withValues(alpha: 0.05)
                    : Colors.white.withValues(alpha: 0.65)),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isSelected
                  ? theme.colorScheme.primary
                  : (isDark
                      ? Colors.white.withValues(alpha: 0.12)
                      : Colors.black.withValues(alpha: 0.08)),
              width: isSelected ? 1.4 : 1.0,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(icon, style: const TextStyle(fontSize: 13)),
              const SizedBox(width: 6),
              Text(
                label,
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                  color: isSelected
                      ? theme.colorScheme.primary
                      : theme.colorScheme.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
