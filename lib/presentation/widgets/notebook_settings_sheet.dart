import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/notebook_settings.dart';
import '../providers/notebook_providers.dart';
import 'notebook_paper.dart';

/// Live notebook appearance editor (spec §18, §19): paper, ink, size.
/// Every change applies instantly (optimistic) and persists.
class NotebookSettingsSheet extends ConsumerStatefulWidget {
  const NotebookSettingsSheet({super.key});

  @override
  ConsumerState<NotebookSettingsSheet> createState() =>
      _NotebookSettingsSheetState();
}

class _NotebookSettingsSheetState extends ConsumerState<NotebookSettingsSheet> {
  late final TextEditingController _paperHexController;
  late final TextEditingController _inkHexController;

  @override
  void initState() {
    super.initState();
    final settings =
        ref.read(notebookSettingsProvider).value ?? const NotebookSettings();
    _paperHexController = TextEditingController(text: settings.customPaperHex);
    _inkHexController = TextEditingController(text: settings.customInkHex);
  }

  @override
  void dispose() {
    _paperHexController.dispose();
    _inkHexController.dispose();
    super.dispose();
  }

  String _paperLabel(PaperChoice choice) => switch (choice) {
        PaperChoice.auto => 'Auto',
        PaperChoice.classic => 'Classic',
        PaperChoice.oldNotebook => 'Old Notebook',
        PaperChoice.cream => 'Cream',
        PaperChoice.white => 'White',
        PaperChoice.darkPaper => 'Dark Paper',
        PaperChoice.custom => 'Custom',
      };

