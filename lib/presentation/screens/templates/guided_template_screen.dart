import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/route_names.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/utils/haptics.dart';
import '../../../domain/entities/mood.dart';
import '../../../domain/entities/writing_template.dart';
import '../../providers/diary_providers.dart';
import '../../providers/diary_screen_providers.dart';

/// Structured multi-prompt card screen for Daily Reflections
/// (Daily Check-in, Morning Intentions, Evening Wind-Down, 5-Minute Journal,
/// Morning Motivation) and Reviews (Weekly Review, Monthly Review, Year in Review),
/// as well as every other writing template.
class GuidedTemplateScreen extends ConsumerStatefulWidget {
  const GuidedTemplateScreen({
    super.key,
    required this.template,
    this.initialDate,
  });

  final WritingTemplate template;
  final DateTime? initialDate;

  @override
  ConsumerState<GuidedTemplateScreen> createState() =>
      _GuidedTemplateScreenState();
}

class _GuidedTemplateScreenState extends ConsumerState<GuidedTemplateScreen> {
  late final List<String> _prompts;
  late final List<TextEditingController> _controllers;
  late DateTime _entryDate;
  String? _selectedMoodId;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _prompts = widget.template.promptSections;
    _controllers = [
      for (var i = 0; i < _prompts.length; i++) TextEditingController(),
    ];
    _entryDate = widget.initialDate ?? DateTime.now();
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  int get _answeredCount =>
      _controllers.where((c) => c.text.trim().isNotEmpty).length;

  String _compilePlainText() {
    final buf = StringBuffer();
    for (var i = 0; i < _prompts.length; i++) {
      final prompt = _prompts[i];
      final answer = _controllers[i].text.trim();
      if (i > 0) buf.write('\n\n');
      buf.writeln(prompt);
      if (answer.isNotEmpty) {
        buf.write(answer);
      }
    }
    return buf.toString().trim();
  }

  Future<void> _saveToDiary() async {
    if (_answeredCount == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Write at least one response before saving.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() => _saving = true);
    AppHaptics.mediumImpact();
    try {
      final repo = ref.read(diaryRepositoryProvider);
      final plain = _compilePlainText();
      final title = widget.template.defaultEntryTitle.isEmpty
          ? widget.template.title
          : widget.template.defaultEntryTitle;

      final entry = await repo.create(
        entryDate: _entryDate,
        title: title,
        moodId: _selectedMoodId,
        content: plain,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Saved "$title" to your diary.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      context.pushReplacement(RouteNames.diaryEntryPath(entry.id));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not save entry: $e'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _openInFullEditor() {
    AppHaptics.selection();
    final title = widget.template.defaultEntryTitle.isEmpty
        ? widget.template.title
        : widget.template.defaultEntryTitle;
    final uri = Uri(
      path: RouteNames.diaryNew,
      queryParameters: {
        'title': title,
        'content': _compilePlainText(),
        if (_selectedMoodId != null) 'mood': _selectedMoodId!,
      },
    );
    context.pushReplacement(uri.toString());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final moods = ref.watch(displayMoodsProvider).value ?? const <Mood>[];
    final promptCount = _prompts.length;
    final compactBoxes = promptCount >= 4;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.template.title),
        actions: [
          TextButton.icon(
            onPressed: _saving ? null : _openInFullEditor,
            icon: const Icon(Icons.edit_note_rounded, size: 18),
            label: const Text('Editor'),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // ── Top Template Header Banner (matches wireframe header bar) ──
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(16, 6, 16, 8),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    theme.colorScheme.primary.withValues(
                      alpha: isDark ? 0.42 : 0.88,
                    ),
                    const Color(0xFF5B21B6).withValues(
                      alpha: isDark ? 0.36 : 0.82,
                    ),
                  ],
                ),
              ),
              child: Row(
                children: [
                  Text(
                    widget.template.emoji,
                    style: const TextStyle(fontSize: 26),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.template.title,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${DiaryDateFormat.shortDate(_entryDate)} · $_answeredCount / $promptCount answered',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: Colors.white.withValues(alpha: 0.88),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Optional Mood Row
            if (moods.isNotEmpty)
              SizedBox(
                height: 44,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: moods.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (context, idx) {
                    final mood = moods[idx];
                    final selected = _selectedMoodId == mood.id;
                    return ChoiceChip(
                      selected: selected,
                      label: Text('${mood.icon} ${mood.name}'),
                      onSelected: (_) {
                        AppHaptics.selection();
                        setState(() {
                          _selectedMoodId = selected ? null : mood.id;
                        });
                      },
                    );
                  },
                ),
              ),

            if (widget.template.note != null &&
                widget.template.note!.trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 2),
                child: Text(
                  widget.template.note!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ),

            // ── Structured Prompt Boxes (1 distinct card per question) ──
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
                itemCount: _prompts.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final prompt = _prompts[index];
                  final ctrl = _controllers[index];
                  return Container(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      color: isDark
                          ? theme.colorScheme.surfaceContainerHigh
                          : theme.colorScheme.surfaceContainerLowest,
                      border: Border.all(
                        color: ctrl.text.trim().isNotEmpty
                            ? theme.colorScheme.primary.withValues(alpha: 0.55)
                            : theme.colorScheme.outlineVariant
                                .withValues(alpha: 0.55),
                        width: 1.2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(
                            alpha: isDark ? 0.22 : 0.04,
                          ),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: theme.colorScheme.primary
                                    .withValues(alpha: 0.14),
                              ),
                              child: Center(
                                child: Text(
                                  '${index + 1}',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: theme.colorScheme.primary,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                prompt,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  height: 1.3,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: ctrl,
                          minLines: compactBoxes ? 2 : 4,
                          maxLines: compactBoxes ? 5 : 8,
                          textCapitalization: TextCapitalization.sentences,
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            hintText: 'Write your thoughts here...',
                            filled: true,
                            fillColor: isDark
                                ? Colors.black.withValues(alpha: 0.18)
                                : theme.colorScheme.surfaceContainer
                                    .withValues(alpha: 0.65),
                            contentPadding: const EdgeInsets.all(14),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),

            // ── Bottom Save Bar ─────────────────────────────────
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                border: Border(
                  top: BorderSide(
                    color: theme.colorScheme.outlineVariant
                        .withValues(alpha: 0.45),
                  ),
                ),
              ),
              child: Row(
                children: [
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: _saving ? null : _openInFullEditor,
                    child: const Text('Full Editor'),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: _saving ? null : _saveToDiary,
                      icon: _saving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.check_rounded),
                      label: const Text('Save to Diary'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
