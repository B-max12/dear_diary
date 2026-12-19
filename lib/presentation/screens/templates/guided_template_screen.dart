import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/routing/navigation_extensions.dart';
import '../../../core/routing/route_names.dart';
import '../../../core/theme_engine/sanctuary_theme_provider.dart';
import '../../../core/utils/app_uuid.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/utils/document_codec.dart';
import '../../../core/utils/haptics.dart';
import '../../../domain/entities/diary_entry_patch.dart';
import '../../../domain/entities/diary_media.dart';
import '../../../domain/entities/entry_block.dart';
import '../../../domain/entities/mood.dart';
import '../../../domain/entities/writing_template.dart';
import '../../../services/security/app_lock_service.dart';
import '../../providers/customization_providers.dart';
import '../../providers/diary_providers.dart';
import '../../providers/diary_screen_providers.dart';
import '../../providers/embedding_providers.dart';
import '../../providers/media_providers.dart';

class _GuidedSection {
  _GuidedSection({required this.prompt, required this.controller, required this.focusNode});
  String prompt;
  final TextEditingController controller;
  final FocusNode focusNode;
}

/// Unified localized, offline-first Guided Writing draft screen (Section 04).
///
/// - Creates NOTHING until the writer actually types an answer or attaches media.
/// - Focuses the first answer above the keyboard.
/// - Allows multiline answers, skipped questions, editable prompts, `+` sections,
///   free writing, and photo attachments.
/// - Strictly excludes hints and untouched/skipped prompts from saved entries,
///   snippets, and AI retrieval.
/// - Autosaves securely and protects Save against double taps.
class GuidedTemplateScreen extends ConsumerStatefulWidget {
  const GuidedTemplateScreen({
    super.key,
    required this.template,
    this.initialDate,
    this.autoFocusFirstAnswer = true,
  });

  final WritingTemplate template;
  final DateTime? initialDate;
  final bool autoFocusFirstAnswer;

  @override
  ConsumerState<GuidedTemplateScreen> createState() =>
      _GuidedTemplateScreenState();
}

class _GuidedTemplateScreenState extends ConsumerState<GuidedTemplateScreen> {
  final List<_GuidedSection> _sections = <_GuidedSection>[];
  final List<DiaryMedia> _photos = <DiaryMedia>[];
  late DateTime _entryDate;
  String? _selectedMoodId;
  String? _draftEntryId;
  bool _saving = false;
  bool _dirty = false;
  bool _initialized = false;
  Timer? _autosaveTimer;
  late WritingTemplate _localizedTemplate;

