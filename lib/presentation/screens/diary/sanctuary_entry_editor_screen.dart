import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/routing/navigation_extensions.dart';
import '../../../core/routing/route_names.dart';
import '../../../core/theme_engine/sanctuary_theme_id.dart';
import '../../../core/theme_engine/sanctuary_theme_provider.dart';
import '../../../core/theme_engine/sanctuary_theme_tokens.dart';
import '../../../core/utils/app_uuid.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/utils/document_codec.dart';
import '../../../core/utils/haptics.dart';
import '../../../domain/entities/category.dart';
import '../../../domain/entities/diary_entry_patch.dart';
import '../../../domain/entities/diary_media.dart';
import '../../../domain/entities/entry_block.dart';
import '../../../domain/entities/mood.dart';
import '../../../services/security/app_lock_service.dart';
import '../../controllers/voice_recorder_controller.dart';
import '../../providers/customization_providers.dart';
import '../../providers/diary_providers.dart';
import '../../providers/diary_screen_providers.dart';
import '../../providers/embedding_providers.dart';
import '../../providers/lookup_providers.dart';
import '../../providers/media_providers.dart';
import '../../widgets/voice_recorder_sheet.dart';
import '../typewriter/services/typewriter_sound_service.dart';
import '../typewriter/widgets/carriage_rail_assembly.dart';

/// Writing nib options for the Jade Serenity caret-replacing pen.
enum JadePenStyle {
  featherQuill('Feather Quill'),
  bambooBrush('Bamboo Brush');

  const JadePenStyle(this.label);
  final String label;
}

/// Theme-faithful, real-editable New / Edit Entry screen shared by all 5
/// Personal Sanctuaries (Storybook, The Typewriter, Ethereal Glass,
/// Jade Serenity, and My World).
///
/// Guarantees:
/// - T1: Tapping editable text ALWAYS reopens the soft keyboard via explicit
///   `TextInput.show` even if the FocusNode already holds focus; zero dark gap.
/// - T2: Native editable multiline `TextField` supporting tap-to-place caret,
///   mid-sentence edits, selection, Urdu/English/mixed IME composition, and
///   scroll position preservation with zero cursor jump.
/// - T3: Retains the active Sanctuary theme for blank, populated, saved, and
///   reopened entries across every entry point (never falls back to Classic).
/// - T4: Safe-bounded top bar and 5-tool bottom bar preventing left-corner
///   button overflow on narrow screens (320dp+), large text scales, and RTL.
class SanctuaryEntryEditorScreen extends ConsumerStatefulWidget {
  const SanctuaryEntryEditorScreen({
    super.key,
    this.entryId,
    this.forcedThemeId,
    this.initialDate,
    this.initialCategoryId,
    this.initialCategoryNameHint,
    this.initialMoodId,
    this.initialMoodNameHint,
    this.initialTitle,
    this.initialContent,
    this.initialAudioPath,
    this.autoFocusKeyboard = false,
  });

  final String? entryId;
  final SanctuaryThemeId? forcedThemeId;
  final DateTime? initialDate;
  final String? initialCategoryId;
  final String? initialCategoryNameHint;
  final String? initialMoodId;
  final String? initialMoodNameHint;
  final String? initialTitle;
  final String? initialContent;
  final String? initialAudioPath;
  final bool autoFocusKeyboard;

  @override
  ConsumerState<SanctuaryEntryEditorScreen> createState() =>
      _SanctuaryEntryEditorScreenState();
}

