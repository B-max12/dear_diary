import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderEditable;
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
import '../../../services/location/footstep_service.dart';
import '../../../services/maps/google_maps_places_service.dart';
import '../../../services/security/app_lock_service.dart';
import '../../../services/security/stamp_service.dart';
import '../../controllers/voice_recorder_controller.dart';
import '../../providers/customization_providers.dart';
import '../../providers/diary_providers.dart';
import '../../providers/diary_screen_providers.dart';
import '../../providers/embedding_providers.dart';
import '../../providers/lookup_providers.dart';
import '../../providers/media_providers.dart';
import '../../widgets/sanctuary_rich_text_bar.dart';
import '../../widgets/storypad_emoji_icon.dart';
import '../../widgets/voice_recorder_sheet.dart';
import '../../widgets/wax_seal_stamp_badge.dart';
import '../../widgets/writing_templates_sheet.dart';
import '../map/footsteps_map_screen.dart';
import '../typewriter/models/lamp_settings.dart';
import '../typewriter/services/typewriter_sound_service.dart';
import '../typewriter/theme/typewriter_theme.dart';
import '../typewriter/utils/typewriter_layout.dart';
import '../typewriter/widgets/carriage_rail_assembly.dart';
import '../typewriter/widgets/curved_paper_canvas.dart';
import '../typewriter/widgets/lighting_control_deck.dart';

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
  late final TextEditingController _titleController;
  late final StyledDiaryTextController _bodyController;
  late final FocusNode _titleFocusNode;
  late final FocusNode _bodyFocusNode;
  final ScrollController _bodyScrollController = ScrollController();

  // The body and its full-size pen overlay share this Stack's coordinate space.
  final _jadeViewportKey = GlobalKey(debugLabel: 'jade writing viewport');
  RenderEditable? _jadeEditable;
  bool _jadeBindingPending = false;
  static const _compareJadeCaret = bool.fromEnvironment('JADE_SHOW_CARET');

  final TypewriterSoundService _soundService = TypewriterSoundService();
  bool _soundEnabled = true;
  bool _showRichTextBar = true;
  bool _richTextInitialized = false;
  TextAlign _bodyTextAlign = TextAlign.start;
  bool _isStamped = false;
  bool _isStamping = false;
  StampData? _stampData;
  FootstepLocation? _pinnedLocation;

  // Typewriter curved-platen lamp & daylight animations (from dear/ kit)
  LampSettings _lampSettings = const LampSettings(
    lightLevel: LampLightLevel.med,
    spreadDegrees: 142.0,
    reachPercent: 128.0,
    isDaylightMode: false,
  );
  late final AnimationController _typewriterDaylightController;
  FragmentProgram? _typewriterPaperShader;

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
    _bodyController = StyledDiaryTextController(text: widget.initialContent ?? '');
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
    _typewriterDaylightController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
      value: _lampSettings.isDaylightMode ? 1.0 : 0.0,
    );

    _bodyController.addListener(_onBodyValueChanged);
    _bodyFocusNode.addListener(_onBodyFocusChanged);
    _bodyScrollController.addListener(_onBodyScrolled);
    _soundService.initialize();
    unawaited(_loadTypewriterPaperShader());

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
    _typewriterDaylightController.dispose();
    _soundService.dispose();
    super.dispose();
  }

  Future<void> _loadTypewriterPaperShader() async {
    try {
      final program =
          await FragmentProgram.fromAsset('shaders/typewriter_paper.frag');
      if (mounted) {
        setState(() => _typewriterPaperShader = program);
      }
    } catch (_) {
      // Headless widget tests gracefully use CurvedPaperPainter's Canvas fallback.
    }
  }

  void _toggleTypewriterDaylight() {
    final nextDaylight = !_lampSettings.isDaylightMode;
    setState(() {
      _lampSettings = _lampSettings.copyWith(isDaylightMode: nextDaylight);
    });
    _typewriterDaylightController.animateTo(
      nextDaylight ? 1.0 : 0.0,
      duration: const Duration(milliseconds: 360),
      curve: Curves.easeInOutCubic,
    );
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

      final isStamped = await StampService.instance.isEntryStamped(entry.id);
      final stampData = isStamped ? await StampService.instance.getEntryStamp(entry.id) : null;
      final pinned = await FootstepService.instance.getFootstepForEntry(entry.id);

      if (!mounted) return;
      _titleController.text = entry.title ?? '';
      _bodyController.resetHistoryWith(entry.content);
      _prevBodyText = entry.content;
      _prevLineCount = '\n'.allMatches(entry.content).length + 1;
      setState(() {
        _entryId = entry.id;
        _entryDate = entry.entryDate;
        _selectedMoodId = entry.moodId;
        _selectedCategoryId = entry.categoryId;
        _isStamped = isStamped;
        _stampData = stampData;
        _pinnedLocation = pinned;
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
    if (t == SanctuaryThemeId.typewriter && mounted) {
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
                                      AnimatedStoryPadEmoji(
                                        emoji: m.icon,
                                        size: 24,
                                        themeId: def.id,
                                      ),
                                      const SizedBox(width: 8),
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

  Future<void> _pickAudioFile() async {
    try {
      final picked = await AppLockService.runWithPickerBypass(
        () => FilePicker.pickFiles(
          type: FileType.custom,
          allowedExtensions: const ['mp3', 'wav', 'm4a', 'aac', 'ogg', 'opus', 'flac'],
        ),
      );
      if (picked.isEmpty || !mounted) return;
      final path = picked.single.path;
      if (path != null && path.isNotEmpty) {
        await _attachAudioFromPath(path);
      }
    } catch (_) {}
  }

  Future<void> _pickVideo() async {
    try {
      final picked = await AppLockService.runWithPickerBypass(
        () => ImagePicker().pickVideo(
          source: ImageSource.gallery,
          maxDuration: const Duration(minutes: 10),
        ),
      );
      final path = picked?.path;
      if (path == null || !mounted) return;
      final id = await _persistEntry(showFeedback: false, popAfter: false);
      if (id == null || !mounted) return;
      final ext = path.split('.').last.toLowerCase();
      final media = await ref.read(mediaRepositoryProvider).createVideo(
            entryId: id,
            sourcePath: path,
            fileExtension: ext,
            mimeType: 'video/$ext',
          );
      if (!mounted) return;
      setState(() => _attachedMedia.add(media));
      await _persistEntry(showFeedback: false, popAfter: false);
    } catch (_) {}
  }

  Future<void> _pickDocument() async {
    try {
      final picked = await AppLockService.runWithPickerBypass(
        () => FilePicker.pickFiles(
          type: FileType.custom,
          allowedExtensions: const [
            'pdf', 'doc', 'docx', 'xls', 'xlsx', 'ppt', 'pptx', 'txt', 'csv', 'md', 'zip',
          ],
        ),
      );
      if (picked.isEmpty || !mounted) return;
      final file = picked.single;
      final path = file.path;
      if (path == null || path.isEmpty) return;
      final id = await _persistEntry(showFeedback: false, popAfter: false);
      if (id == null || !mounted) return;
      final ext = (file.extension ?? path.split('.').last).toLowerCase();
      final media = await ref.read(mediaRepositoryProvider).createDocument(
            entryId: id,
            sourcePath: path,
            fileName: file.name.isNotEmpty
                ? file.name
                : path.split(Platform.pathSeparator).last,
            fileExtension: ext,
            mimeType: 'application/octet-stream',
          );
      if (!mounted) return;
      setState(() => _attachedMedia.add(media));
      await _persistEntry(showFeedback: false, popAfter: false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Attached document "${file.name}".'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (_) {}
  }

  Future<void> _pickAndInsertTemplate() async {
    final tpl = await showWritingTemplatesSheet(context);
    if (tpl == null || !mounted) return;
    if (_titleController.text.trim().isEmpty) {
      _titleController.text =
          tpl.defaultEntryTitle.isNotEmpty ? tpl.defaultEntryTitle : tpl.title;
    }
    final existing = _bodyController.text;
    final next = existing.trim().isEmpty
        ? tpl.bodyPrompt
        : '$existing\n\n${tpl.bodyPrompt}';
    _bodyController.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
    _markDirtyAndScheduleAutosave();
  }

  Future<void> _confirmStampEntry() async {
    if (_isStamped || _isStamping) return;
    if (_bodyController.text.trim().isEmpty && _titleController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Write your memories first before placing a wax seal.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    final activeDesign = await StampService.instance.resolveActiveDesign();
    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Seal & Stamp this Entry?'),
        content: const Text(
          'Once stamped with the wax seal, this entry becomes permanently preserved and read-only.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton.icon(
            icon: const Icon(Icons.shield_rounded),
            label: const Text('Place Wax Seal & Lock'),
            onPressed: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _isStamping = true);
    try {
      final id = await _persistEntry(showFeedback: false, popAfter: false);
      if (id == null || !mounted) {
        if (mounted) setState(() => _isStamping = false);
        return;
      }
      final stampData = await StampService.instance.stampEntry(
        id,
        design: activeDesign,
      );
      if (mounted) {
        setState(() {
          _isStamped = true;
          _isStamping = false;
          _stampData = stampData;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isStamping = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not seal entry: $e')),
        );
      }
    }
  }

  Future<void> _pinLocation() async {
    final id = await _persistEntry(showFeedback: false, popAfter: false);
    if (id == null || !mounted) return;
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.my_location_rounded),
              title: const Text('Use Current GPS Location'),
              onTap: () => Navigator.of(sheetCtx).pop('gps'),
            ),
            ListTile(
              leading: const Icon(Icons.map_outlined),
              title: const Text('Pick on Map'),
              onTap: () => Navigator.of(sheetCtx).pop('map'),
            ),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;
    LocationPickResult? result;
    if (choice == 'gps') {
      final gps =
          await GoogleMapsPlacesService().getCurrentLocationWithAddress();
      if (gps != null) {
        result = LocationPickResult(
          latitude: gps.position.latitude,
          longitude: gps.position.longitude,
          placeName: gps.place.address ?? gps.place.displayName,
        );
      }
    } else {
      result = await Navigator.push<LocationPickResult>(
        context,
        MaterialPageRoute(
          builder: (_) => const FootstepsMapScreen(isPicker: true),
        ),
      );
    }
    if (result != null && mounted) {
      final raw = _bodyController.text.trim();
      final snippet = raw.length > 80 ? '${raw.substring(0, 80)}...' : raw;
      final footstep = FootstepLocation(
        entryId: id,
        placeName: result.placeName,
        latitude: result.latitude,
        longitude: result.longitude,
        entryDate: _entryDate,
        entryTitle: _titleController.text.trim().isNotEmpty
            ? _titleController.text.trim()
            : 'Diary Entry',
        snippet: snippet,
      );
      await FootstepService.instance.saveFootstep(footstep);
      setState(() => _pinnedLocation = footstep);
    }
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

  // TextField owns its private EditableText key. Resolve only our body field,
  // once after mounting. Never cache a caret coordinate across frames.
  void _bindJadeEditable() {
    if (_jadeBindingPending || _jadeEditable?.attached == true) return;
    _jadeBindingPending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _jadeBindingPending = false;
      if (!mounted) return;
      final scope = _jadeViewportKey.currentContext;
      if (scope == null) return;
      RenderEditable? found;
      void visit(Element element) {
        if (found != null) return;
        if (element is StatefulElement) {
          final state = element.state;
          if (state is EditableTextState &&
              identical(state.widget.controller, _bodyController) &&
              identical(state.widget.focusNode, _bodyFocusNode)) {
            found = state.renderEditable;
            return;
          }
        }
        element.visitChildElements(visit);
      }

      scope.visitChildElements(visit);
      if (found?.attached == true) {
        setState(() => _jadeEditable = found);
      }
    });
  }

  // Called by the overlay painter after the TextField has laid out this frame.
  // The editable accounts for its own scroll. The ancestor transform includes
  // decoration padding, text alignment and the outer SingleChildScrollView.
  Offset? _jadeTipInViewport() {
    final editable = _jadeEditable;
    final ctx = _jadeViewportKey.currentContext;
    if (ctx == null || !ctx.mounted) return null;
    final viewport = ctx.findRenderObject();
    if (editable == null ||
        !editable.attached ||
        !editable.hasSize ||
        viewport is! RenderBox ||
        !viewport.attached ||
        !viewport.hasSize ||
        !_bodyFocusNode.hasFocus) {
      return null;
    }
    final selection = editable.selection;
    if (selection == null ||
        !selection.isValid ||
        !selection.isCollapsed ||
        selection.extentOffset > _bodyController.text.length) {
      return null;
    }

    final caret = editable.getLocalRectForCaret(selection.extent);
    final point = editable.localToGlobal(caret.center, ancestor: viewport);
    if (!point.isFinite || !(Offset.zero & viewport.size).contains(point)) {
      return null;
    }
    return point;
  }

  // Legacy positioning is confined to Storybook and Typewriter.
  Offset? _measureLegacyCaretOffset({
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

    // Per user choice A2: Typewriter opens with pure curved platen + brass lighting
    // deck always visible and Rich Text behind the "Aa" toggle; other UIs show
    // the full Classic Rich Text bar immediately.
    if (!_richTextInitialized) {
      _richTextInitialized = true;
      _showRichTextBar = !isTypewriter;
    }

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
                              _isStamped
                                  ? 'Sealed Entry'
                                  : (_entryId == null ? 'New Entry' : 'Edit Entry'),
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
                          if (_isStamped)
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: Row(
                                key: const Key('sanctuary_readonly_badge'),
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.lock_outline_rounded,
                                    size: 14,
                                    color: topBarFg,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Read-only',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: topBarFg,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else ...[
                            IconButton(
                              key: const Key('editor_more_options_button'),
                              visualDensity: VisualDensity.compact,
                              tooltip: 'More Options',
                              onPressed: () => _openMoreOptionsSheet(def, tokens),
                              icon: Icon(
                                Icons.more_vert_rounded,
                                color: topBarFg,
                                size: 20,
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
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                              ),
                            ),
                          ],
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
                                          // Compact Rich-Text Toggle ("Aa")
                                          InkWell(
                                            key: const Key('editor_rich_text_toggle'),
                                            borderRadius: BorderRadius.circular(12),
                                            onTap: () {
                                              AppHaptics.selection();
                                              setState(() {
                                                _showRichTextBar = isTypewriter
                                                    ? !_showRichTextBar
                                                    : true;
                                              });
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

                                      // Classic-style Category & Mood Selector Row (all real seeded + custom moods, themed 50-pack icons, never blocked)
                                      Builder(
                                        builder: (context) {
                                          final selectedCat = categories
                                              .where((c) => c.id == _selectedCategoryId)
                                              .firstOrNull;
                                          final selectedMood = moods
                                              .where((m) => m.id == _selectedMoodId)
                                              .firstOrNull;
                                          return Row(
                                            children: [
                                              Expanded(
                                                child: InkWell(
                                                  key: const Key('editor_category_selector'),
                                                  borderRadius: BorderRadius.circular(12),
                                                  onTap: () => _openCategoryAndTemplateSheet(
                                                    categories,
                                                    def,
                                                    tokens,
                                                  ),
                                                  child: Container(
                                                    padding: const EdgeInsets.symmetric(
                                                      horizontal: 10,
                                                      vertical: 8,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: tokens.surfaceSecondary.withValues(
                                                        alpha: tokens.isGlass ? 0.55 : 0.85,
                                                      ),
                                                      borderRadius: BorderRadius.circular(12),
                                                      border: Border.all(
                                                        color: selectedCat != null
                                                            ? tokens.primaryAccent.withValues(alpha: 0.7)
                                                            : tokens.border.withValues(alpha: 0.65),
                                                      ),
                                                    ),
                                                    child: Row(
                                                      children: [
                                                        Icon(
                                                          Icons.label_outline_rounded,
                                                          size: 16,
                                                          color: selectedCat != null
                                                              ? tokens.primaryAccent
                                                              : tokens.textSecondary,
                                                        ),
                                                        const SizedBox(width: 6),
                                                        Expanded(
                                                          child: Text(
                                                            selectedCat?.name ?? 'Category',
                                                            maxLines: 1,
                                                            overflow: TextOverflow.ellipsis,
                                                            style: TextStyle(
                                                              fontSize: 13,
                                                              fontWeight: selectedCat != null
                                                                  ? FontWeight.w700
                                                                  : FontWeight.w500,
                                                              color: selectedCat != null
                                                                  ? tokens.textPrimary
                                                                  : tokens.textSecondary,
                                                            ),
                                                          ),
                                                        ),
                                                        Icon(
                                                          Icons.keyboard_arrow_down_rounded,
                                                          size: 16,
                                                          color: tokens.textSecondary,
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: InkWell(
                                                  key: const Key('editor_more_moods_button'),
                                                  borderRadius: BorderRadius.circular(12),
                                                  onTap: () {
                                                    AppHaptics.selection();
                                                    _openAllMoodsSheet(moods, def, tokens);
                                                  },
                                                  child: Container(
                                                    padding: const EdgeInsets.symmetric(
                                                      horizontal: 10,
                                                      vertical: 7,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: selectedMood != null
                                                          ? tokens.primaryAccent.withValues(alpha: 0.14)
                                                          : tokens.surfaceSecondary.withValues(
                                                              alpha: tokens.isGlass ? 0.55 : 0.85,
                                                            ),
                                                      borderRadius: BorderRadius.circular(12),
                                                      border: Border.all(
                                                        color: selectedMood != null
                                                            ? tokens.primaryAccent
                                                            : tokens.border.withValues(alpha: 0.65),
                                                      ),
                                                    ),
                                                    child: Row(
                                                      children: [
                                                        if (selectedMood != null)
                                                          AnimatedStoryPadEmoji(
                                                            emoji: selectedMood.icon,
                                                            size: 20,
                                                            themeId: def.id,
                                                          )
                                                        else
                                                          Icon(
                                                            Icons.mood_outlined,
                                                            size: 18,
                                                            color: tokens.textSecondary,
                                                          ),
                                                        const SizedBox(width: 6),
                                                        Expanded(
                                                          child: Text(
                                                            selectedMood?.name ?? 'Mood',
                                                            maxLines: 1,
                                                            overflow: TextOverflow.ellipsis,
                                                            style: TextStyle(
                                                              fontSize: 13,
                                                              fontWeight: selectedMood != null
                                                                  ? FontWeight.w700
                                                                  : FontWeight.w500,
                                                              color: selectedMood != null
                                                                  ? tokens.primaryAccent
                                                                  : tokens.textSecondary,
                                                            ),
                                                          ),
                                                        ),
                                                        Icon(
                                                          Icons.keyboard_arrow_down_rounded,
                                                          size: 16,
                                                          color: tokens.textSecondary,
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ],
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
                                                if (isJade || isStorybook) {
                                                  _bindJadeEditable();
                                                }
                                                final bodyDirection = (isJade || isStorybook)
                                                    ? _resolveTextDirection(context)
                                                    : textDir;
                                                final needsCaretMeasure =
                                                    isTypewriter;
                                                final measuredCaret = needsCaretMeasure
                                                    ? _measureLegacyCaretOffset(
                                                        style: bodyStyle,
                                                        direction: textDir,
                                                        textScaler: textScaler,
                                                        maxWidth:
                                                            _editorTextWidth,
                                                      )
                                                    : null;
                                                final hasLiveCaret =
                                                    _bodyFocusNode.hasFocus &&
                                                    _jadeEditable?.attached == true &&
                                                    val.selection.isValid &&
                                                    val.selection.isCollapsed &&
                                                    val.selection.extentOffset <= val.text.length;
                                                final showJadePen =
                                                    isJade && hasLiveCaret;
                                                final showStorybookQuill =
                                                    isStorybook && hasLiveCaret;
                                                final hideNativeCaret =
                                                    (showJadePen && !_compareJadeCaret) ||
                                                    showStorybookQuill;
                                                final typewriterInkColor = isTypewriter
                                                    ? Color.lerp(
                                                        _lampSettings.isLampOn
                                                            ? const Color(0xFFEDE2CE)
                                                            : const Color(0xFFD8CEBC),
                                                        TypewriterTheme.inkCarbon,
                                                        _typewriterDaylightController.value,
                                                      )!
                                                    : bodyStyle.color;
                                                final effectiveBodyStyle = isTypewriter
                                                    ? bodyStyle.copyWith(color: typewriterInkColor)
                                                    : bodyStyle;

                                                return Stack(
                                                  key: _jadeViewportKey,
                                                  clipBehavior: Clip.none,
                                                  children: [
                                                    // Authentic curved-platen paper + GLSL tungsten spotlight
                                                    // cone synced directly to real native caret X & scroll!
                                                    if (isTypewriter)
                                                      Positioned.fill(
                                                        child: IgnorePointer(
                                                          child: ClipRRect(
                                                            borderRadius: BorderRadius.circular(12),
                                                            child: DecoratedBox(
                                                              decoration: const BoxDecoration(
                                                                color: TypewriterTheme.studioBgTop,
                                                              ),
                                                              child: AnimatedBuilder(
                                                                animation: Listenable.merge([
                                                                  _typewriterDaylightController,
                                                                  _bodyScrollController,
                                                                ]),
                                                                builder: (_, __) {
                                                                  final stageW = constraints.maxWidth;
                                                                  final stageH = constraints.maxHeight;
                                                                  final railY = math.max(0.0, stageH - 36.0);
                                                                  final caretX = ((measuredCaret?.dx ??
                                                                          32.0)
                                                                      .clamp(16.0, math.max(32.0, stageW - 16.0)))
                                                                      .toDouble();
                                                                  final geom = CarriageGeometry.resolve(
                                                                    cursorX: caretX,
                                                                    stageWidth: stageW,
                                                                  );
                                                                  final scrollY = _bodyScrollController.hasClients
                                                                      ? _bodyScrollController.offset
                                                                      : 0.0;
                                                                  return CurvedPaperCanvas(
                                                                    key: const Key('typewriter_curved_paper'),
                                                                    layout: TypewriterLayoutEngine.compute(
                                                                      text: val.text,
                                                                      maxCharsPerLine: 40,
                                                                      cursorOffset: val.selection.isValid
                                                                          ? val.selection.extentOffset
                                                                          : val.text.length,
                                                                    ),
                                                                    lampSettings: _lampSettings,
                                                                    daylightFactor: _typewriterDaylightController.value,
                                                                    emitterX: geom.emitterX,
                                                                    paperTopY: math.min(6.0, stageH),
                                                                    railY: railY,
                                                                    leftMargin: 16.0,
                                                                    lineHeight: (bodyStyle.fontSize ?? 15.5) *
                                                                        (bodyStyle.height ?? 1.65),
                                                                    effectiveScrollY: scrollY,
                                                                    textStyle: effectiveBodyStyle,
                                                                    isEmpty: val.text.isEmpty,
                                                                    paperShaderProgram: _typewriterPaperShader,
                                                                    showPlaceholder: false,
                                                                    paintText: false,
                                                                  );
                                                                },
                                                              ),
                                                            ),
                                                          ),
                                                        ),
                                                      ),

                                                    // Subtle continuous warm paper ruled lines behind body text
                                                    if (isStorybook)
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
                                                                readOnly: _isStamped,
                                                                textAlign: _bodyTextAlign,
                                                                onTap: _isStamped
                                                                    ? null
                                                                    : _ensureKeyboardOpen,
                                                                maxLines: null,
                                                                minLines: 8,
                                                                keyboardType:
                                                                    TextInputType
                                                                        .multiline,
                                                                textInputAction:
                                                                    TextInputAction
                                                                        .newline,
                                                                textDirection:
                                                                    bodyDirection,
                                                                enableInteractiveSelection:
                                                                    true,
                                                                showCursor:
                                                                    !hideNativeCaret,
                                                                cursorColor: isTypewriter
                                                                    ? TypewriterTheme.emitterCore
                                                                    : tokens
                                                                        .primaryAccent,
                                                                style: effectiveBodyStyle,
                                                                decoration:
                                                                    InputDecoration(
                                                                  filled: false,
                                                                  fillColor:
                                                                      Colors.transparent,
                                                                  hintText:
                                                                      'Dear Diary...\nWrite what\'s on your mind...',
                                                                  hintStyle:
                                                                      effectiveBodyStyle
                                                                          .copyWith(
                                                                    color: isTypewriter
                                                                        ? typewriterInkColor?.withValues(alpha: 0.48)
                                                                        : tokens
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
                                                                      EdgeInsets
                                                                          .fromLTRB(
                                                                    isTypewriter ? 18 : 4,
                                                                    isTypewriter ? 14 : 4,
                                                                    isTypewriter ? 18 : 4,
                                                                    isTypewriter ? 56 : 48,
                                                                  ),
                                                                ),
                                                              ),
                                                              if (_pinnedLocation != null)
                                                                Padding(
                                                                  padding: const EdgeInsets.only(top: 8),
                                                                  child: Chip(
                                                                    avatar: Icon(
                                                                      Icons.pin_drop_rounded,
                                                                      size: 16,
                                                                      color: tokens.primaryAccent,
                                                                    ),
                                                                    label: Text(
                                                                      _pinnedLocation!.placeName,
                                                                      overflow: TextOverflow.ellipsis,
                                                                      style: TextStyle(
                                                                        fontSize: 12,
                                                                        color: tokens.textPrimary,
                                                                      ),
                                                                    ),
                                                                  ),
                                                                ),
                                                              if (_isStamped && _stampData != null)
                                                                Padding(
                                                                  padding: const EdgeInsets.only(top: 12),
                                                                  child: WaxSealStampBadge(
                                                                    stampData: _stampData!,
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
                                                                if (!reducedMotion) ...[
                                                                  _penStrokeController,
                                                                  _penRestController,
                                                                ],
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
                                                                  liveNib: (showJadePen || showStorybookQuill)
                                                                      ? _jadeTipInViewport
                                                                      : null,
                                                                  nibOffset: measuredCaret?.translate(4, 4),
                                                                  repaint: (showJadePen || showStorybookQuill)
                                                                      ? Listenable.merge([
                                                                          _bodyScrollController,
                                                                          _jadeEditable?.offset,
                                                                        ])
                                                                      : null,
                                                                  style: showStorybookQuill
                                                                      ? JadePenStyle.featherQuill
                                                                      : _jadePenStyle,
                                                                  isRtl: bodyDirection ==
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
                                                                  ((measuredCaret?.dx ??
                                                                          24.0)
                                                                      .clamp(
                                                                        12.0,
                                                                        math.max(12.0, _editorTextWidth),
                                                                      ))
                                                                      .toDouble();
                                                              final strikeWave = math.sin(
                                                                _typewriterStrikeController.value * math.pi,
                                                              );
                                                              return Opacity(
                                                                opacity: 0.94,
                                                                child: CarriageRailAssembly(
                                                                  key: const Key('typewriter_carriage_rail'),
                                                                  railY: 22,
                                                                  cursorX: caretX,
                                                                  strikeProgress: strikeWave,
                                                                  lightIntensity: _lampSettings.lightIntensity,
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

                // ── Single Unified Bottom Bar above Keyboard (ZERO duplicate stacked bars) ──
                // Non-Typewriter Sanctuaries ALWAYS show the full Classic Rich Text Bar.
                // Typewriter switches cleanly between its brass Lighting Deck and the
                // Classic Rich Text Bar via "Aa" (and auto-uses the slim Classic Bar on
                // narrow/keyboard-cramped viewports < 395dp).
                if (!_isStamped)
                Builder(
                  builder: (context) {
                    final availH = MediaQuery.sizeOf(context).height -
                        MediaQuery.viewInsetsOf(context).bottom;
                    final showLightingDeck =
                        isTypewriter && !_showRichTextBar && availH >= 395;
                    if (showLightingDeck) {
                      return SafeArea(
                        top: false,
                        child: MediaQuery.withClampedTextScaling(
                          maxScaleFactor: 1.15,
                          child: Container(
                            color: TypewriterTheme.studioBgBottom,
                            padding: const EdgeInsets.only(top: 4, bottom: 2),
                            child: AnimatedBuilder(
                              animation: _typewriterDaylightController,
                              builder: (_, __) => LightingControlDeck(
                                key: const Key('typewriter_lighting_deck'),
                                settings: _lampSettings,
                                daylightFactor:
                                    _typewriterDaylightController.value,
                                onSettingsChanged: (next) {
                                  setState(() => _lampSettings = next);
                                },
                                onDetentTick: _soundService.playSliderDetent,
                                onToggleDaylight: _toggleTypewriterDaylight,
                              ),
                            ),
                          ),
                        ),
                      );
                    }
                    return SanctuaryClassicRichTextBar(
                      controller: _bodyController,
                      tokens: tokens,
                      isNight: isNight,
                      reduceBlur: reduceBlur,
                      isStamped: _isStamped,
                      textAlign: _bodyTextAlign,
                      textDirection: textDir,
                      onTextAlignChanged: (align) {
                        setState(() => _bodyTextAlign = align);
                        _ensureKeyboardOpen();
                      },
                      onDirectionChanged: (dir) {
                        setState(() => _manualDirection = dir);
                        _ensureKeyboardOpen();
                      },
                      onLanguageSelected: (code) {
                        setState(() {
                          if (code == 'ur' || code == 'ar') {
                            _manualDirection = TextDirection.rtl;
                            _bodyTextAlign = TextAlign.right;
                          } else {
                            _manualDirection = TextDirection.ltr;
                            _bodyTextAlign = TextAlign.left;
                          }
                        });
                        _ensureKeyboardOpen();
                      },
                      onStamp: _isStamped ? null : _confirmStampEntry,
                      onPinLocation: _isStamped ? null : _pinLocation,
                      onPickTemplate:
                          _isStamped ? null : _pickAndInsertTemplate,
                      onPickPhoto: _isStamped ? null : _pickPhoto,
                      onRecordAudio: _isStamped ? null : _recordVoiceNote,
                      onPickAudio: _isStamped ? null : _pickAudioFile,
                      onPickVideo: _isStamped ? null : _pickVideo,
                      onPickDocument: _isStamped ? null : _pickDocument,
                      onContentMutated: () {
                        _ensureKeyboardOpen();
                        _markDirtyAndScheduleAutosave();
                      },
                    );
                  },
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
    required this.liveNib,
    super.repaint,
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

  final Offset? nibOffset;
  final Offset? Function()? liveNib;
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
    final tip = liveNib == null ? nibOffset : liveNib!();
    if (tip == null || tip.dy < -12 || tip.dy > size.height + 24) return;

    final strokeWave = math.sin(strokeProgress * math.pi);
    final tilt = (isRtl ? -0.46 : 0.46) +
        (isTyping ? (isRtl ? 0.09 : -0.09) * strokeWave * (0.6 + 0.4 * speedNorm) : 0.03 * (restPhase - 0.5));

    // Synchronized grapheme writing reveal shimmer right behind the Jade nib
    if (showInkSweep) {
      final trailDir = isRtl ? 1.0 : -1.0;
      final sweepLen = 14.0 * strokeWave;
      canvas.drawLine(
        Offset(tip.dx + trailDir * sweepLen, tip.dy),
        tip,
        Paint()
          ..color = accentColor.withValues(alpha: 0.36 * strokeWave)
          ..strokeWidth = 3.2
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5),
      );
    }

    canvas.save();
    if (liveNib != null) {
      // Jade rotates around the real insertion point, including while idle.
      canvas.translate(tip.dx, tip.dy);
    } else {
      // Preserve Storybook's original floating quill.
      final liftY = isTyping
          ? -2.2 * strokeWave
          : -1.4 * math.sin(restPhase * math.pi);
      final microX = isTyping ? (isRtl ? -1.8 : 1.8) * strokeWave : 0.0;
      canvas.translate(tip.dx + microX, tip.dy + liftY);
    }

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
      liveNib != null ||
      oldDelegate.liveNib != liveNib ||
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