  @override
  void initState() {
    super.initState();
    _entryDate = widget.initialDate ?? DateTime.now();
    _localizedTemplate = widget.template;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final locale = ref.read(appCustomizationsProvider).localeCode;
    _localizedTemplate = widget.template.localizedFor(locale);
    for (final prompt in _localizedTemplate.promptSections) {
      final ctrl = TextEditingController();
      ctrl.addListener(_onAnswerChanged);
      _sections.add(
        _GuidedSection(
          prompt: prompt,
          controller: ctrl,
          focusNode: FocusNode(),
        ),
      );
    }
    if (widget.autoFocusFirstAnswer && _sections.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _sections.first.focusNode.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _autosaveTimer?.cancel();
    for (final s in _sections) {
      s.controller.removeListener(_onAnswerChanged);
      s.controller.dispose();
      s.focusNode.dispose();
    }
    super.dispose();
  }

  int get _answeredCount =>
      _sections.where((s) => s.controller.text.trim().isNotEmpty).length;

  /// Compiles ONLY answered sections — excluding hints and skipped prompts.
  String _compileAnsweredOnly() {
    return WritingTemplate.compileAnsweredSections([
      for (final s in _sections)
        (prompt: s.prompt, answer: s.controller.text),
    ]);
  }

  void _onAnswerChanged() {
    _dirty = true;
    if (mounted) setState(() {});
    _autosaveTimer?.cancel();
    if (_answeredCount == 0 && _photos.isEmpty) return;
    _autosaveTimer = Timer(const Duration(seconds: 2), () {
      if (mounted && _dirty && !_saving) {
        unawaited(_persistDraft(showFeedback: false, openAfterSave: false));
      }
    });
  }

  Future<String?> _persistDraft({
    required bool showFeedback,
    required bool openAfterSave,
  }) async {
    if (_saving) return _draftEntryId;
    final compiled = _compileAnsweredOnly();
    if (compiled.isEmpty && _photos.isEmpty) {
      if (showFeedback && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Write at least one response before saving.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return null;
    }

    setState(() => _saving = true);
    try {
      final repo = ref.read(diaryRepositoryProvider);
      final blockRepo = ref.read(entryBlockRepositoryProvider);
      final title = _localizedTemplate.defaultEntryTitle.isEmpty
          ? _localizedTemplate.title
          : _localizedTemplate.defaultEntryTitle;

      if (_draftEntryId == null) {
        final created = await repo.create(
          entryDate: _entryDate,
          title: title,
          moodId: _selectedMoodId,
          content: compiled,
        );
        _draftEntryId = created.id;
      } else {
        await repo.update(
          _draftEntryId!,
          DiaryEntryPatch(
            entryDate: FieldPatch.set(_entryDate),
            title: FieldPatch.set(title),
            moodId: _selectedMoodId != null
                ? FieldPatch.set(_selectedMoodId)
                : const FieldPatch.clear(),
            content: FieldPatch.set(compiled),
          ),
        );
      }

      final ownerId = ref.read(sessionReaderProvider).currentUserId ?? 'local_user';
      final blocks = <EntryBlock>[];
      var pos = 0;
      if (compiled.isNotEmpty) {
        blocks.add(
          EntryBlock(
            id: AppUuid.generate(),
            userId: ownerId,
            entryId: _draftEntryId!,
            blockType: DocumentCodec.blockText,
            position: pos++,
            content: compiled,
          ),
        );
      }
      for (final photo in _photos) {
        blocks.add(
          EntryBlock(
            id: AppUuid.generate(),
            userId: ownerId,
            entryId: _draftEntryId!,
            blockType: DocumentCodec.blockImage,
            position: pos++,
            content: photo.id,
          ),
        );
      }
      await blockRepo.replaceAll(_draftEntryId!, blocks);

      final emb = ref.read(embeddingServiceProvider).value;
      if (emb != null && emb.isReady && compiled.isNotEmpty) {
        unawaited(emb.updateEntryEmbeddings(entryId: _draftEntryId!, content: compiled));
      }

      _dirty = false;
      ref.invalidate(allEntriesProvider);
      ref.invalidate(todayEntriesProvider);

      if (mounted) {
        if (showFeedback) {
          AppHaptics.mediumImpact();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Saved "$title" to your diary.'),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
        if (openAfterSave) {
          context.pushReplacement(RouteNames.diaryEntryPath(_draftEntryId!));
        }
      }
      return _draftEntryId;
    } catch (e) {
      if (mounted && showFeedback) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not save entry: $e'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return _draftEntryId;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _entryDate,
      firstDate: DateTime(1900),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (picked != null && mounted) {
      setState(() => _entryDate = picked);
      if (_draftEntryId != null) _onAnswerChanged();
    }
  }

  Future<void> _attachPhoto() async {
    try {
      final picked = await AppLockService.runWithPickerBypass(
        () => ImagePicker().pickImage(
          source: ImageSource.gallery,
          maxWidth: 2000,
          imageQuality: 85,
        ),
      );
      if (picked == null || !mounted) return;
      final bytes = await picked.readAsBytes();
      await attachPhotoBytes(bytes);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not attach photo.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  /// Directly attach raw photo bytes offline (usable both from UI picker and E2E tests).
  Future<void> attachPhotoBytes(List<int> bytes) async {
    final repo = ref.read(diaryRepositoryProvider);
    if (_draftEntryId == null) {
      final title = _localizedTemplate.defaultEntryTitle.isEmpty
          ? _localizedTemplate.title
          : _localizedTemplate.defaultEntryTitle;
      final created = await repo.create(
        entryDate: _entryDate,
        title: title,
        moodId: _selectedMoodId,
        content: _compileAnsweredOnly(),
      );
      _draftEntryId = created.id;
    }
    final media = await ref.read(mediaRepositoryProvider).createPhoto(
          entryId: _draftEntryId!,
          originalBytes: Uint8List.fromList(bytes),
        );
    if (!mounted) return;
    setState(() => _photos.add(media));
    await _persistDraft(showFeedback: false, openAfterSave: false);
  }

  Future<void> _editPromptTitle(int index) async {
    final ctrl = TextEditingController(text: _sections[index].prompt);
    final updated = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Question Prompt'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLines: 2,
          decoration: const InputDecoration(
            hintText: 'Enter custom question or section heading',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (updated != null && updated.isNotEmpty && mounted) {
      setState(() => _sections[index].prompt = updated);
      if (_sections[index].controller.text.trim().isNotEmpty) {
        _onAnswerChanged();
      }
    }
  }

  void _addCustomSection({String label = 'Additional thoughts'}) {
    final ctrl = TextEditingController();
    ctrl.addListener(_onAnswerChanged);
    final focus = FocusNode();
    setState(() {
      _sections.add(
        _GuidedSection(prompt: label, controller: ctrl, focusNode: focus),
      );
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) focus.requestFocus();
    });
  }

  bool _isRtl(String text) =>
      RegExp(r'[\u0600-\u06FF\u0750-\u077F]').hasMatch(text);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final moods = ref.watch(displayMoodsProvider).value ?? const <Mood>[];
    final sanctuaryDef = ref.watch(activeSanctuaryThemeProvider);
    final atmosphere = ref.watch(sanctuaryAtmosphereProvider);
    final isNight = atmosphere.resolveIsNight(theme.brightness, DateTime.now());
    final useSanctuary = sanctuaryDef.id.usesSanctuaryChrome;
    final tokens = sanctuaryDef.tokensFor(isNight);

    final templateRtl = _isRtl(_localizedTemplate.title) ||
        _sections.any((s) => _isRtl(s.prompt));

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_dirty && (_answeredCount > 0 || _photos.isNotEmpty)) {
          unawaited(_persistDraft(showFeedback: false, openAfterSave: false));
        }
        context.safePop(RouteNames.templates);
      },
      child: Scaffold(
        key: ValueKey('guided_template_${_localizedTemplate.id}'),
        backgroundColor: useSanctuary ? tokens.background : null,
        appBar: AppBar(
          backgroundColor: useSanctuary ? tokens.surface : null,
          foregroundColor: useSanctuary ? tokens.textPrimary : null,
          leading: const AppBackButton(fallbackRoute: RouteNames.templates),
          title: Text(
            _localizedTemplate.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: useSanctuary
                ? TextStyle(
                    fontFamily: sanctuaryDef.headingFontFamily ?? 'serif',
                    fontWeight: FontWeight.w700,
                  )
                : null,
          ),
          actions: [
            IconButton(
              key: const Key('guided_attach_photo_button'),
              tooltip: 'Attach Photo',
              icon: const Icon(Icons.photo_outlined),
              onPressed: _saving ? null : _attachPhoto,
            ),
            IconButton(
              key: const Key('guided_date_button'),
              tooltip: 'Change Date',
              icon: const Icon(Icons.calendar_today_outlined, size: 20),
              onPressed: _saving ? null : _pickDate,
            ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              // Compact Header Card with date + progress + concise description
              Container(
                width: double.infinity,
                margin: const EdgeInsets.fromLTRB(16, 6, 16, 6),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  color: useSanctuary
                      ? tokens.surface
                      : theme.colorScheme.primaryContainer.withValues(alpha: 0.35),
                  border: Border.all(
                    color: useSanctuary
                        ? tokens.border.withValues(alpha: 0.8)
                        : theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
                  ),
                ),
                child: Row(
                  children: [
                    Text(
                      _localizedTemplate.emoji,
                      style: const TextStyle(fontSize: 24),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _localizedTemplate.subtitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            textDirection:
                                templateRtl ? TextDirection.rtl : TextDirection.ltr,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: useSanctuary
                                  ? tokens.textPrimary
                                  : theme.colorScheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${DiaryDateFormat.shortDate(_entryDate)} · $_answeredCount / ${_sections.length} answered',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: useSanctuary
                                  ? tokens.textSecondary
                                  : theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // Gentle tip (strictly excluded from saved entry content!)
              if (_localizedTemplate.note != null &&
                  _localizedTemplate.note!.trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 2, 18, 4),
                  child: Text(
                    _localizedTemplate.note!,
                    textDirection:
                        templateRtl ? TextDirection.rtl : TextDirection.ltr,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: useSanctuary
                          ? tokens.textSecondary
                          : theme.colorScheme.onSurfaceVariant,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ),

              // Mood selector row
              if (moods.isNotEmpty)
                SizedBox(
                  height: 42,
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
                          if (_draftEntryId != null) _onAnswerChanged();
                        },
                      );
                    },
                  ),
                ),

              // Single-column questions with generous multiline answer space
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                  children: [
                    for (var i = 0; i < _sections.length; i++) ...[
                      if (i > 0) const SizedBox(height: 12),
                      _GuidedQuestionCard(
                        index: i,
                        section: _sections[i],
                        useSanctuary: useSanctuary,
                        tokens: tokens,
                        isDark: isDark,
                        onEditPrompt: () => _editPromptTitle(i),
                      ),
                    ],
                    if (_photos.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final photo in _photos)
                            _GuidedPhotoChip(
                              media: photo,
                              onRemove: () {
                                setState(() => _photos.remove(photo));
                                _onAnswerChanged();
                              },
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          key: const Key('guided_add_section_button'),
                          onPressed: () => _addCustomSection(),
                          icon: const Icon(Icons.add, size: 18),
                          label: const Text('Add section'),
                        ),
                        OutlinedButton.icon(
                          key: const Key('guided_free_writing_button'),
                          onPressed: () => _addCustomSection(label: 'Free writing'),
                          icon: const Icon(Icons.notes_rounded, size: 18),
                          label: const Text('Free writing'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Sticky Save Bar
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
                child: SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton.icon(
                    key: const Key('guided_save_button'),
                    style: useSanctuary
                        ? FilledButton.styleFrom(
                            backgroundColor: tokens.primaryAccent,
                            foregroundColor: Colors.white,
                          )
                        : null,
                    onPressed: _saving
                        ? null
                        : () => _persistDraft(
                              showFeedback: true,
                              openAfterSave: true,
                            ),
                    icon: _saving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.check_rounded),
                    label: Text(
                      _saving ? 'Saving…' : 'Save Entry',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GuidedQuestionCard extends StatelessWidget {
  const _GuidedQuestionCard({
    required this.index,
    required this.section,
    required this.useSanctuary,
    required this.tokens,
    required this.isDark,
    required this.onEditPrompt,
  });

  final int index;
  final _GuidedSection section;
  final bool useSanctuary;
  final dynamic tokens;
  final bool isDark;
  final VoidCallback onEditPrompt;

  bool _isRtl(String text) =>
      RegExp(r'[\u0600-\u06FF\u0750-\u077F]').hasMatch(text);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasAnswer = section.controller.text.trim().isNotEmpty;
    final dir = _isRtl(section.controller.text) || _isRtl(section.prompt)
        ? TextDirection.rtl
        : Directionality.of(context);

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: useSanctuary
            ? tokens.surface
            : (isDark
                ? theme.colorScheme.surfaceContainerHigh
                : theme.colorScheme.surfaceContainerLowest),
        border: Border.all(
          color: hasAnswer
              ? (useSanctuary ? tokens.primaryAccent : theme.colorScheme.primary)
                  .withValues(alpha: 0.6)
              : (useSanctuary
                      ? tokens.border
                      : theme.colorScheme.outlineVariant)
                  .withValues(alpha: 0.65),
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  section.prompt,
                  textDirection: _isRtl(section.prompt)
                      ? TextDirection.rtl
                      : Directionality.of(context),
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    color: useSanctuary
                        ? tokens.textPrimary
                        : theme.colorScheme.onSurface,
                  ),
                ),
              ),
              IconButton(
                key: ValueKey('guided_edit_prompt_$index'),
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                tooltip: 'Edit prompt',
                icon: Icon(
                  Icons.edit_outlined,
                  size: 16,
                  color: useSanctuary
                      ? tokens.textSecondary
                      : theme.colorScheme.onSurfaceVariant,
                ),
                onPressed: onEditPrompt,
              ),
            ],
          ),
          const SizedBox(height: 6),
          TextField(
            key: ValueKey('guided_answer_$index'),
            controller: section.controller,
            focusNode: section.focusNode,
            textDirection: dir,
            keyboardType: TextInputType.multiline,
            maxLines: null,
            minLines: 3,
            style: TextStyle(
              fontSize: 15.5,
              height: 1.55,
              color: useSanctuary
                  ? tokens.textPrimary
                  : theme.colorScheme.onSurface,
            ),
            decoration: InputDecoration(
              hintText: dir == TextDirection.rtl
                  ? 'یہاں اپنا جواب لکھیں...'
                  : 'Write your reflection here...',
              border: InputBorder.none,
              isCollapsed: true,
              contentPadding: const EdgeInsets.symmetric(vertical: 4),
            ),
          ),
        ],
      ),
    );
  }
}

class _GuidedPhotoChip extends ConsumerWidget {
  const _GuidedPhotoChip({required this.media, required this.onRemove});
  final DiaryMedia media;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final file = ref.watch(mediaOriginalFileProvider(media.id)).value;
    return Stack(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            width: 84,
            height: 84,
            child: file != null && file.existsSync()
                ? Image.file(file, fit: BoxFit.cover)
                : Container(
                    color: Colors.black12,
                    child: const Icon(Icons.photo_outlined),
                  ),
          ),
        ),
        Positioned(
          top: 2,
          right: 2,
          child: InkWell(
            onTap: onRemove,
            child: const CircleAvatar(
              radius: 10,
              backgroundColor: Colors.black54,
              child: Icon(Icons.close, size: 12, color: Colors.white),
            ),
          ),
        ),
      ],
    );
  }
}