class _SanctuaryEntryEditorScreenState
    extends ConsumerState<SanctuaryEntryEditorScreen>
    with TickerProviderStateMixin {
  static const List<({String key, String label})> _fiveMoods = [
    (key: 'happy', label: 'Happy'),
    (key: 'calm', label: 'Calm'),
    (key: 'sad', label: 'Sad'),
    (key: 'tired', label: 'Tired'),
    (key: 'loved', label: 'Loved'),
  ];

  late final TextEditingController _titleController;
  late final TextEditingController _bodyController;
  late final FocusNode _titleFocusNode;
  late final FocusNode _bodyFocusNode;
  final ScrollController _bodyScrollController = ScrollController();

  final TypewriterSoundService _soundService = TypewriterSoundService();
  bool _soundEnabled = true;
  bool _showRichTextBar = false;

  // Typewriter mechanical carriage & strike animations (synced to real caret X)
  late final AnimationController _typewriterStrikeController;
  late final AnimationController _typewriterReturnLedController;

  // Storybook Quill & Jade Serenity caret-replacing pen + grapheme-aware reveal
  JadePenStyle _jadePenStyle = JadePenStyle.featherQuill;
  late final AnimationController _penStrokeController;
  late final AnimationController _penRestController;
  Timer? _penIdleTimer;
  bool _penTypingActive = false;
  int _lastKeystrokeMs = 0;
  double _typingSpeedNorm = 0.0;
  int _prevLineCount = 1;
  String _prevBodyText = '';
  double _editorTextWidth = 300.0;
  Offset? _bodyPointerDownPos;
  // Last committed grapheme run for Jade synchronized writing reveal
  int _jadeRevealStart = 0;
  int _jadeRevealEnd = 0;
  bool _jadeRevealActive = false;

  // Persisted entry state
  String? _entryId;
  late DateTime _entryDate;
  String? _selectedMoodId;
  String? _selectedCategoryId;
  final List<DiaryMedia> _attachedMedia = <DiaryMedia>[];
  TextDirection? _manualDirection;
  bool _loading = false;
  bool _saving = false;
  bool _dirty = false;
  Timer? _autosaveTimer;
  String? _error;

  @override
  void initState() {
    super.initState();
    _entryId = widget.entryId;
    _entryDate = widget.initialDate ?? DateTime.now();
    _selectedMoodId = AppUuid.isValid(widget.initialMoodId)
        ? widget.initialMoodId
        : null;
    _selectedCategoryId = AppUuid.isValid(widget.initialCategoryId)
        ? widget.initialCategoryId
        : null;

    _titleController = TextEditingController(text: widget.initialTitle ?? '');
    _bodyController = TextEditingController(text: widget.initialContent ?? '');
    _prevBodyText = _bodyController.text;
    _titleFocusNode = FocusNode();
    _bodyFocusNode = FocusNode();

    _penStrokeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 160),
    );
    _penRestController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);
    _typewriterStrikeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 135),
    );
    _typewriterReturnLedController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );

    _bodyController.addListener(_onBodyValueChanged);
    _bodyFocusNode.addListener(_onBodyFocusChanged);
    _bodyScrollController.addListener(_onBodyScrolled);
    _soundService.initialize();

    if (widget.entryId != null) {
      _loadExistingEntry(widget.entryId!);
    } else {
      _resolveHintsIfNeeded();
      if (widget.initialAudioPath != null &&
          widget.initialAudioPath!.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _attachAudioFromPath(widget.initialAudioPath!);
        });
      }
      if (widget.autoFocusKeyboard) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _ensureKeyboardOpen();
        });
      }
    }
  }

  @override
  void dispose() {
    _autosaveTimer?.cancel();
    _penIdleTimer?.cancel();
    _bodyController.removeListener(_onBodyValueChanged);
    _bodyFocusNode.removeListener(_onBodyFocusChanged);
    _bodyScrollController.removeListener(_onBodyScrolled);
    _titleController.dispose();
    _bodyController.dispose();
    _titleFocusNode.dispose();
    _bodyFocusNode.dispose();
    _bodyScrollController.dispose();
    _penStrokeController.dispose();
    _penRestController.dispose();
    _typewriterStrikeController.dispose();
    _typewriterReturnLedController.dispose();
    _soundService.dispose();
    super.dispose();
  }

  Future<void> _resolveHintsIfNeeded() async {
    final moodHint = widget.initialMoodNameHint ??
        (!AppUuid.isValid(widget.initialMoodId) ? widget.initialMoodId : null);
    if (_selectedMoodId == null && moodHint != null && moodHint.isNotEmpty) {
      try {
        final moods = await ref.read(lookupRepositoryProvider).getMoods();
        final match = moods
            .where((m) => m.name.toLowerCase().contains(moodHint.toLowerCase()))
            .firstOrNull;
        if (match != null && mounted) {
          setState(() => _selectedMoodId = match.id);
        }
      } catch (_) {}
    }
    final catHint = widget.initialCategoryNameHint ??
        (!AppUuid.isValid(widget.initialCategoryId)
            ? widget.initialCategoryId
            : null);
    if (_selectedCategoryId == null && catHint != null && catHint.isNotEmpty) {
      try {
        final cats = await ref.read(lookupRepositoryProvider).getCategories();
        final match = cats
            .where((c) => c.name.toLowerCase().contains(catHint.toLowerCase()))
            .firstOrNull;
        if (match != null && mounted) {
          setState(() => _selectedCategoryId = match.id);
        }
      } catch (_) {}
    }
  }

  Future<void> _loadExistingEntry(String id) async {
    setState(() => _loading = true);
    try {
      final repo = ref.read(diaryRepositoryProvider);
      final entry = await repo.getById(id);
      if (!mounted) return;
      if (entry == null) {
        setState(() {
          _loading = false;
          _error = 'This entry could not be found.';
        });
        return;
      }

      // Load attached media for this entry from blocks/media repository
      final blockRepo = ref.read(entryBlockRepositoryProvider);
      final blocks = await blockRepo.getByEntry(id);
      final mediaRepo = ref.read(mediaRepositoryProvider);
      final loadedMedia = <DiaryMedia>[];
      for (final b in blocks) {
        if ((b.blockType == DocumentCodec.blockImage ||
                b.blockType == 'photo' ||
                b.blockType == DocumentCodec.blockAudio ||
                b.blockType == 'video') &&
            b.content != null &&
            b.content!.isNotEmpty) {
          final m = await mediaRepo.getById(b.content!);
          if (m != null) loadedMedia.add(m);
        }
      }

      if (!mounted) return;
      _titleController.text = entry.title ?? '';
      _bodyController.text = entry.content;
      _prevBodyText = entry.content;
      _prevLineCount = '\n'.allMatches(entry.content).length + 1;
      setState(() {
        _entryId = entry.id;
        _entryDate = entry.entryDate;
        _selectedMoodId = entry.moodId;
        _selectedCategoryId = entry.categoryId;
        _attachedMedia
          ..clear()
          ..addAll(loadedMedia);
        _dirty = false;
        _loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Could not open this entry.';
        });
      }
    }
  }

  SanctuaryThemeId _resolvedThemeId() {
    final forced = widget.forcedThemeId;
    final SanctuaryThemeId active =
        forced ?? ref.read(activeSanctuaryIdProvider);
    if (active == SanctuaryThemeId.classic) {
      return SanctuaryThemeId.storybook;
    }
    return active;
  }

  /// T1 FIX: Guarantees soft keyboard opens when user taps editable text,
  /// even when FocusNode retained focus after system keyboard dismissal.
  void _ensureKeyboardOpen() {
    if (!_bodyFocusNode.hasFocus) {
      _bodyFocusNode.requestFocus();
    }
    try {
      SystemChannels.textInput.invokeMethod<void>('TextInput.show');
    } catch (_) {}
  }

  void _onBodyFocusChanged() {
    if (mounted) setState(() {});
  }

  void _onBodyScrolled() {
    final t = _resolvedThemeId();
    if ((t == SanctuaryThemeId.jadeSerenity ||
            t == SanctuaryThemeId.storybook ||
            t == SanctuaryThemeId.typewriter) &&
        mounted) {
      setState(() {});
    }
  }

  void _onBodyValueChanged() {
    final current = _bodyController.text;
    final themeId = _resolvedThemeId();
    if (current != _prevBodyText) {
      final delta = current.length - _prevBodyText.length;
      final addedGraphemes =
          current.characters.length - _prevBodyText.characters.length;
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final dt =
          _lastKeystrokeMs == 0 ? 300 : (nowMs - _lastKeystrokeMs).clamp(35, 800);
      _lastKeystrokeMs = nowMs;
      _typingSpeedNorm = (1.0 - (dt - 35) / 765.0).clamp(0.0, 1.0);
      final reducedMotion =
          (mounted && MediaQuery.disableAnimationsOf(context)) ||
              ref.read(appCustomizationsProvider).effectiveLiteMode;

      // Subtle typewriter mechanical carriage strike + sound/haptics
      if (themeId == SanctuaryThemeId.typewriter) {
        if (!reducedMotion) {
          _typewriterStrikeController.forward(from: 0.0);
        }
        if (delta > 0) {
          final sel = _bodyController.selection;
          final idx =
              (sel.isValid && sel.baseOffset > 0 && sel.baseOffset <= current.length)
                  ? sel.baseOffset - 1
                  : current.length - 1;
          final ch = current[idx];
          if (ch == '\n') {
            if (!reducedMotion) {
              _typewriterReturnLedController.forward(from: 0.0);
            }
            if (_soundEnabled) _soundService.playCarriageReturn();
          } else if (ch == ' ') {
            if (_soundEnabled) _soundService.playSpace();
          } else {
            if (_soundEnabled) _soundService.playKeystroke();
          }
        } else if (delta < 0) {
          if (_soundEnabled) _soundService.playBackspace();
        }
        _penTypingActive = true;
        _penIdleTimer?.cancel();
        _penIdleTimer = Timer(const Duration(milliseconds: 700), () {
          if (mounted) setState(() => _penTypingActive = false);
        });
      }

      // Storybook quill + Jade Serenity grapheme-aware synchronized writing reveal
      if (themeId == SanctuaryThemeId.jadeSerenity ||
          themeId == SanctuaryThemeId.storybook) {
        final linesNow = '\n'.allMatches(current).length + 1;
        final sel = _bodyController.selection;
        // Animate by grapheme run without splitting combining marks / RTL ligatures;
        // long pastes (> 12 graphemes) settle directly at final insertion point.
        if (themeId == SanctuaryThemeId.jadeSerenity &&
            !reducedMotion &&
            addedGraphemes > 0 &&
            addedGraphemes <= 12 &&
            sel.isValid &&
            sel.isCollapsed) {
          final end = sel.baseOffset.clamp(0, current.length);
          final beforeEnd = current.substring(0, end);
          final tail = beforeEnd.characters.takeLast(addedGraphemes).toString();
          _jadeRevealStart = (end - tail.length).clamp(0, end);
          _jadeRevealEnd = end;
          _jadeRevealActive = true;
        } else {
          _jadeRevealActive = false;
        }

        if (!reducedMotion) {
          _penStrokeController.duration = Duration(
            milliseconds: linesNow != _prevLineCount
                ? 210
                : (145 - (_typingSpeedNorm * 50).round()),
          );
          _penStrokeController.forward(from: 0.0);
        }
        _prevLineCount = linesNow;
        _penTypingActive = true;
        _penIdleTimer?.cancel();
        _penIdleTimer = Timer(const Duration(milliseconds: 700), () {
          if (mounted) {
            setState(() {
              _penTypingActive = false;
              _jadeRevealActive = false;
            });
          }
        });
      }

      _prevBodyText = current;
      _markDirtyAndScheduleAutosave();
    }
  }

  /// Wraps the active selection (or inserts formatted markers at the caret)
  /// without ever discarding focus or obscuring the attachment bar.
  void _applyInlineFormat(String prefix, String suffix) {
    final val = _bodyController.value;
    final text = val.text;
    final sel = val.selection.isValid
        ? val.selection
        : TextSelection.collapsed(offset: text.length);
    final start = sel.start.clamp(0, text.length);
    final end = sel.end.clamp(start, text.length);
    final selected = text.substring(start, end);
    final replacement = '$prefix$selected$suffix';
    final nextText = text.replaceRange(start, end, replacement);
    final nextCursor = selected.isEmpty
        ? start + prefix.length
        : start + replacement.length;
    _bodyController.value = TextEditingValue(
      text: nextText,
      selection: TextSelection.collapsed(offset: nextCursor),
    );
    _ensureKeyboardOpen();
    _markDirtyAndScheduleAutosave();
  }

  /// Inserts or toggles a line-start Markdown block marker (`# `, `• `, `1. `, `> `, `---`).
  void _applyLineFormat(String marker, {bool standaloneBlock = false}) {
    final val = _bodyController.value;
    final text = val.text;
    final offset = val.selection.isValid
        ? val.selection.baseOffset.clamp(0, text.length)
        : text.length;
    if (standaloneBlock) {
      final insertion = (offset > 0 && text[offset - 1] != '\n')
          ? '\n$marker\n'
          : '$marker\n';
      final nextText = text.replaceRange(offset, offset, insertion);
      _bodyController.value = TextEditingValue(
        text: nextText,
        selection: TextSelection.collapsed(offset: offset + insertion.length),
      );
      _ensureKeyboardOpen();
      _markDirtyAndScheduleAutosave();
      return;
    }
    final lineStart = offset == 0 ? 0 : (text.lastIndexOf('\n', offset - 1) + 1);
    final lineText = text.substring(lineStart);
    if (lineText.startsWith(marker)) {
      final nextText = text.replaceRange(lineStart, lineStart + marker.length, '');
      _bodyController.value = TextEditingValue(
        text: nextText,
        selection: TextSelection.collapsed(
          offset: (offset - marker.length).clamp(lineStart, nextText.length),
        ),
      );
    } else {
      final nextText = text.replaceRange(lineStart, lineStart, marker);
      _bodyController.value = TextEditingValue(
        text: nextText,
        selection: TextSelection.collapsed(offset: offset + marker.length),
      );
    }
    _ensureKeyboardOpen();
    _markDirtyAndScheduleAutosave();
  }

  Future<void> _openAllMoodsSheet(
    List<Mood> moods,
    SanctuaryThemeDefinition def,
    SanctuaryColorTokens tokens,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: tokens.surface,
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.62,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'All Moods',
                  style: TextStyle(
                    fontFamily: def.headingFontFamily ?? 'serif',
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: tokens.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Tap a mood to select it, or tap again to clear.',
                  style: TextStyle(fontSize: 12.5, color: tokens.textSecondary),
                ),
                const SizedBox(height: 14),
                Flexible(
                  child: SingleChildScrollView(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final m in moods)
                          Builder(
                            builder: (_) {
                              final isSel = _selectedMoodId == m.id;
                              return InkWell(
                                key: ValueKey('all_moods_item_${m.id}'),
                                borderRadius: BorderRadius.circular(16),
                                onTap: () {
                                  AppHaptics.selection();
                                  setState(() {
                                    _selectedMoodId = isSel ? null : m.id;
                                  });
                                  _markDirtyAndScheduleAutosave();
                                  Navigator.of(ctx).pop();
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(16),
                                    color: isSel
                                        ? tokens.primaryAccent
                                            .withValues(alpha: 0.18)
                                        : tokens.surfaceSecondary,
                                    border: Border.all(
                                      color: isSel
                                          ? tokens.primaryAccent
                                          : tokens.border.withValues(alpha: 0.7),
                                      width: isSel ? 1.5 : 1.0,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Image.asset(
                                        def.assets.moodAssetFor(m.name),
                                        width: 22,
                                        height: 22,
                                        errorBuilder: (_, __, ___) => Text(
                                          m.icon,
                                          style: const TextStyle(fontSize: 16),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        m.name,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: isSel
                                              ? FontWeight.w700
                                              : FontWeight.w500,
                                          color: isSel
                                              ? tokens.primaryAccent
                                              : tokens.textPrimary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _markDirtyAndScheduleAutosave() {
    _dirty = true;
    _autosaveTimer?.cancel();
    _autosaveTimer = Timer(const Duration(seconds: 2), () {
      if (mounted && _dirty && !_saving) {
        unawaited(_persistEntry(showFeedback: false, popAfter: false));
      }
    });
  }

  Future<String?> _persistEntry({
    required bool showFeedback,
    required bool popAfter,
  }) async {
    if (_saving) return _entryId;
    final rawTitle = _titleController.text.trim();
    final rawBody = _bodyController.text;
    final hasAnyContent =
        rawTitle.isNotEmpty || rawBody.trim().isNotEmpty || _attachedMedia.isNotEmpty;

    if (!hasAnyContent) {
      if (popAfter && mounted) context.safePop(RouteNames.today);
      return _entryId;
    }

    setState(() => _saving = true);
    try {
      final repo = ref.read(diaryRepositoryProvider);
      final blockRepo = ref.read(entryBlockRepositoryProvider);

      final titleToSave = rawTitle.isNotEmpty ? rawTitle : null;

      if (_entryId == null) {
        final created = await repo.create(
          entryDate: _entryDate,
          title: titleToSave,
          categoryId: _selectedCategoryId,
          moodId: _selectedMoodId,
          content: rawBody,
        );
        _entryId = created.id;
      } else {
        await repo.update(
          _entryId!,
          DiaryEntryPatch(
            entryDate: FieldPatch.set(_entryDate),
            title: titleToSave != null
                ? FieldPatch.set(titleToSave)
                : const FieldPatch.clear(),
            categoryId: _selectedCategoryId != null
                ? FieldPatch.set(_selectedCategoryId)
                : const FieldPatch.clear(),
            moodId: _selectedMoodId != null
                ? FieldPatch.set(_selectedMoodId)
                : const FieldPatch.clear(),
            content: FieldPatch.set(rawBody),
          ),
        );
      }

      // Sync blocks so Classic EntryEditorScreen / PhotoAlbum / Reader see text + media
      final ownerId = ref.read(sessionReaderProvider).currentUserId ?? 'local_user';
      final blocksToStore = <EntryBlock>[];
      var pos = 0;
      if (rawBody.trim().isNotEmpty) {
        blocksToStore.add(
          EntryBlock(
            id: AppUuid.generate(),
            userId: ownerId,
            entryId: _entryId!,
            blockType: DocumentCodec.blockText,
            position: pos++,
            content: rawBody,
          ),
        );
      }
      for (final m in _attachedMedia) {
        blocksToStore.add(
          EntryBlock(
            id: AppUuid.generate(),
            userId: ownerId,
            entryId: _entryId!,
            blockType: m.isAudio
                ? DocumentCodec.blockAudio
                : DocumentCodec.blockImage,
            position: pos++,
            content: m.id,
          ),
        );
      }
      await blockRepo.replaceAll(_entryId!, blocksToStore);

      // Keep Safina semantic embeddings fresh
      final emb = ref.read(embeddingServiceProvider).value;
      if (emb != null && emb.isReady) {
        unawaited(emb.updateEntryEmbeddings(entryId: _entryId!, content: rawBody));
      }

      _dirty = false;
      ref.invalidate(allEntriesProvider);
      ref.invalidate(todayEntriesProvider);

      if (mounted) {
        if (showFeedback) {
          AppHaptics.mediumImpact();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                rawTitle.isNotEmpty
                    ? 'Saved "$rawTitle"'
                    : 'Saved entry to your diary',
              ),
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 2),
            ),
          );
        }
        if (popAfter) {
          context.safePop(RouteNames.today);
        }
      }
      return _entryId;
    } catch (e) {
      if (mounted && showFeedback) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not save entry: $e'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return _entryId;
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
      _markDirtyAndScheduleAutosave();
    }
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final picked = await AppLockService.runWithPickerBypass(
        () => ImagePicker().pickImage(
          source: source,
          maxWidth: 2000,
          imageQuality: 85,
        ),
      );
      if (picked == null || !mounted) return;
      final bytes = await picked.readAsBytes();
      final id = await _persistEntry(showFeedback: false, popAfter: false);
      if (id == null || !mounted) return;
      final media = await ref.read(mediaRepositoryProvider).createPhoto(
            entryId: id,
            originalBytes: bytes,
          );
      if (!mounted) return;
      setState(() => _attachedMedia.add(media));
      await _persistEntry(showFeedback: false, popAfter: false);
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

  Future<void> _recordVoiceNote() async {
    final recorded = await showModalBottomSheet<RecordedVoiceNote>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const VoiceRecorderSheet(),
    );
    if (recorded == null || !mounted) return;
    await _attachAudioFromPath(
      recorded.path,
      durationSeconds: recorded.durationSeconds,
    );
  }

  Future<void> _attachAudioFromPath(
    String path, {
    int durationSeconds = 0,
  }) async {
    try {
      final file = File(path);
      if (!await file.exists()) return;
      final id = await _persistEntry(showFeedback: false, popAfter: false);
      if (id == null || !mounted) return;
      final ext = path.split('.').last.toLowerCase();
      final media = await ref.read(mediaRepositoryProvider).createAudio(
            entryId: id,
            sourcePath: path,
            durationSeconds: durationSeconds,
            fileExtension: ext,
          );
      if (!mounted) return;
      setState(() => _attachedMedia.add(media));
      await _persistEntry(showFeedback: false, popAfter: false);
    } catch (_) {}
  }

  Future<void> _openCategoryAndTemplateSheet(
    List<Category> categories,
    SanctuaryThemeDefinition def,
    SanctuaryColorTokens tokens,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: tokens.surface,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Category & Guided Templates',
                style: TextStyle(
                  fontFamily: def.headingFontFamily ?? 'serif',
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: tokens.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('None'),
                    selected: _selectedCategoryId == null,
                    onSelected: (_) {
                      setState(() => _selectedCategoryId = null);
                      _markDirtyAndScheduleAutosave();
                      Navigator.pop(ctx);
                    },
                  ),
                  for (final cat in categories)
                    ChoiceChip(
                      label: Text(cat.name),
                      selected: _selectedCategoryId == cat.id,
                      onSelected: (_) {
                        setState(() => _selectedCategoryId = cat.id);
                        _markDirtyAndScheduleAutosave();
                        Navigator.pop(ctx);
                      },
                    ),
                ],
              ),
              const SizedBox(height: 16),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.auto_stories_outlined, color: tokens.primaryAccent),
                title: Text(
                  'Browse Guided Templates',
                  style: TextStyle(color: tokens.textPrimary, fontWeight: FontWeight.w600),
                ),
                trailing: Icon(Icons.chevron_right_rounded, color: tokens.textSecondary),
                onTap: () {
                  Navigator.pop(ctx);
                  context.push(RouteNames.templates);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openMoreOptionsSheet(
    SanctuaryThemeDefinition def,
    SanctuaryColorTokens tokens,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: tokens.surface,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (def.id == SanctuaryThemeId.typewriter)
              SwitchListTile(
                secondary: Icon(Icons.volume_up_outlined, color: tokens.primaryAccent),
                title: Text(
                  'Subtle Keystroke Sound',
                  style: TextStyle(color: tokens.textPrimary),
                ),
                value: _soundEnabled,
                onChanged: (v) {
                  setState(() => _soundEnabled = v);
                  _soundService.updatePreferences(soundEnabled: v);
                  Navigator.pop(ctx);
                },
              ),
            if (def.id == SanctuaryThemeId.jadeSerenity)
              ListTile(
                leading: Icon(Icons.brush_outlined, color: tokens.primaryAccent),
                title: Text(
                  'Writing Nib: ${_jadePenStyle.label}',
                  style: TextStyle(color: tokens.textPrimary),
                ),
                subtitle: Text(
                  'Tap to switch between Feather Quill and Bamboo Brush',
                  style: TextStyle(color: tokens.textSecondary),
                ),
                onTap: () {
                  setState(() {
                    _jadePenStyle = _jadePenStyle == JadePenStyle.featherQuill
                        ? JadePenStyle.bambooBrush
                        : JadePenStyle.featherQuill;
                  });
                  Navigator.pop(ctx);
                },
              ),
            ListTile(
              leading: Icon(Icons.format_textdirection_r_to_l_outlined, color: tokens.primaryAccent),
              title: Text(
                'Text Direction: ${_resolveTextDirection(context) == TextDirection.rtl ? "RTL (Urdu / Arabic)" : "LTR (English)"}',
                style: TextStyle(color: tokens.textPrimary),
              ),
              onTap: () {
                setState(() {
                  final current = _resolveTextDirection(context);
                  _manualDirection = current == TextDirection.rtl
                      ? TextDirection.ltr
                      : TextDirection.rtl;
                });
                Navigator.pop(ctx);
              },
            ),
            ListTile(
              leading: Icon(Icons.info_outline, color: tokens.textSecondary),
              title: Text(
                '${_bodyController.text.length} characters · ${_wordCount(_bodyController.text)} words',
                style: TextStyle(color: tokens.textSecondary),
              ),
            ),
            if (_entryId != null)
              ListTile(
                leading: const Icon(Icons.delete_outline, color: Colors.redAccent),
                title: const Text(
                  'Move Entry to Trash',
                  style: TextStyle(color: Colors.redAccent),
                ),
                onTap: () async {
                  Navigator.pop(ctx);
                  await _confirmDelete();
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDelete() async {
    final id = _entryId;
    if (id == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Move entry to Trash?'),
        content: const Text('You can restore it anytime from Recently Deleted.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await ref.read(diaryRepositoryProvider).delete(id);
    ref.invalidate(allEntriesProvider);
    ref.invalidate(todayEntriesProvider);
    if (mounted) context.safePop(RouteNames.today);
  }

  int _wordCount(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return 0;
    return trimmed.split(RegExp(r'\s+')).length;
  }

  /// Auto-detects Urdu/Arabic script so mixed/Urdu writing gets natural RTL
  /// alignment unless overridden manually.
  TextDirection _resolveTextDirection(BuildContext context) {
    if (_manualDirection != null) return _manualDirection!;
    final sample = _bodyController.text.trim().isNotEmpty
        ? _bodyController.text
        : _titleController.text;
    if (RegExp(r'[\u0600-\u06FF\u0750-\u077F\uFB50-\uFDFF\uFE70-\uFEFF]')
        .hasMatch(sample)) {
      return TextDirection.rtl;
    }
    return Directionality.of(context);
  }

  Mood? _matchMoodForKey(List<Mood> moods, String key) {
    for (final m in moods) {
      if (m.name.toLowerCase().contains(key)) return m;
    }
    return null;
  }

  String? _selectedMoodKey(List<Mood> moods) {
    if (_selectedMoodId == null) return null;
    final found = moods.where((m) => m.id == _selectedMoodId).firstOrNull;
    if (found == null) return null;
    final lower = found.name.toLowerCase();
    for (final item in _fiveMoods) {
      if (lower.contains(item.key)) return item.key;
    }
    return null;
  }

  TextStyle _titleStyle(SanctuaryThemeDefinition def, SanctuaryColorTokens tokens) {
    if (def.id == SanctuaryThemeId.typewriter) {
      return TextStyle(
        fontFamily: def.headingFontFamily ?? 'Courier',
        fontSize: 22,
        fontWeight: FontWeight.w700,
        color: tokens.textPrimary,
        letterSpacing: 0.3,
      );
    }
    return TextStyle(
      fontFamily: def.headingFontFamily ?? 'serif',
      fontSize: 24,
      fontWeight: FontWeight.w700,
      color: tokens.textPrimary,
    );
  }

  TextStyle _bodyStyle(SanctuaryThemeDefinition def, SanctuaryColorTokens tokens) {
    if (def.id == SanctuaryThemeId.typewriter) {
      return TextStyle(
        fontFamily: def.bodyFontFamily ?? 'Courier',
        fontSize: 15.5,
        height: 1.65,
        color: tokens.textPrimary,
        letterSpacing: 0.2,
      );
    }
    return TextStyle(
      fontFamily: def.bodyFontFamily,
      fontSize: 16,
      height: 1.68,
      color: tokens.textPrimary,
    );
  }

  /// Measures exact caret offset in local coordinates of the writing sheet for
  /// Jade Serenity's caret-replacing realistic pen. Returns `null` if positioning
  /// cannot be guaranteed (triggering automatic fallback to the native caret).
  Offset? _measureJadeCaretOffset({
    required TextStyle style,
    required TextDirection direction,
    required TextScaler textScaler,
    required double maxWidth,
  }) {
    final val = _bodyController.value;
    final sel = val.selection;
    if (!sel.isValid || !sel.isCollapsed || !_bodyFocusNode.hasFocus) {
      return null;
    }
    if (maxWidth <= 20) return null;
    try {
      final text = val.text;
      final clampedOffset = sel.baseOffset.clamp(0, text.length);
      final painter = TextPainter(
        text: TextSpan(text: text.isEmpty ? ' ' : text, style: style),
        textDirection: direction,
        textScaler: textScaler,
      )..layout(maxWidth: maxWidth);

      final offset = text.isEmpty
          ? Offset(direction == TextDirection.rtl ? maxWidth : 0.0, 0.0)
          : painter.getOffsetForCaret(
              TextPosition(offset: clampedOffset, affinity: sel.affinity),
              Rect.zero,
            );
      final caretHeight = painter.getFullHeightForCaret(
        TextPosition(offset: clampedOffset),
        Rect.zero,
      );
      final scrollOffset =
          _bodyScrollController.hasClients ? _bodyScrollController.offset : 0.0;
      final resolved = Offset(
        offset.dx,
        offset.dy + caretHeight * 0.78 - scrollOffset,
      );
      if (!resolved.dx.isFinite || !resolved.dy.isFinite) return null;
      return resolved;
    } catch (_) {
      return null;
    }
  }

  String? _editorCornerWatermark(SanctuaryThemeDefinition def) {
    return switch (def.id) {
      SanctuaryThemeId.typewriter =>
        'assets/themes/typewriter/decorations/black_typewriter.webp',
      SanctuaryThemeId.jadeSerenity =>
        'assets/themes/jade_serenity/decorations/lotus_flower.webp',
      SanctuaryThemeId.etherealGlass =>
        'assets/themes/ethereal_glass/decorations/glass_lotus.webp',
      _ => def.assets.cornerDecoration,
    };
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(lookupSeedingProvider);

    final activeId = _resolvedThemeId();
    final myWorld = ref.watch(myWorldConfigProvider);
    final def = SanctuaryThemeRegistry.resolve(activeId, myWorld: myWorld);
    final atmosphere = ref.watch(sanctuaryAtmosphereProvider);
    final custom = ref.watch(appCustomizationsProvider);
    final isNight = atmosphere.resolveIsNight(
      Theme.of(context).brightness,
      DateTime.now(),
    );
    final tokens = def.tokensFor(isNight);
    final moods = ref.watch(displayMoodsProvider).value ?? const <Mood>[];
    final categories =
        ref.watch(displayCategoriesProvider).value ?? const <Category>[];

    final reducedMotion =
        MediaQuery.disableAnimationsOf(context) || custom.effectiveLiteMode;
    final reduceBlur = custom.reduceDynamicBlur || custom.effectiveLiteMode;

    final bodyStyle = _bodyStyle(def, tokens);
    final textDir = _resolveTextDirection(context);
    final isJade = def.id == SanctuaryThemeId.jadeSerenity;
    final isStorybook = def.id == SanctuaryThemeId.storybook;
    final isTypewriter = def.id == SanctuaryThemeId.typewriter;

    // Header bar styling matching each approved reference panel
    final Color topBarBg;
    final Color topBarFg;
    final Color saveBtnBg;
    final Color saveBtnFg;

    switch (def.id) {
      case SanctuaryThemeId.storybook:
        topBarBg = isNight ? const Color(0xFF1F1C19) : const Color(0xFF2F2A26);
        topBarFg = const Color(0xFFFDF5E6);
        saveBtnBg = const Color(0xFFF4E2BE);
        saveBtnFg = const Color(0xFF2B221A);
      case SanctuaryThemeId.typewriter:
        topBarBg = const Color(0xFF221D17);
        topBarFg = const Color(0xFFF4E8CF);
        saveBtnBg = const Color(0xFFE0BC7A);
        saveBtnFg = const Color(0xFF1E1812);
      case SanctuaryThemeId.etherealGlass:
        topBarBg = isNight
            ? const Color(0xFF1B1938).withValues(alpha: 0.90)
            : const Color(0xFF5D538E).withValues(alpha: 0.84);
        topBarFg = Colors.white;
        saveBtnBg = const Color(0xFF8B5CF6);
        saveBtnFg = Colors.white;
      case SanctuaryThemeId.jadeSerenity:
        topBarBg = isNight ? const Color(0xFF12211C) : const Color(0xFFF1F5EE);
        topBarFg = tokens.textPrimary;
        saveBtnBg = const Color(0xFF2E6857);
        saveBtnFg = Colors.white;
      case SanctuaryThemeId.myWorld:
        topBarBg = tokens.background;
        topBarFg = tokens.textPrimary;
        saveBtnBg = tokens.primaryAccent;
        saveBtnFg = Colors.white;
      case SanctuaryThemeId.classic:
        topBarBg = tokens.surface;
        topBarFg = tokens.textPrimary;
        saveBtnBg = tokens.primaryAccent;
        saveBtnFg = Colors.white;
    }

    final screenBg = def.id == SanctuaryThemeId.typewriter
        ? (isNight ? const Color(0xFF1C1814) : const Color(0xFFF4E8CF))
        : tokens.background;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_dirty) {
          unawaited(_persistEntry(showFeedback: false, popAfter: true));
        } else {
          context.safePop(RouteNames.today);
        }
      },
      child: Scaffold(
        key: ValueKey('sanctuary_editor_${def.id.name}'),
        backgroundColor: screenBg,
        resizeToAvoidBottomInset: true,
        body: Stack(
          children: [
            // Ambient background texture / twilight backdrop
            if (tokens.isGlass)
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: isNight
                            ? const [Color(0xFF14132C), Color(0xFF221D42), Color(0xFF111226)]
                            : const [Color(0xFF7D74B2), Color(0xFFD5D4F0), Color(0xFFF1EFF9)],
                      ),
                    ),
                  ),
                ),
              )
            else
              Positioned.fill(
                child: IgnorePointer(
                  child: Opacity(
                    opacity: isNight ? 0.08 : 0.22,
                    child: Image.asset(
                      def.assets.paperFor(isNight),
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                    ),
                  ),
                ),
              ),

            Column(
              children: [
                // ── Safe-bounded Top App Bar (T4 overflow-proof) ──
                Container(
                  color: topBarBg,
                  child: SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 6,
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 44,
                            height: 44,
                            child: IconButton(
                              key: const Key('editor_back_button'),
                              tooltip: 'Back',
                              padding: EdgeInsets.zero,
                              onPressed: _saving
                                  ? null
                                  : () {
                                      if (_dirty) {
                                        unawaited(
                                          _persistEntry(
                                            showFeedback: false,
                                            popAfter: true,
                                          ),
                                        );
                                      } else {
                                        context.safePop(RouteNames.today);
                                      }
                                    },
                              icon: Icon(
                                def.id == SanctuaryThemeId.storybook
                                    ? Icons.close_rounded
                                    : Icons.arrow_back_rounded,
                                color: topBarFg,
                                size: 22,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              _entryId == null ? 'New Entry' : 'Edit Entry',
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: def.headingFontFamily ?? 'serif',
                                fontSize: 19,
                                fontWeight: FontWeight.w700,
                                color: topBarFg,
                              ),
                            ),
                          ),
                          ConstrainedBox(
                            constraints: const BoxConstraints(
                              minWidth: 64,
                              minHeight: 36,
                            ),
                            child: FilledButton(
                              key: const Key('editor_save_button'),
                              style: FilledButton.styleFrom(
                                backgroundColor: saveBtnBg,
                                foregroundColor: saveBtnFg,
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(18),
                                ),
                              ),
                              onPressed: _saving
                                  ? null
                                  : () => _persistEntry(
                                        showFeedback: true,
                                        popAfter: true,
                                      ),
                              child: _saving
                                  ? SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: saveBtnFg,
                                      ),
                                    )
                                  : const Text(
                                      'Save',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(fontWeight: FontWeight.w800),
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // ── Main Scrollable Writing Paper (reclaims 100% keyboard space) ──
                Expanded(
                  child: _loading
                      ? const Center(child: CircularProgressIndicator())
                      : _error != null
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Text(
                                  _error!,
                                  style: TextStyle(color: tokens.textPrimary),
                                ),
                              ),
                            )
                          : SafeArea(
                              top: false,
                              bottom: false,
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                                child: _buildWritingSurfaceCard(
                                  def: def,
                                  tokens: tokens,
                                  isNight: isNight,
                                  reduceBlur: reduceBlur,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      // Date Selector + Optional Jade Nib chip
                                      Row(
                                        children: [
                                          Flexible(
                                            child: InkWell(
                                              key: const Key('editor_date_picker'),
                                              onTap: _pickDate,
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 10,
                                                  vertical: 6,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: tokens.surfaceSecondary
                                                      .withValues(
                                                    alpha: tokens.isGlass ? 0.55 : 0.85,
                                                  ),
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                  border: Border.all(
                                                    color: tokens.border
                                                        .withValues(alpha: 0.7),
                                                  ),
                                                ),
                                                child: Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    Icon(
                                                      Icons.calendar_today_outlined,
                                                      size: 14,
                                                      color: tokens.primaryAccent,
                                                    ),
                                                    const SizedBox(width: 6),
                                                    Flexible(
                                                      child: Text(
                                                        DiaryDateFormat.shortDate(
                                                          _entryDate,
                                                        ),
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: TextStyle(
                                                          fontSize: 12.5,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                          color:
                                                              tokens.textPrimary,
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 4),
                                                    Icon(
                                                      Icons.keyboard_arrow_down_rounded,
                                                      size: 16,
                                                      color:
                                                          tokens.textSecondary,
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                          const Spacer(),
                                          // Compact Rich-Text Toggle ("Aa") exposing Classic's full formatting
                                          // without obscuring the 5 shown attachment tools
                                          InkWell(
                                            key: const Key('editor_rich_text_toggle'),
                                            borderRadius: BorderRadius.circular(12),
                                            onTap: () {
                                              AppHaptics.selection();
                                              setState(() => _showRichTextBar = !_showRichTextBar);
                                            },
                                            child: Container(
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 4,
                                              ),
                                              decoration: BoxDecoration(
                                                borderRadius: BorderRadius.circular(12),
                                                color: _showRichTextBar
                                                    ? tokens.primaryAccent.withValues(alpha: 0.16)
                                                    : Colors.transparent,
                                                border: Border.all(
                                                  color: _showRichTextBar
                                                      ? tokens.primaryAccent
                                                      : tokens.border.withValues(alpha: 0.55),
                                                ),
                                              ),
                                              child: Text(
                                                'Aa',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w800,
                                                  color: _showRichTextBar
                                                      ? tokens.primaryAccent
                                                      : tokens.textPrimary,
                                                ),
                                              ),
                                            ),
                                          ),
                                          if (isJade) ...[
                                            const SizedBox(width: 6),
                                            InkWell(
                                              key: const Key('jade_nib_toggle'),
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              onTap: () {
                                                setState(() {
                                                  _jadePenStyle = _jadePenStyle ==
                                                          JadePenStyle.featherQuill
                                                      ? JadePenStyle.bambooBrush
                                                      : JadePenStyle.featherQuill;
                                                });
                                              },
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 6,
                                                  vertical: 4,
                                                ),
                                                child: Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    Icon(
                                                      _jadePenStyle ==
                                                              JadePenStyle.featherQuill
                                                          ? Icons.history_edu_rounded
                                                          : Icons.brush_rounded,
                                                      size: 15,
                                                      color: tokens.primaryAccent,
                                                    ),
                                                    const SizedBox(width: 3),
                                                    Text(
                                                      _jadePenStyle ==
                                                              JadePenStyle.featherQuill
                                                          ? 'Quill'
                                                          : 'Brush',
                                                      style: TextStyle(
                                                        fontSize: 11.5,
                                                        fontWeight: FontWeight.w600,
                                                        color: tokens.primaryAccent,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                      const SizedBox(height: 8),

                                      // Working Title Field — transparent seamless warm paper (ZERO gray box!)
                                      TextField(
                                        key: const Key('sanctuary_title_input'),
                                        controller: _titleController,
                                        focusNode: _titleFocusNode,
                                        textDirection: textDir,
                                        textInputAction: TextInputAction.next,
                                        onSubmitted: (_) => _ensureKeyboardOpen(),
                                        onChanged: (_) =>
                                            _markDirtyAndScheduleAutosave(),
                                        style: _titleStyle(def, tokens),
                                        decoration: InputDecoration(
                                          filled: false,
                                          fillColor: Colors.transparent,
                                          hintText: 'Title',
                                          hintStyle: _titleStyle(def, tokens)
                                              .copyWith(
                                            color: tokens.textSecondary
                                                .withValues(alpha: 0.55),
                                          ),
                                          border: InputBorder.none,
                                          enabledBorder: InputBorder.none,
                                          focusedBorder: InputBorder.none,
                                          isDense: true,
                                          contentPadding:
                                              const EdgeInsets.symmetric(
                                            vertical: 4,
                                          ),
                                        ),
                                      ),
                                      Divider(
                                        height: 12,
                                        color:
                                            tokens.border.withValues(alpha: 0.5),
                                      ),

                                      // 5 Theme-Matched Mood Buttons (fits all 5 evenly down to 320px; scrolls at >1.25x text scale)
                                      Builder(
                                        builder: (context) {
                                          final scale = MediaQuery.textScalerOf(context).scale(1.0);
                                          Widget buildMoodChip(int idx) {
                                            final item = _fiveMoods[idx];
                                            final matchedMood = _matchMoodForKey(
                                              moods,
                                              item.key,
                                            );
                                            final selected =
                                                _selectedMoodKey(moods) == item.key;
                                            return InkWell(
                                              key: ValueKey('editor_mood_${item.key}'),
                                              borderRadius: BorderRadius.circular(14),
                                              onTap: () {
                                                AppHaptics.selection();
                                                setState(() {
                                                  if (selected) {
                                                    _selectedMoodId = null;
                                                  } else if (matchedMood != null) {
                                                    _selectedMoodId = matchedMood.id;
                                                  }
                                                });
                                                _markDirtyAndScheduleAutosave();
                                              },
                                              child: AnimatedContainer(
                                                duration: const Duration(milliseconds: 160),
                                                padding: const EdgeInsets.symmetric(
                                                  horizontal: 4,
                                                  vertical: 4,
                                                ),
                                                decoration: BoxDecoration(
                                                  borderRadius: BorderRadius.circular(14),
                                                  color: selected
                                                      ? tokens.primaryAccent
                                                          .withValues(alpha: 0.16)
                                                      : Colors.transparent,
                                                  border: Border.all(
                                                    color: selected
                                                        ? tokens.primaryAccent
                                                        : Colors.transparent,
                                                    width: 1.3,
                                                  ),
                                                ),
                                                child: Column(
                                                  mainAxisSize: MainAxisSize.min,
                                                  mainAxisAlignment:
                                                      MainAxisAlignment.center,
                                                  children: [
                                                    Image.asset(
                                                      def.assets.moodAssetFor(item.key),
                                                      width: 28,
                                                      height: 28,
                                                      errorBuilder: (_, __, ___) => Icon(
                                                        Icons.mood_rounded,
                                                        size: 24,
                                                        color: tokens.primaryAccent,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 2),
                                                    Text(
                                                      item.label,
                                                      maxLines: 1,
                                                      overflow: TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        fontSize: 10.5,
                                                        fontWeight: selected
                                                            ? FontWeight.w700
                                                            : FontWeight.w500,
                                                        color: selected
                                                            ? tokens.primaryAccent
                                                            : tokens.textSecondary,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            );
                                          }

                                          Widget buildMoreMoodsChip() {
                                            final customSelected = _selectedMoodId != null &&
                                                _selectedMoodKey(moods) == null;
                                            return InkWell(
                                              key: const Key('editor_more_moods_button'),
                                              borderRadius: BorderRadius.circular(14),
                                              onTap: () => _openAllMoodsSheet(moods, def, tokens),
                                              child: Container(
                                                padding: const EdgeInsets.symmetric(
                                                  horizontal: 6,
                                                  vertical: 4,
                                                ),
                                                decoration: BoxDecoration(
                                                  borderRadius: BorderRadius.circular(14),
                                                  color: customSelected
                                                      ? tokens.primaryAccent.withValues(alpha: 0.16)
                                                      : Colors.transparent,
                                                  border: Border.all(
                                                    color: customSelected
                                                        ? tokens.primaryAccent
                                                        : Colors.transparent,
                                                  ),
                                                ),
                                                child: Column(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    Container(
                                                      width: 28,
                                                      height: 28,
                                                      decoration: BoxDecoration(
                                                        shape: BoxShape.circle,
                                                        color: tokens.surfaceSecondary,
                                                        border: Border.all(
                                                          color: tokens.border.withValues(alpha: 0.7),
                                                        ),
                                                      ),
                                                      child: Icon(
                                                        Icons.add_rounded,
                                                        size: 16,
                                                        color: tokens.textPrimary,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 2),
                                                    Text(
                                                      'More',
                                                      maxLines: 1,
                                                      overflow: TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        fontSize: 10,
                                                        fontWeight: customSelected
                                                            ? FontWeight.w700
                                                            : FontWeight.w500,
                                                        color: customSelected
                                                            ? tokens.primaryAccent
                                                            : tokens.textSecondary,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            );
                                          }

                                          if (scale <= 1.25) {
                                            return Row(
                                              children: [
                                                for (var idx = 0; idx < _fiveMoods.length; idx++)
                                                  Expanded(child: buildMoodChip(idx)),
                                                if (moods.length > _fiveMoods.length)
                                                  SizedBox(
                                                    width: 44,
                                                    child: buildMoreMoodsChip(),
                                                  ),
                                              ],
                                            );
                                          }
                                          return SingleChildScrollView(
                                            scrollDirection: Axis.horizontal,
                                            child: Row(
                                              children: [
                                                for (var idx = 0; idx < _fiveMoods.length; idx++) ...[
                                                  if (idx > 0) const SizedBox(width: 10),
                                                  buildMoodChip(idx),
                                                ],
                                                if (moods.length > _fiveMoods.length) ...[
                                                  const SizedBox(width: 10),
                                                  buildMoreMoodsChip(),
                                                ],
                                              ],
                                            ),
                                          );
                                        },
                                      ),
                                      const SizedBox(height: 6),

                                      // Real Native Editable Body Area (+ corner theme watermark + Jade pen)
                                      Expanded(
                                        child: LayoutBuilder(
                                          builder: (context, constraints) {
                                            _editorTextWidth = math.max(
                                              120.0,
                                              constraints.maxWidth - 8.0,
                                            );
                                            final textScaler =
                                                MediaQuery.textScalerOf(context);
                                            return ValueListenableBuilder<
                                                TextEditingValue>(
                                              valueListenable: _bodyController,
                                              builder: (context, val, _) {
                                                final needsCaretMeasure = isJade ||
                                                    isStorybook ||
                                                    isTypewriter;
                                                final measuredCaret = needsCaretMeasure
                                                    ? _measureJadeCaretOffset(
                                                        style: bodyStyle,
                                                        direction: textDir,
                                                        textScaler: textScaler,
                                                        maxWidth:
                                                            _editorTextWidth,
                                                      )
                                                    : null;
                                                final showJadePen = isJade &&
                                                    measuredCaret != null &&
                                                    val.selection.isValid &&
                                                    val.selection.isCollapsed;
                                                final showStorybookQuill = isStorybook &&
                                                    measuredCaret != null &&
                                                    val.selection.isValid &&
                                                    val.selection.isCollapsed &&
                                                    _bodyFocusNode.hasFocus;
                                                final hideNativeCaret =
                                                    showJadePen || showStorybookQuill;

                                                return Stack(
                                                  clipBehavior: Clip.none,
                                                  children: [
                                                    // Subtle continuous warm paper ruled lines behind body text
                                                    if (isStorybook || isTypewriter)
                                                      Positioned.fill(
                                                        child: IgnorePointer(
                                                          child: CustomPaint(
                                                            painter: _SubtlePaperLinesPainter(
                                                              lineHeight: (bodyStyle.fontSize ?? 15.5) *
                                                                  (bodyStyle.height ?? 1.65),
                                                              lineColor: tokens.border.withValues(
                                                                alpha: isNight ? 0.14 : 0.24,
                                                              ),
                                                            ),
                                                          ),
                                                        ),
                                                      ),

                                                    // Corner watermark BEHIND editable text matching reference board
                                                    // (Typewriter -> vintage typewriter, Jade -> lotus flower, Ethereal -> glass lotus)
                                                    if (_editorCornerWatermark(def) != null)
                                                      Positioned(
                                                        right: 0,
                                                        bottom: 0,
                                                        child: IgnorePointer(
                                                          child: Opacity(
                                                            opacity: isNight
                                                                ? 0.16
                                                                : 0.28,
                                                            child: Image.asset(
                                                              _editorCornerWatermark(def)!,
                                                              width: 104,
                                                              height: 104,
                                                              fit: BoxFit.contain,
                                                              errorBuilder: (
                                                                _,
                                                                __,
                                                                ___,
                                                              ) =>
                                                                  const SizedBox
                                                                      .shrink(),
                                                            ),
                                                          ),
                                                        ),
                                                      ),

                                                    // Full-area pointer tap catcher so EVERY tap on editable body reopens
                                                    // soft keyboard (even rapid taps / when FocusNode retained focus — T1)
                                                    Positioned.fill(
                                                      child: Listener(
                                                        behavior: HitTestBehavior.translucent,
                                                        onPointerDown: (e) =>
                                                            _bodyPointerDownPos = e.position,
                                                        onPointerUp: (e) {
                                                          final start = _bodyPointerDownPos;
                                                          _bodyPointerDownPos = null;
                                                          if (start != null &&
                                                              (e.position - start).distance < 12.0) {
                                                            _ensureKeyboardOpen();
                                                          }
                                                        },
                                                        child:
                                                            SingleChildScrollView(
                                                          controller:
                                                              _bodyScrollController,
                                                          keyboardDismissBehavior:
                                                              ScrollViewKeyboardDismissBehavior
                                                                  .manual,
                                                          child: Column(
                                                            crossAxisAlignment:
                                                                CrossAxisAlignment
                                                                    .stretch,
                                                            children: [
                                                              TextField(
                                                                key: const Key(
                                                                  'sanctuary_body_input',
                                                                ),
                                                                controller:
                                                                    _bodyController,
                                                                focusNode:
                                                                    _bodyFocusNode,
                                                                onTap:
                                                                    _ensureKeyboardOpen,
                                                                maxLines: null,
                                                                minLines: 8,
                                                                keyboardType:
                                                                    TextInputType
                                                                        .multiline,
                                                                textInputAction:
                                                                    TextInputAction
                                                                        .newline,
                                                                textDirection:
                                                                    textDir,
                                                                enableInteractiveSelection:
                                                                    true,
                                                                showCursor:
                                                                    !hideNativeCaret,
                                                                cursorColor:
                                                                    tokens
                                                                        .primaryAccent,
                                                                style: bodyStyle,
                                                                decoration:
                                                                    InputDecoration(
                                                                  filled: false,
                                                                  fillColor:
                                                                      Colors.transparent,
                                                                  hintText:
                                                                      'Dear Diary...\nWrite what\'s on your mind...',
                                                                  hintStyle:
                                                                      bodyStyle
                                                                          .copyWith(
                                                                    color: tokens
                                                                        .textSecondary
                                                                        .withValues(
                                                                      alpha: 0.55,
                                                                    ),
                                                                  ),
                                                                  border:
                                                                      InputBorder
                                                                          .none,
                                                                  enabledBorder:
                                                                      InputBorder
                                                                          .none,
                                                                  focusedBorder:
                                                                      InputBorder
                                                                          .none,
                                                                  isCollapsed:
                                                                      true,
                                                                  contentPadding:
                                                                      const EdgeInsets
                                                                          .fromLTRB(
                                                                    4,
                                                                    4,
                                                                    4,
                                                                    48,
                                                                  ),
                                                                ),
                                                              ),
                                                              if (_attachedMedia
                                                                  .isNotEmpty)
                                                                _AttachedMediaStrip(
                                                                  media:
                                                                      _attachedMedia,
                                                                  tokens: tokens,
                                                                  isTypewriter:
                                                                      isTypewriter,
                                                                  onRemove: (m) {
                                                                    setState(() {
                                                                      _attachedMedia
                                                                          .remove(
                                                                        m,
                                                                      );
                                                                    });
                                                                    _markDirtyAndScheduleAutosave();
                                                                  },
                                                                ),
                                                            ],
                                                          ),
                                                        ),
                                                      ),
                                                    ),

                                                    // Jade Serenity grapheme-aware synchronized writing reveal + pen
                                                    // AND Storybook Feather Quill overlay (both IgnorePointer, hide on selection)
                                                    if (showJadePen || showStorybookQuill)
                                                      Positioned.fill(
                                                        child: IgnorePointer(
                                                          child: AnimatedBuilder(
                                                            animation:
                                                                Listenable.merge(
                                                              [
                                                                _penStrokeController,
                                                                _penRestController,
                                                              ],
                                                            ),
                                                            builder: (_, __) {
                                                              return CustomPaint(
                                                                key: Key(
                                                                  showJadePen
                                                                      ? 'jade_caret_pen'
                                                                      : 'storybook_quill_pen',
                                                                ),
                                                                painter:
                                                                    _JadeCaretPenPainter(
                                                                  nibOffset: Offset(
                                                                    measuredCaret.dx + 4,
                                                                    measuredCaret.dy + 4,
                                                                  ),
                                                                  style: showStorybookQuill
                                                                      ? JadePenStyle.featherQuill
                                                                      : _jadePenStyle,
                                                                  isRtl: textDir ==
                                                                      TextDirection
                                                                          .rtl,
                                                                  strokeProgress:
                                                                      reducedMotion
                                                                          ? 0.0
                                                                          : _penStrokeController
                                                                              .value,
                                                                  restPhase:
                                                                      reducedMotion
                                                                          ? 0.0
                                                                          : _penRestController
                                                                              .value,
                                                                  isTyping:
                                                                      !reducedMotion &&
                                                                          _penTypingActive,
                                                                  speedNorm:
                                                                      _typingSpeedNorm,
                                                                  accentColor: showStorybookQuill
                                                                      ? const Color(0xFFD4AF37)
                                                                      : tokens.primaryAccent,
                                                                  isDark: isNight,
                                                                  showInkSweep: showJadePen &&
                                                                      !reducedMotion &&
                                                                      _jadeRevealActive &&
                                                                      _jadeRevealEnd > _jadeRevealStart,
                                                                ),
                                                              );
                                                            },
                                                          ),
                                                        ),
                                                      ),

                                                    // Typewriter genuine mechanical carriage rail synced to REAL caret X
                                                    // (ZERO drifting cursor; hidden/static in Lite or reduced motion)
                                                    if (isTypewriter && !reducedMotion)
                                                      Positioned(
                                                        left: 0,
                                                        right: 0,
                                                        bottom: 0,
                                                        height: 44,
                                                        child: IgnorePointer(
                                                          child: AnimatedBuilder(
                                                            animation: Listenable.merge([
                                                              _typewriterStrikeController,
                                                              _typewriterReturnLedController,
                                                            ]),
                                                            builder: (_, __) {
                                                              final caretX =
                                                                  (measuredCaret?.dx ?? 24.0)
                                                                      .clamp(12.0, _editorTextWidth);
                                                              final strikeWave = math.sin(
                                                                _typewriterStrikeController.value * math.pi,
                                                              );
                                                              return Opacity(
                                                                opacity: 0.88,
                                                                child: CarriageRailAssembly(
                                                                  key: const Key('typewriter_carriage_rail'),
                                                                  railY: 22,
                                                                  cursorX: caretX,
                                                                  strikeProgress: strikeWave,
                                                                  lightIntensity: 0.72,
                                                                  isTypingActive: _penTypingActive,
                                                                  keyPulse: strikeWave,
                                                                  isMarginWarning: caretX > _editorTextWidth - 28,
                                                                  returnLedGlow: 1.0 - _typewriterReturnLedController.value,
                                                                ),
                                                              );
                                                            },
                                                          ),
                                                        ),
                                                      ),
                                                  ],
                                                );
                                              },
                                            );
                                          },
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                ),

                // ── Optional Collapsible Rich-Text Formatting Bar (NEVER obscures 5 attachment tools) ──
                if (_showRichTextBar)
                  _RichTextFormatBar(
                    tokens: tokens,
                    onBold: () => _applyInlineFormat('**', '**'),
                    onItalic: () => _applyInlineFormat('*', '*'),
                    onUnderline: () => _applyInlineFormat('__', '__'),
                    onStrike: () => _applyInlineFormat('~~', '~~'),
                    onHeading: () => _applyLineFormat('# '),
                    onBullet: () => _applyLineFormat('• '),
                    onNumbered: () => _applyLineFormat('1. '),
                    onQuote: () => _applyLineFormat('> '),
                    onDivider: () => _applyLineFormat('---', standaloneBlock: true),
                  ),

                // ── Safe-bounded 5-Tool Bottom Bar (Exact Order, T4 overflow-proof) ──
                _EditorBottomToolBar(
                  def: def,
                  tokens: tokens,
                  isNight: isNight,
                  reduceBlur: reduceBlur,
                  onGallery: () => _pickPhoto(ImageSource.gallery),
                  onCamera: () => _pickPhoto(ImageSource.camera),
                  onMic: _recordVoiceNote,
                  onTag: () => _openCategoryAndTemplateSheet(
                    categories,
                    def,
                    tokens,
                  ),
                  onMore: () => _openMoreOptionsSheet(def, tokens),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWritingSurfaceCard({
    required SanctuaryThemeDefinition def,
    required SanctuaryColorTokens tokens,
    required bool isNight,
    required bool reduceBlur,
    required Widget child,
  }) {
    final decorated = Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: tokens.isGlass
            ? (reduceBlur
                ? tokens.surface.withValues(alpha: 0.94)
                : tokens.surface.withValues(alpha: isNight ? 0.62 : 0.72))
            : tokens.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: tokens.border.withValues(alpha: tokens.isGlass ? 0.85 : 0.75),
          width: 1.1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isNight ? 0.28 : 0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );

    if (!tokens.isGlass || reduceBlur) return decorated;
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: decorated,
      ),
    );
  }
}

/// 5 functional tools in the exact board order: Gallery, Camera, Mic, Tag, More.
/// Equal-width flexible slots guarantee the two left-corner buttons NEVER overflow
/// on 320px narrow screens, 2.0x text scales, RTL layouts, or keyboard open/closed.
class _EditorBottomToolBar extends StatelessWidget {
  const _EditorBottomToolBar({
    required this.def,
    required this.tokens,
    required this.isNight,
    required this.reduceBlur,
    required this.onGallery,
    required this.onCamera,
    required this.onMic,
    required this.onTag,
    required this.onMore,
  });

  final SanctuaryThemeDefinition def;
  final SanctuaryColorTokens tokens;
  final bool isNight;
  final bool reduceBlur;
  final VoidCallback onGallery;
  final VoidCallback onCamera;
  final VoidCallback onMic;
  final VoidCallback onTag;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final bar = Container(
      decoration: BoxDecoration(
        color: tokens.isGlass
            ? (reduceBlur
                ? tokens.dockStart.withValues(alpha: 0.95)
                : tokens.dockStart.withValues(alpha: 0.80))
            : tokens.dockStart,
        border: Border(
          top: BorderSide(
            color: tokens.border.withValues(alpha: 0.65),
            width: 1,
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(
            children: [
              _ToolCircleButton(
                key: const Key('editor_tool_gallery'),
                icon: Icons.photo_outlined,
                tooltip: 'Add Photo',
                tokens: tokens,
                onTap: onGallery,
              ),
              _ToolCircleButton(
                key: const Key('editor_tool_camera'),
                icon: Icons.camera_alt_outlined,
                tooltip: 'Take Photo',
                tokens: tokens,
                onTap: onCamera,
              ),
              _ToolCircleButton(
                key: const Key('editor_tool_mic'),
                icon: Icons.mic_none_rounded,
                tooltip: 'Record Voice Note',
                tokens: tokens,
                onTap: onMic,
              ),
              _ToolCircleButton(
                key: const Key('editor_tool_tag'),
                icon: Icons.local_offer_outlined,
                tooltip: 'Category & Templates',
                tokens: tokens,
                onTap: onTag,
              ),
              _ToolCircleButton(
                key: const Key('editor_tool_more'),
                icon: Icons.more_horiz_rounded,
                tooltip: 'More Options',
                tokens: tokens,
                onTap: onMore,
              ),
            ],
          ),
        ),
      ),
    );

    if (!tokens.isGlass || reduceBlur) return bar;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: bar,
      ),
    );
  }
}

class _ToolCircleButton extends StatelessWidget {
  const _ToolCircleButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.tokens,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final SanctuaryColorTokens tokens;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Center(
        child: Tooltip(
          message: tooltip,
          child: Semantics(
            button: true,
            label: tooltip,
            child: InkWell(
              onTap: onTap,
              customBorder: const CircleBorder(),
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: tokens.surfaceSecondary.withValues(alpha: 0.92),
                  border: Border.all(
                    color: tokens.border.withValues(alpha: 0.8),
                    width: 1,
                  ),
                ),
                child: Icon(icon, size: 20, color: tokens.textPrimary),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AttachedMediaStrip extends ConsumerWidget {
  const _AttachedMediaStrip({
    required this.media,
    required this.tokens,
    required this.isTypewriter,
    required this.onRemove,
  });

  final List<DiaryMedia> media;
  final SanctuaryColorTokens tokens;
  final bool isTypewriter;
  final ValueChanged<DiaryMedia> onRemove;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 8),
      child: Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final item in media)
            item.isAudio
                ? Chip(
                    avatar: Icon(Icons.graphic_eq_rounded,
                        size: 16, color: tokens.primaryAccent),
                    label: Text(
                      'Voice note (${item.durationSeconds ?? 0}s)',
                      style: TextStyle(fontSize: 12, color: tokens.textPrimary),
                    ),
                    onDeleted: () => onRemove(item),
                  )
                : _PhotoAttachmentTile(
                    media: item,
                    tokens: tokens,
                    isTypewriter: isTypewriter,
                    onRemove: () => onRemove(item),
                  ),
        ],
      ),
    );
  }
}

class _PhotoAttachmentTile extends ConsumerWidget {
  const _PhotoAttachmentTile({
    required this.media,
    required this.tokens,
    required this.isTypewriter,
    required this.onRemove,
  });

  final DiaryMedia media;
  final SanctuaryColorTokens tokens;
  final bool isTypewriter;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fileAsync = ref.watch(mediaOriginalFileProvider(media.id));
    final file = fileAsync.value;
    Widget card = Container(
      width: 108,
      height: 108,
      padding: isTypewriter ? const EdgeInsets.fromLTRB(5, 5, 5, 14) : EdgeInsets.zero,
      decoration: BoxDecoration(
        color: isTypewriter ? const Color(0xFFFAF5E8) : tokens.surfaceSecondary,
        borderRadius: BorderRadius.circular(isTypewriter ? 4 : 12),
        border: Border.all(color: tokens.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.14),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(isTypewriter ? 2 : 11),
            child: file != null && file.existsSync()
                ? Image.file(file, fit: BoxFit.cover)
                : Center(
                    child: Icon(Icons.image_outlined, color: tokens.textSecondary),
                  ),
          ),
          Positioned(
            top: 2,
            right: 2,
            child: InkWell(
              onTap: onRemove,
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.black54,
                ),
                child: const Icon(Icons.close, size: 14, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
    if (isTypewriter) {
      card = Transform.rotate(angle: -0.03, child: card);
    }
    return card;
  }
}

/// Realistic articulated Feather Quill / Bamboo Brush pen anchored directly to
/// the exact text caret insertion point for Jade Serenity.
class _JadeCaretPenPainter extends CustomPainter {
  const _JadeCaretPenPainter({
    required this.nibOffset,
    required this.style,
    required this.isRtl,
    required this.strokeProgress,
    required this.restPhase,
    required this.isTyping,
    required this.speedNorm,
    required this.accentColor,
    required this.isDark,
    this.showInkSweep = false,
  });

  final Offset nibOffset;
  final JadePenStyle style;
  final bool isRtl;
  final double strokeProgress;
  final double restPhase;
  final bool isTyping;
  final double speedNorm;
  final Color accentColor;
  final bool isDark;
  final bool showInkSweep;

  @override
  void paint(Canvas canvas, Size size) {
    if (nibOffset.dy < -12 || nibOffset.dy > size.height + 24) return;

    final strokeWave = math.sin(strokeProgress * math.pi);
    final liftY = isTyping ? -2.2 * strokeWave : -1.4 * math.sin(restPhase * math.pi);
    final microX = isTyping ? (isRtl ? -1.8 : 1.8) * strokeWave : 0.0;
    final tilt = (isRtl ? -0.46 : 0.46) +
        (isTyping ? (isRtl ? 0.09 : -0.09) * strokeWave * (0.6 + 0.4 * speedNorm) : 0.03 * (restPhase - 0.5));

    // Synchronized grapheme writing reveal shimmer right behind the Jade nib
    if (showInkSweep) {
      final trailDir = isRtl ? 1.0 : -1.0;
      final sweepLen = 14.0 * strokeWave;
      canvas.drawLine(
        Offset(nibOffset.dx + trailDir * sweepLen, nibOffset.dy),
        nibOffset,
        Paint()
          ..color = accentColor.withValues(alpha: 0.36 * strokeWave)
          ..strokeWidth = 3.2
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5),
      );
    }

    canvas.save();
    canvas.translate(nibOffset.dx + microX, nibOffset.dy + liftY);

    // Subtle sumi ink dot at exact insertion tip
    canvas.drawCircle(
      Offset.zero,
      isTyping ? 2.4 : 1.8,
      Paint()
        ..color = (isDark ? const Color(0xFF9DE2C7) : const Color(0xFF1F362D))
            .withValues(alpha: isTyping ? 0.85 : 0.65),
    );

    canvas.rotate(tilt);

    if (style == JadePenStyle.bambooBrush) {
      // Tapered ink-dipped bristle tip
      final bristle = Path()
        ..moveTo(0, 0)
        ..quadraticBezierTo(-3.2, -9, -2.5, -16)
        ..lineTo(2.5, -16)
        ..quadraticBezierTo(3.2, -9, 0, 0)
        ..close();
      canvas.drawPath(
        bristle,
        Paint()..color = isDark ? const Color(0xFF10201A) : const Color(0xFF1D2B24),
      );
      // Brass ferrule
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-3.0, -22, 6.0, 6.5),
          const Radius.circular(1.5),
        ),
        Paint()..color = const Color(0xFFD4AF37),
      );
      // Bamboo shaft with nodes
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-2.6, -64, 5.2, 42),
          const Radius.circular(2.5),
        ),
        Paint()
          ..shader = const LinearGradient(
            colors: [Color(0xFF83A98F), Color(0xFF4F7D63), Color(0xFF2E5744)],
          ).createShader(const Rect.fromLTWH(-2.6, -64, 5.2, 42)),
      );
      canvas.drawLine(
        const Offset(-3.0, -40),
        const Offset(3.0, -40),
        Paint()
          ..color = const Color(0xFF214232)
          ..strokeWidth = 1.4,
      );
    } else {
      // Metal fountain/quill nib
      final nib = Path()
        ..moveTo(0, 0)
        ..lineTo(-2.6, -12)
        ..lineTo(2.6, -12)
        ..close();
      canvas.drawPath(nib, Paint()..color = const Color(0xFFD4AF37));
      // Quill rachis
      canvas.drawLine(
        const Offset(0, -11),
        const Offset(2, -62),
        Paint()
          ..color = const Color(0xFFE7D8B9)
          ..strokeWidth = 1.8
          ..strokeCap = StrokeCap.round,
      );
      // Delicate feather vane
      final vane = Path()
        ..moveTo(0, -16)
        ..cubicTo(-10, -28, -9, -50, 2, -64)
        ..cubicTo(9, -52, 8, -30, 0, -16)
        ..close();
      canvas.drawPath(
        vane,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [
              accentColor.withValues(alpha: 0.85),
              const Color(0xFFF6F2E7).withValues(alpha: 0.92),
            ],
          ).createShader(const Rect.fromLTWH(-10, -64, 20, 48)),
      );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _JadeCaretPenPainter oldDelegate) =>
      oldDelegate.nibOffset != nibOffset ||
      oldDelegate.style != style ||
      oldDelegate.isRtl != isRtl ||
      oldDelegate.strokeProgress != strokeProgress ||
      oldDelegate.restPhase != restPhase ||
      oldDelegate.isTyping != isTyping ||
      oldDelegate.showInkSweep != showInkSweep;
}

/// Subtle horizontal stationery ruled lines behind continuous warm paper.
class _SubtlePaperLinesPainter extends CustomPainter {
  const _SubtlePaperLinesPainter({
    required this.lineHeight,
    required this.lineColor,
  });

  final double lineHeight;
  final Color lineColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (lineHeight <= 8) return;
    final paint = Paint()
      ..color = lineColor
      ..strokeWidth = 0.8;
    for (double y = lineHeight + 2; y < size.height - 8; y += lineHeight) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SubtlePaperLinesPainter oldDelegate) =>
      oldDelegate.lineHeight != lineHeight ||
      oldDelegate.lineColor != lineColor;
}

/// Compact collapsible rich-text toolbar exposing Classic's full formatting
/// actions across all five Sanctuary themes without obscuring attachment tools.
class _RichTextFormatBar extends StatelessWidget {
  const _RichTextFormatBar({
    required this.tokens,
    required this.onBold,
    required this.onItalic,
    required this.onUnderline,
    required this.onStrike,
    required this.onHeading,
    required this.onBullet,
    required this.onNumbered,
    required this.onQuote,
    required this.onDivider,
  });

  final SanctuaryColorTokens tokens;
  final VoidCallback onBold;
  final VoidCallback onItalic;
  final VoidCallback onUnderline;
  final VoidCallback onStrike;
  final VoidCallback onHeading;
  final VoidCallback onBullet;
  final VoidCallback onNumbered;
  final VoidCallback onQuote;
  final VoidCallback onDivider;

  @override
  Widget build(BuildContext context) {
    Widget fmtBtn(String key, IconData icon, String tooltip, VoidCallback onTap) {
      return IconButton(
        key: Key(key),
        tooltip: tooltip,
        visualDensity: VisualDensity.compact,
        icon: Icon(icon, size: 19, color: tokens.textPrimary),
        onPressed: onTap,
      );
    }

    return Container(
      key: const Key('editor_rich_text_bar'),
      height: 40,
      decoration: BoxDecoration(
        color: tokens.surfaceSecondary,
        border: Border(
          top: BorderSide(color: tokens.border.withValues(alpha: 0.65)),
        ),
      ),
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        children: [
          fmtBtn('fmt_bold', Icons.format_bold_rounded, 'Bold', onBold),
          fmtBtn('fmt_italic', Icons.format_italic_rounded, 'Italic', onItalic),
          fmtBtn('fmt_underline', Icons.format_underlined_rounded, 'Underline', onUnderline),
          fmtBtn('fmt_strike', Icons.strikethrough_s_rounded, 'Strikethrough', onStrike),
          fmtBtn('fmt_heading', Icons.title_rounded, 'Heading', onHeading),
          fmtBtn('fmt_bullet', Icons.format_list_bulleted_rounded, 'Bullet list', onBullet),
          fmtBtn('fmt_numbered', Icons.format_list_numbered_rounded, 'Numbered list', onNumbered),
          fmtBtn('fmt_quote', Icons.format_quote_rounded, 'Quote', onQuote),
          fmtBtn('fmt_divider', Icons.horizontal_rule_rounded, 'Divider', onDivider),
        ],
      ),
    );
  }
}