  String _inkLabel(InkChoice choice) => switch (choice) {
        InkChoice.black => 'Black',
        InkChoice.darkBrown => 'Dark Brown',
        InkChoice.blue => 'Blue',
        InkChoice.red => 'Red',
        InkChoice.green => 'Green',
        InkChoice.custom => 'Custom',
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final async = ref.watch(notebookSettingsProvider);
    final brightness = MediaQuery.platformBrightnessOf(context);

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.82,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
          child: async.when(
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            ),
            error: (_, __) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Center(
                child: Text(
                  "Couldn't load notebook settings on this device.",
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            ),
            data: (settings) {
              final notifier = ref.read(notebookSettingsProvider.notifier);

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Notebook Style', style: theme.textTheme.titleLarge),
                  const SizedBox(height: 20),

                  // ── Paper (spec §18) ─────────────────────────────
                  Text('Paper', style: theme.textTheme.labelLarge),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (final choice in PaperChoice.values)
                        _PaperSwatch(
                          label: _paperLabel(choice),
                          preview: resolvePaper(
                            settings.copyWith(paper: choice),
                            brightness,
                          ),
                          selected: settings.paperTemplate ==
                                  VintagePaperTemplate.none &&
                              settings.paper == choice,
                          onTap: () {
                            notifier.setPaperTemplate(
                              VintagePaperTemplate.none,
                            );
                            notifier.setPaper(choice);
                          },
                        ),
                    ],
                  ),
                  if (settings.paper == PaperChoice.custom) ...[
                    const SizedBox(height: 12),
                    _HexField(
                      label: 'Custom paper (#RRGGBB)',
                      controller: _paperHexController,
                      onChanged: notifier.setCustomPaperHex,
                    ),
                  ],

                  const SizedBox(height: 24),

                  // ── StoryPad Illustrated Pages ──────────────────
                  Text(
                    'StoryPad Illustrated Pages',
                    style: theme.textTheme.labelLarge,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Choose from 15 StoryPad botanical, daily life, cozy, and scenery pages.',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 112,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: VintagePaperTemplate.values.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 10),
                      itemBuilder: (context, index) {
                        final tpl = VintagePaperTemplate.values[index];
                        final selected = settings.paperTemplate == tpl;
                        return InkWell(
                          onTap: () => notifier.setPaperTemplate(tpl),
                          borderRadius: BorderRadius.circular(10),
                          child: SizedBox(
                            width: 76,
                            child: Column(
                              children: [
                                Container(
                                  width: 72,
                                  height: 82,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF3E8D2),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      width: selected ? 2.5 : 1,
                                      color: selected
                                          ? theme.colorScheme.primary
                                          : theme.dividerColor,
                                    ),
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: tpl.assetOrUrl == null
                                      ? const Center(
                                          child: Icon(
                                            Icons.notes_rounded,
                                            size: 24,
                                          ),
                                        )
                                      : (tpl.isNetwork
                                          ? Image.network(
                                              tpl.assetOrUrl!,
                                              fit: BoxFit.cover,
                                              errorBuilder: (_, __, ___) =>
                                                  const Icon(Icons.image_outlined),
                                            )
                                          : Image.asset(
                                              tpl.assetOrUrl!,
                                              fit: BoxFit.cover,
                                            )),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  tpl.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    fontWeight: selected
                                        ? FontWeight.w700
                                        : FontWeight.w400,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),

                  const SizedBox(height: 24),

                  // ── Ink (spec §19) ───────────────────────────────
                  Text('Writing Ink', style: theme.textTheme.labelLarge),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 14,
                    runSpacing: 12,
                    children: [
                      for (final choice in InkChoice.values)
                        _InkSwatch(
                          label: _inkLabel(choice),
                          color: resolveInk(
                            settings.copyWith(ink: choice),
                          ),
                          selected: settings.ink == choice,
                          onTap: () => notifier.setInk(choice),
                        ),
                    ],
                  ),
                  if (settings.ink == InkChoice.custom) ...[
                    const SizedBox(height: 12),
                    _HexField(
                      label: 'Custom ink (#RRGGBB)',
                      controller: _inkHexController,
                      onChanged: notifier.setCustomInkHex,
                    ),
                  ],

                  const SizedBox(height: 24),

                  // ── Text size ────────────────────────────────────
                  Text('Text Size', style: theme.textTheme.labelLarge),
                  const SizedBox(height: 10),
                  SegmentedButton<NotebookFontSize>(
                    segments: const [
                      ButtonSegment(
                          value: NotebookFontSize.s, label: Text('Small')),
                      ButtonSegment(
                          value: NotebookFontSize.m, label: Text('Medium')),
                      ButtonSegment(
                          value: NotebookFontSize.l, label: Text('Large')),
                    ],
                    selected: {settings.size},
                    onSelectionChanged: (selection) =>
                        notifier.setSize(selection.first),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'The ruled lines stay under your writing — changing '
                    'size rescales the whole grid with your text.',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 24),

                  // ── Font Family (StoryPad-inspired) ──────────────
                  Text('Font Family', style: theme.textTheme.labelLarge),
                  const SizedBox(height: 10),
                  SegmentedButton<NotebookFontFamily>(
                    segments: [
                      for (final ff in NotebookFontFamily.values)
                        ButtonSegment(
                          value: ff,
                          label: Text(
                            ff.label,
                            style: TextStyle(fontFamily: ff.fontFamilyName),
                          ),
                        ),
                    ],
                    selected: {settings.fontFamily},
                    onSelectionChanged: (selection) =>
                        notifier.setFontFamily(selection.first),
                  ),
                  const SizedBox(height: 24),

                  // ── Vintage Margins & Borders (spec §Baroque Frames) ──
                  Row(
                    children: [
                      Text('Vintage Margins & Borders',
                          style: theme.textTheme.labelLarge),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          'Overflow Safe',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Ornamental Victorian borders and antique scrolls. Writing and media auto-adjust and never overflow.',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final style in VintageMarginStyle.values)
                        ChoiceChip(
                          label: Text(style.label),
                          selected: settings.marginStyle == style,
                          onSelected: (_) => notifier.setMarginStyle(style),
                          tooltip: style.description,
                        ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Mini paper preview (reuses the ruling painter at swatch scale).
class _PaperSwatch extends StatelessWidget {
  const _PaperSwatch({
    required this.label,
    required this.preview,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final NotebookPaperColors preview;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Column(
        children: [
          Container(
            width: 50,
            height: 70,
            decoration: BoxDecoration(
              color: preview.page,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                width: selected ? 2 : 1,
                color:
                    selected ? theme.colorScheme.primary : theme.dividerColor,
              ),
            ),
            child: CustomPaint(
              painter: NotebookLinesPainter(
                paper: preview,
                gap: 10,
                marginX: 12,
                paddingTop: 3,
                offset: 0,
                baselineOffset: 6,
              ),
            ),
          ),
          const SizedBox(height: 5),
          Text(label, style: theme.textTheme.labelSmall),
        ],
      ),
    );
  }
}

class _InkSwatch extends StatelessWidget {
  const _InkSwatch({
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Column(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color,
              border: Border.all(
                width: selected ? 2.5 : 1,
                color:
                    selected ? theme.colorScheme.primary : theme.dividerColor,
              ),
            ),
          ),
          const SizedBox(height: 5),
          Text(label, style: theme.textTheme.labelSmall),
        ],
      ),
    );
  }
}

/// Hex input that only applies when the value parses (invalid typing
/// never clobbers the current setting).
class _HexField extends StatelessWidget {
  const _HexField({
    required this.label,
    required this.controller,
    required this.onChanged,
  });

  final String label;
  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      decoration: InputDecoration(
        labelText: label,
        hintText: '#F7F1E5',
        isDense: true,
      ),
      onChanged: (value) {
        if (tryParseHexColor(value) != null) {
          onChanged(normalizeHex(value));
        }
      },
    );
  }
}
