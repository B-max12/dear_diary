import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme_engine/sanctuary_theme_id.dart';
import '../../../core/theme_engine/sanctuary_theme_provider.dart';
import '../../../core/utils/date_format.dart';
import '../../../domain/entities/app_customizations.dart';
import '../../../domain/entities/gratitude_jar.dart';
import '../../../domain/entities/gratitude_note.dart';
import '../../../services/gratitude/gratitude_jar_assets.dart';
import '../../../services/gratitude/gratitude_jar_audio.dart';
import '../../../services/gratitude/gratitude_jar_motion.dart';
import '../../../services/gratitude/gratitude_jar_theme.dart';
import '../../../services/gratitude/gratitude_milestone.dart';
import '../../providers/customization_providers.dart';
import '../../providers/gratitude_providers.dart';
import '../../providers/security_providers.dart';
import '../../providers/session_provider.dart';
import '../../widgets/app_loading.dart';
import '../../widgets/gratitude_jar_scene_painter.dart';

enum _JarSceneMode {
  resting,
  composing,
  dropping,
  confirmed,
  retrieving,
  reading,
  returning,
}

/// Interactive Gratitude Jar screen implementing the approved 5,500 ms
/// drop-and-seal motion, 1.42x reverse note retrieval, six sRGB palettes,
/// commit-first durable persistence, and milestone flourishes.
class GratitudeJarScreen extends ConsumerStatefulWidget {
  const GratitudeJarScreen({
    super.key,
    this.audioController,
  });

  /// Optional injectable audio controller for deterministic tests.
  final GratitudeJarAudioController? audioController;

  @override
  ConsumerState<GratitudeJarScreen> createState() => _GratitudeJarScreenState();
}

class _GratitudeJarScreenState extends ConsumerState<GratitudeJarScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  static const List<(int, String, Color, Color)> _jarRibbonStyles = [
    (0xFFE5A93C, 'Theme Satin', Color(0xFFE5A93C), Color(0xFFB57A1A)),
    (0xFFEC4899, 'Rose Ribbon', Color(0xFFEC4899), Color(0xFFBE185D)),
    (0xFF885CF6, 'Violet Ribbon', Color(0xFF885CF6), Color(0xFF6D28D9)),
    (0xFF10B981, 'Jade Ribbon', Color(0xFF10B981), Color(0xFF047857)),
    (0xFF06B6D4, 'Sky Ribbon', Color(0xFF06B6D4), Color(0xFF0E7490)),
    (0xFFF97316, 'Coral Ribbon', Color(0xFFF97316), Color(0xFFC2410C)),
  ];

  late final AnimationController _sequenceController;
  late final AnimationController _shakeController;
  late final AnimationController _vineFlourishController;

  late final TextEditingController _draftController;
  late final FocusNode _draftFocusNode;

  late final GratitudeJarAssetLoader _assetLoader;
  late final GratitudeJarAudioController _audio;
  late final bool _ownsAudio;

  GratitudeJarMotionTable? _motionTable;
  GratitudeJarLoadedAssets? _loadedAssets;
  String? _loadingPaletteId;

  _JarSceneMode _mode = _JarSceneMode.resting;
  int _selectedPaperTone = GratitudeJarPaperRenderer.defaultPaperColorCode;
  bool _isSubmitting = false;
  String? _saveError;

  // Ephemeral in-memory paper image (disposed on finish, skip, lock, pause, dispose).
  ui.Image? _frozenPaperImage;

  // Active sequence context (isolated from live Riverpod rebuilds during motion).
  GratitudeNote? _activeNote;
  String? _animatingJarId;
  List<GratitudeNote> _animatingStackSnapshot = const <GratitudeNote>[];
  bool _pendingRolloverSwitch = false;
  bool _pending75Flourish = false;
  bool _isFlourishing75 = false;
  bool _playedUnrollSoundThisCycle = false;

  int _shakeSeed = 1;
  bool _popping = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _sequenceController = AnimationController(
      vsync: this,
      duration: const Duration(
        milliseconds: GratitudeJarTimeline.totalDurationMs,
      ),
    )..addListener(_onSequenceTick);

    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    );

    _vineFlourishController = AnimationController(
      vsync: this,
      duration: GratitudeMilestone.vineFlourishDuration,
    );

    _draftController = TextEditingController();
    _draftFocusNode = FocusNode();
    _assetLoader = GratitudeJarAssetLoader();

    _ownsAudio = widget.audioController == null;
    _audio = widget.audioController ??
        GratitudeJarAudioController(
          enabled: ref.read(gratitudeJarSoundEnabledProvider),
        );

    _bootstrapRuntimeData();
  }

  Future<void> _bootstrapRuntimeData() async {
    // Preload themes, motion table, audio, and active palette sprites offline.
    try {
      await GratitudeJarThemeCatalog.load();
    } catch (_) {}
    try {
      final timeline = await GratitudeJarTimeline.load();
      final table = await GratitudeJarMotionTable.load(world: timeline.world);
      if (mounted) {
        setState(() => _motionTable = table);
      }
    } catch (_) {}
    if (mounted) {
      final palette = ref.read(resolvedGratitudeJarPaletteProvider);
      unawaited(_ensurePaletteLoaded(palette));
      unawaited(_audio.preload());
    }
  }

  Future<void> _ensurePaletteLoaded(GratitudeJarPalette palette) async {
    if (_loadedAssets?.palette.id == palette.id ||
        _loadingPaletteId == palette.id) {
      return;
    }
    _loadingPaletteId = palette.id;
    try {
      final loaded = await _assetLoader.loadForPalette(palette);
      if (!mounted) return;
      setState(() {
        _loadedAssets = loaded;
        _loadingPaletteId = null;
      });
    } catch (_) {
      if (mounted && _loadingPaletteId == palette.id) {
        _loadingPaletteId = null;
      }
    }
  }

  void _onSequenceTick() {
    if (_mode == _JarSceneMode.retrieving && !_playedUnrollSoundThisCycle) {
      final currentMs =
          _sequenceController.value * GratitudeJarTimeline.totalDurationMs;
      if (currentMs <= 1150.0) {
        _playedUnrollSoundThisCycle = true;
        unawaited(_audio.playPaperUnroll());
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _handleInterruptOrLock();
    }
  }

  /// Stops audio & tickers, releases temporary private paper image from RAM,
  /// and settles cleanly into the persisted state without replaying a save.
  void _handleInterruptOrLock() {
    unawaited(_audio.stop());
    if (_sequenceController.isAnimating) {
      _sequenceController.stop();
    }
    if (_shakeController.isAnimating) {
      _shakeController.stop();
    }
    if (_vineFlourishController.isAnimating) {
      _vineFlourishController.stop();
    }
    _disposeFrozenPaper();

    if (!mounted) return;
    if (_mode == _JarSceneMode.dropping ||
        _mode == _JarSceneMode.retrieving ||
        _mode == _JarSceneMode.returning) {
      final shouldSwitchJar = _pendingRolloverSwitch;
      setState(() {
        _isFlourishing75 = false;
        _pending75Flourish = false;
        _pendingRolloverSwitch = false;
        _animatingJarId = null;
        _animatingStackSnapshot = const <GratitudeNote>[];
        if (_mode == _JarSceneMode.retrieving && _activeNote != null) {
          _mode = _JarSceneMode.reading;
          _sequenceController.value = 0.0;
        } else {
          _mode = _JarSceneMode.resting;
          _activeNote = null;
          _sequenceController.value = 0.0;
        }
      });
      if (shouldSwitchJar) {
        ref.read(selectedGratitudeJarIdProvider.notifier).select(null);
      }
    } else if (_isFlourishing75) {
      setState(() => _isFlourishing75 = false);
    }
  }

  void _disposeFrozenPaper() {
    final old = _frozenPaperImage;
    _frozenPaperImage = null;
    if (old != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        old.dispose();
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_audio.stop());
    if (_ownsAudio) {
      unawaited(_audio.dispose());
    }
    _sequenceController.removeListener(_onSequenceTick);
    _sequenceController.dispose();
    _shakeController.dispose();
    _vineFlourishController.dispose();
    _draftController.dispose();
    _draftFocusNode.dispose();
    _frozenPaperImage?.dispose();
    _frozenPaperImage = null;
    _assetLoader.dispose();
    super.dispose();
  }

  /// Only system Reduced Motion or an explicit manual Lite Mode choice skips
  /// the 5,500 ms roll/ribbon/drop & shake choreography. Automatic performance
  /// throttling simplifies background shadows/blur without killing hero motion.
  bool _isReducedMotion(BuildContext context) {
    final custom = ref.read(appCustomizationsProvider);
    return MediaQuery.disableAnimationsOf(context) ||
        custom.liteMode == LiteModeSetting.manual;
  }

  GratitudeJarMotionFrame _sampleFrame(double ms) {
    final table = _motionTable;
    if (table != null) {
      return table.sample(ms);
    }
    return GratitudeJarMotionMath.analyticalFrame(ms);
  }

  Future<void> _shakeJar(List<GratitudeNote> notes) async {
    if (notes.isEmpty || _mode != _JarSceneMode.resting) return;
    HapticFeedback.mediumImpact();
    setState(() => _shakeSeed += 1);
    if (_isReducedMotion(context)) return;
    try {
      await _shakeController.forward(from: 0.0);
    } catch (_) {}
  }

  void _enterComposeMode() {
    if (_isSubmitting) return;
    unawaited(_audio.stop());
    _disposeFrozenPaper();
    if (_pendingRolloverSwitch) {
      _pendingRolloverSwitch = false;
      ref.read(selectedGratitudeJarIdProvider.notifier).select(null);
    }
    setState(() {
      _mode = _JarSceneMode.composing;
      _saveError = null;
      _activeNote = null;
      _animatingJarId = null;
      _animatingStackSnapshot = const <GratitudeNote>[];
      _sequenceController.value = 0.0;
    });
  }

  void _exitToResting({bool clearDraft = false}) {
    unawaited(_audio.stop());
    if (_sequenceController.isAnimating) {
      _sequenceController.stop();
    }
    _disposeFrozenPaper();
    final shouldSwitchJar = _pendingRolloverSwitch;
    if (clearDraft) {
      _draftController.clear();
    }
    setState(() {
      _mode = _JarSceneMode.resting;
      _saveError = null;
      _activeNote = null;
      _animatingJarId = null;
      _animatingStackSnapshot = const <GratitudeNote>[];
      _pendingRolloverSwitch = false;
      _pending75Flourish = false;
      _isFlourishing75 = false;
      _sequenceController.value = 0.0;
    });
    if (shouldSwitchJar) {
      ref.read(selectedGratitudeJarIdProvider.notifier).select(null);
    }
  }

  /// Commit-first submission path:
  /// 1. Unfocus, lock duplicate input, freeze identical written paper at `t = 0`.
  /// 2. Capture active jar & existing notes before write.
  /// 3. Await ONE durable local write via [gratitudeNotesProvider].
  /// 4. On write failure: keep editable draft, unlock Retry, zero motion/sound.
  /// 5. On durable success: animate the 5,500 ms sequence (or static
  ///    confirmation in Lite / reduced motion). Post-save errors in sound,
  ///    rendering, preferences, or milestones can NEVER re-invite a duplicate write.
  Future<void> _submitDraft() async {
    if (_isSubmitting) return;
    final text = _draftController.text.trim();
    if (text.isEmpty) return;

    final reducedMotion = _isReducedMotion(context);
    final selectedTone = _selectedPaperTone;

    // 1. Unfocus keyboard & lock duplicate input immediately.
    _draftFocusNode.unfocus();
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _isSubmitting = true;
      _saveError = null;
    });

    // Freeze exact rendered paper frame at t=0 before save so there is no flash
    // or pop when transitioning into the drop animation.
    ui.Image? preparedPaper;
    final loaded = _loadedAssets;
    if (!reducedMotion && loaded != null) {
      try {
        preparedPaper = await GratitudeJarPaperRenderer.renderToImage(
          blankPaper: loaded.blankPaper,
          noteText: text,
          paperColorCode: selectedTone,
        );
        if (mounted) {
          _disposeFrozenPaper();
          setState(() => _frozenPaperImage = preparedPaper);
        }
      } catch (_) {
        preparedPaper?.dispose();
        preparedPaper = null;
      }
    }

    // 2. Capture active jar & existing stack before durable write.
    final jarsBefore =
        ref.read(gratitudeJarsProvider).value ?? const <GratitudeJar>[];
    final activeBefore = jarsBefore.isNotEmpty
        ? jarsBefore.firstWhere(
            (j) => !j.isCompleted,
            orElse: () => jarsBefore.last,
          )
        : GratitudeJar(
            id: 'jar_1',
            name: 'Jar #1',
            startDate: DateTime.now(),
          );
    final allBefore =
        ref.read(gratitudeNotesProvider).value ?? const <GratitudeNote>[];
    final existingBefore = allBefore
        .where((n) => n.jarId == activeBefore.id)
        .toList(growable: false);
    final countBefore = existingBefore.length;

    // 3. Durable local write FIRST — strictly independent of animation/audio.
    GratitudeNote committed;
    try {
      committed = await ref.read(gratitudeNotesProvider.notifier).addNote(
            text: text,
            colorCode: selectedTone,
          );
    } catch (_) {
      // Storage failed -> keep editable draft, unlock Retry, zero success motion.
      _disposeFrozenPaper();
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _saveError =
              'Could not save note locally. Your draft is still here — tap to retry.';
        });
      }
      return;
    }

    // ── COMMIT BOUNDARY PASSED ──
    // Note is durably stored on disk with ID `committed.id` inside `committed.jarId`.
    // Nothing below this line may re-enable retry for this draft.
    _draftController.clear();
    if (!mounted) {
      _disposeFrozenPaper();
      return;
    }

    // Determine exact jar stack for committed.jarId (handles 200-note rollover).
    final committedJar = jarsBefore.firstWhere(
      (j) => j.id == committed.jarId,
      orElse: () => activeBefore,
    );
    final committedBeforeStack = committed.jarId == activeBefore.id
        ? existingBefore
        : allBefore
            .where((n) => n.jarId == committed.jarId && n.id != committed.id)
            .toList(growable: false);
    final committedPrevCount = committed.jarId == activeBefore.id
        ? countBefore
        : committedBeforeStack.length;
    final rolledOver = committedPrevCount + 1 >= committedJar.maxNotes;

    bool shouldPlay75Flourish = false;
    try {
      shouldPlay75Flourish = await GratitudeMilestone.evaluateCommittedCrossing(
        jarId: committed.jarId,
        previousCount: committedPrevCount,
        newCount: committedPrevCount + 1,
        maxNotes: committedJar.maxNotes,
        reducedMotion: reducedMotion,
      );
    } catch (_) {
      shouldPlay75Flourish = false;
    }

    if (!mounted) {
      _disposeFrozenPaper();
      return;
    }

    // Keep the 200th note animating into its original jar before switching to
    // the newly created empty jar after completion.
    if (!rolledOver) {
      ref.read(selectedGratitudeJarIdProvider.notifier).select(null);
    }

    if (reducedMotion) {
      _disposeFrozenPaper();
      setState(() {
        _isSubmitting = false;
        _mode = _JarSceneMode.confirmed;
        _activeNote = committed;
        _animatingJarId = committed.jarId;
        _animatingStackSnapshot = committedBeforeStack;
        _pendingRolloverSwitch = rolledOver;
        _pending75Flourish = false;
        _sequenceController.value = 1.0;
      });
      return;
    }

    // 5. Start full 5,500 ms drop animation + drop_sequence.wav at t = 0.
    setState(() {
      _isSubmitting = false;
      _mode = _JarSceneMode.dropping;
      _activeNote = committed;
      _animatingJarId = committed.jarId;
      _animatingStackSnapshot = committedBeforeStack;
      _pendingRolloverSwitch = rolledOver;
      _pending75Flourish = shouldPlay75Flourish;
    });

    _sequenceController.duration = const Duration(
      milliseconds: GratitudeJarTimeline.totalDurationMs,
    );
    _sequenceController.value = 0.0;
    unawaited(_audio.playDropSequence());

    try {
      await _sequenceController.forward(from: 0.0);
    } catch (_) {
      // Cancelled / skipped / disposed cleanly.
      return;
    }

    if (!mounted || _mode != _JarSceneMode.dropping) return;
    await _finishDropSequence();
  }

  Future<void> _finishDropSequence() async {
    _disposeFrozenPaper();
    final playFlourish = _pending75Flourish;
    setState(() {
      _mode = _JarSceneMode.confirmed;
      _pending75Flourish = false;
      _sequenceController.value = 1.0;
    });

    if (playFlourish && mounted) {
      setState(() => _isFlourishing75 = true);
      _vineFlourishController.reset();
      try {
        await _vineFlourishController.forward();
      } catch (_) {}
      if (mounted) {
        setState(() => _isFlourishing75 = false);
      }
    }
  }

  /// Opens a real saved note (from Pick a Blessing, Unpack Jar, or Open my note)
  /// using the reverse 1.42x timeline and optional `paper_unroll.wav`.
  Future<void> _openExistingNote(
    GratitudeNote chosen,
    List<GratitudeNote> jarNotes,
  ) async {
    if (_isSubmitting) return;
    final reducedMotion = _isReducedMotion(context);
    unawaited(_audio.stop());
    _disposeFrozenPaper();

    final backgroundStack =
        jarNotes.where((n) => n.id != chosen.id).toList(growable: false);

    if (reducedMotion) {
      setState(() {
        _mode = _JarSceneMode.reading;
        _activeNote = chosen;
        _animatingJarId = chosen.jarId;
        _animatingStackSnapshot = backgroundStack;
        _sequenceController.value = 0.0;
      });
      return;
    }

    // Prepare temporary in-memory paper image for the reverse unroll.
    ui.Image? preparedPaper;
    final loaded = _loadedAssets;
    if (loaded != null) {
      try {
        preparedPaper = await GratitudeJarPaperRenderer.renderToImage(
          blankPaper: loaded.blankPaper,
          noteText: chosen.note,
          paperColorCode: chosen.colorCode,
        );
      } catch (_) {
        preparedPaper?.dispose();
        preparedPaper = null;
      }
    }
    if (!mounted) {
      preparedPaper?.dispose();
      return;
    }

    setState(() {
      _frozenPaperImage = preparedPaper;
      _activeNote = chosen;
      _animatingJarId = chosen.jarId;
      _animatingStackSnapshot = backgroundStack;
      _playedUnrollSoundThisCycle = false;
      _mode = _JarSceneMode.retrieving;
    });

    _sequenceController.duration = const Duration(
      milliseconds: GratitudeJarTimeline.reverseDurationMs,
    );
    _sequenceController.value = 1.0;

    try {
      await _sequenceController.reverse(from: 1.0);
    } catch (_) {
      return;
    }

    if (!mounted || _mode != _JarSceneMode.retrieving) return;
    _disposeFrozenPaper();
    setState(() {
      _mode = _JarSceneMode.reading;
      _sequenceController.value = 0.0;
    });
  }

  Future<void> _pickRandomBlessing(List<GratitudeNote> notes) async {
    if (notes.isEmpty) return;
    final chosen = notes[math.Random().nextInt(notes.length)];
    await _openExistingNote(chosen, notes);
  }

  /// Replays the forward 5,500 ms drop visually for an already-saved note
  /// without writing to disk, changing count, or triggering milestones.
  Future<void> _returnOpenedNoteToJar() async {
    final note = _activeNote;
    if (note == null) {
      _exitToResting();
      return;
    }
    final reducedMotion = _isReducedMotion(context);
    unawaited(_audio.stop());

    if (reducedMotion) {
      _exitToResting();
      return;
    }

    ui.Image? preparedPaper;
    final loaded = _loadedAssets;
    if (loaded != null) {
      try {
        preparedPaper = await GratitudeJarPaperRenderer.renderToImage(
          blankPaper: loaded.blankPaper,
          noteText: note.note,
          paperColorCode: note.colorCode,
        );
      } catch (_) {
        preparedPaper?.dispose();
        preparedPaper = null;
      }
    }
    if (!mounted) {
      preparedPaper?.dispose();
      return;
    }

    setState(() {
      _frozenPaperImage = preparedPaper;
      _mode = _JarSceneMode.returning;
    });

    _sequenceController.duration = const Duration(
      milliseconds: GratitudeJarTimeline.totalDurationMs,
    );
    _sequenceController.value = 0.0;
    unawaited(_audio.playDropSequence());

    try {
      await _sequenceController.forward(from: 0.0);
    } catch (_) {
      return;
    }

    if (!mounted || _mode != _JarSceneMode.returning) return;
    _exitToResting();
  }

  void _skipActiveSequence() {
    unawaited(_audio.stop());
    if (_sequenceController.isAnimating) {
      _sequenceController.stop();
    }
    if (_mode == _JarSceneMode.dropping) {
      unawaited(_finishDropSequence());
    } else if (_mode == _JarSceneMode.retrieving) {
      _disposeFrozenPaper();
      setState(() {
        _mode = _JarSceneMode.reading;
        _sequenceController.value = 0.0;
      });
    } else if (_mode == _JarSceneMode.returning) {
      _exitToResting();
    }
  }

  void _handleBackNavigation() {
    if (_popping) return;
    if (_mode == _JarSceneMode.resting) {
      _popping = true;
      unawaited(_audio.stop());
      _disposeFrozenPaper();
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
      return;
    }
    // Any sub-mode returns cleanly to resting view (stopping audio/tickers).
    _exitToResting();
  }

  @override
  Widget build(BuildContext context) {
    // Release private paper image & stop tickers/audio immediately on app lock.
    ref.listen<bool>(appLockStateProvider, (_, isLocked) {
      if (isLocked) _handleInterruptOrLock();
    });
    // Sync audio mute state cleanly without rebuilding scene unnecessarily.
    ref.listen<bool>(gratitudeJarSoundEnabledProvider, (_, enabled) {
      _audio.setEnabled(enabled);
    });
    // Swap ONLY palette-specific sprites when palette changes.
    final palette = ref.watch(resolvedGratitudeJarPaletteProvider);
    if (_loadedAssets?.palette.id != palette.id &&
        _loadingPaletteId != palette.id) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_ensurePaletteLoaded(palette));
      });
    }

    final notesAsync = ref.watch(gratitudeNotesProvider);
    final activeSanctuaryId = ref.watch(activeSanctuaryIdProvider);
    final activeSanctuaryDef = ref.watch(activeSanctuaryThemeProvider);
    final custom = ref.watch(appCustomizationsProvider);
    final soundEnabled = ref.watch(gratitudeJarSoundEnabledProvider);
    final reducedMotion = _isReducedMotion(context);
    final tokens = activeSanctuaryDef.tokensFor(
      Theme.of(context).brightness == Brightness.dark,
    );

    return PopScope(
      canPop: _mode == _JarSceneMode.resting,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          unawaited(_audio.stop());
          _disposeFrozenPaper();
        } else {
          _handleBackNavigation();
        }
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFF5DFC2),
        resizeToAvoidBottomInset: false,
        body: notesAsync.when(
          loading: () => const Center(child: AppLoading()),
          error: (_, __) => SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Could not load your gratitude notes.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'JarBook',
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF492938),
                      ),
                    ),
                    const SizedBox(height: 14),
                    FilledButton(
                      onPressed: () => ref.invalidate(gratitudeNotesProvider),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            ),
          ),
          data: (allNotes) {
            final jars = ref.watch(gratitudeJarsProvider).value ??
                [
                  GratitudeJar(
                    id: 'jar_1',
                    name: 'Jar #1',
                    startDate: DateTime.now(),
                  ),
                ];
            final activeJar = jars.firstWhere(
              (j) => !j.isCompleted,
              orElse: () => jars.last,
            );
            final selectedId = ref.watch(selectedGratitudeJarIdProvider);
            final currentJar = jars.firstWhere(
              (j) => j.id == (_animatingJarId ?? selectedId),
              orElse: () => activeJar,
            );
            final jarNotes =
                allNotes.where((n) => n.jarId == currentJar.id).toList();
            final shelfJars =
                jars.where((j) => j.id != currentJar.id).toList();
            final stage = GratitudeMilestone.stageFor(
              jarNotes.length,
              currentJar.maxNotes,
            );
            final pct = GratitudeMilestone.flooredPercent(
              jarNotes.length,
              currentJar.maxNotes,
            );
            final permittedName = GratitudeMilestone.sanitizeEngravingName(
              ref.watch(sessionProvider).value?.displayName,
            );

            return LayoutBuilder(
              builder: (context, constraints) {
                final viewportSize = Size(
                  constraints.maxWidth,
                  constraints.maxHeight,
                );
                final safePad = MediaQuery.paddingOf(context);
                final viewInsetsBottom = MediaQuery.viewInsetsOf(context).bottom;
                final stageLayout = GratitudeJarStageLayout.compute(
                  viewportSize,
                  safePadding: safePad,
                );

                return Stack(
                  fit: StackFit.expand,
                  children: [
                    // 1. RepaintBoundary-isolated 60 fps layered jar & desk scene.
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: RepaintBoundary(
                        child: _buildAnimatedSceneCanvas(
                          jarNotes: jarNotes,
                          currentJar: currentJar,
                          safePad: safePad,
                          reducedMotion: reducedMotion,
                          liteMode: custom.effectiveLiteMode,
                          permittedName: permittedName,
                          sanctuaryId: activeSanctuaryId,
                          accentColor: tokens.primaryAccent,
                        ),
                      ),
                    ),

                    // 2. Top chrome bar (Back, Sound toggle, Shelf, Refresh, Info).
                    Positioned(
                      top: safePad.top + 8,
                      left: safePad.left + 12,
                      right: safePad.right + 12,
                      child: Directionality(
                        textDirection: TextDirection.ltr,
                        child: Row(
                          children: [
                            _CircleDeskButton(
                              tooltip: _mode == _JarSceneMode.resting
                                  ? 'Back'
                                  : 'Close',
                              icon: _mode == _JarSceneMode.resting
                                  ? Icons.arrow_back_rounded
                                  : Icons.close_rounded,
                              onPressed: _handleBackNavigation,
                            ),
                            const SizedBox(width: 8),
                            _CircleDeskButton(
                              key: const Key('jar_sound_toggle_button'),
                              tooltip:
                                  soundEnabled ? 'Mute sound' : 'Enable sound',
                              icon: soundEnabled
                                  ? Icons.volume_up_rounded
                                  : Icons.volume_off_rounded,
                              active: soundEnabled,
                              onPressed: () {
                                ref
                                    .read(
                                      gratitudeJarSoundEnabledProvider.notifier,
                                    )
                                    .toggle();
                              },
                            ),
                            const Spacer(),
                            if (shelfJars.isNotEmpty &&
                                _mode == _JarSceneMode.resting) ...[
                              _PillDeskChip(
                                icon: Icons.inventory_2_outlined,
                                label: 'Shelf (${shelfJars.length})',
                                onTap: () => _showJarShelfSheet(
                                  context,
                                  jars: jars,
                                  currentJar: currentJar,
                                  allNotes: allNotes,
                                ),
                              ),
                              const SizedBox(width: 6),
                            ],
                            if (_mode == _JarSceneMode.resting) ...[
                              _CircleDeskButton(
                                tooltip: 'Refresh Gratitude Notes',
                                icon: Icons.refresh_rounded,
                                onPressed: () =>
                                    ref.invalidate(gratitudeNotesProvider),
                              ),
                              const SizedBox(width: 6),
                              _CircleDeskButton(
                                tooltip: 'About Gratitude Jar',
                                icon: Icons.info_outline_rounded,
                                onPressed: () => _showAboutDialog(context),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),

                    // 3. Resting header metadata (Jar Name, real count, milestone badge).
                    if (_mode == _JarSceneMode.resting)
                      Positioned(
                        top: stageLayout.stageRect.top +
                            112.0 * stageLayout.scale,
                        left: safePad.left + 16,
                        right: safePad.right + 16,
                        child: _buildRestingMetaHeader(
                          currentJar: currentJar,
                          noteCount: jarNotes.length,
                          pct: pct,
                          stage: stage,
                          accentColor: palette.primary,
                        ),
                      ),

                    // 4. Interactive Jar hit-target in resting mode (tap to unpack, swipe to shake).
                    if (_mode == _JarSceneMode.resting)
                      Positioned.fromRect(
                        rect: stageLayout.designToViewportRect(
                          const Rect.fromLTWH(80, 265, 290, 350),
                        ),
                        child: GestureDetector(
                          behavior: HitTestBehavior.translucent,
                          onTap: jarNotes.isEmpty
                              ? _enterComposeMode
                              : () => _showNotesSheet(context, jarNotes),
                          onHorizontalDragEnd: (_) => _shakeJar(jarNotes),
                        ),
                      ),

                    // 5. Composing paper overlay (editable Flutter TextField + tone dots + Drop button).
                    if (_mode == _JarSceneMode.composing)
                      _buildComposingOverlay(
                        stageLayout: stageLayout,
                        safePad: safePad,
                        viewInsetsBottom: viewInsetsBottom,
                        palette: palette,
                      ),

                    // 6. Opened note full scrollable reader + Return to Jar button.
                    if (_mode == _JarSceneMode.reading && _activeNote != null)
                      _buildReadingOverlay(
                        stageLayout: stageLayout,
                        safePad: safePad,
                        palette: palette,
                        note: _activeNote!,
                      ),

                    // 7. Bottom controls for Resting / Animating / Confirmed states.
                    if (_mode == _JarSceneMode.resting)
                      Positioned(
                        left: safePad.left + 14,
                        right: safePad.right + 14,
                        bottom: safePad.bottom + 8,
                        child: _buildRestingBottomControls(
                          jarNotes: jarNotes,
                          palette: palette,
                        ),
                      ),

                    if (_mode == _JarSceneMode.dropping ||
                        _mode == _JarSceneMode.retrieving ||
                        _mode == _JarSceneMode.returning)
                      Positioned(
                        left: stageLayout.stageRect.left +
                            stageLayout.stageRect.width * 0.22,
                        width: stageLayout.stageRect.width * 0.56,
                        bottom: math.max(
                          safePad.bottom + 18,
                          viewportSize.height -
                              stageLayout.stageRect.bottom +
                              stageLayout.stageRect.height * 0.0835,
                        ),
                        child: SizedBox(
                          height: 48,
                          child: TextButton(
                            key: const Key('jar_skip_animation_button'),
                            style: TextButton.styleFrom(
                              backgroundColor: const Color(0xDFFFF9EC),
                              foregroundColor: const Color(0xFF583341),
                              shape: const StadiumBorder(),
                            ),
                            onPressed: _skipActiveSequence,
                            child: const Text(
                              'Skip',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),

                    if (_mode == _JarSceneMode.confirmed)
                      Positioned(
                        left: safePad.left + 20,
                        right: safePad.right + 20,
                        bottom: safePad.bottom + 14,
                        child: _buildConfirmedControls(
                          jarNotes: jarNotes,
                          palette: palette,
                        ),
                      ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _buildAnimatedSceneCanvas({
    required List<GratitudeNote> jarNotes,
    required GratitudeJar currentJar,
    required EdgeInsets safePad,
    required bool reducedMotion,
    required bool liteMode,
    required String? permittedName,
    required SanctuaryThemeId sanctuaryId,
    required Color accentColor,
  }) {
    final loaded = _loadedAssets;
    if (loaded == null) {
      // Lightweight fallback while PNG assets decode (~15 ms on cold open).
      return Container(
        key: const Key('gratitude_jar_canvas'),
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFBE9D0), Color(0xFFEED2B3)],
          ),
        ),
      );
    }

    return AnimatedBuilder(
      animation: Listenable.merge([
        _sequenceController,
        _shakeController,
        _vineFlourishController,
      ]),
      builder: (context, _) {
        final double ms;
        switch (_mode) {
          case _JarSceneMode.resting:
          case _JarSceneMode.composing:
          case _JarSceneMode.reading:
            ms = 0.0;
          case _JarSceneMode.confirmed:
            ms = GratitudeJarTimeline.totalDurationMs.toDouble();
          case _JarSceneMode.dropping:
          case _JarSceneMode.retrieving:
          case _JarSceneMode.returning:
            ms = _sequenceController.value *
                GratitudeJarTimeline.totalDurationMs;
        }

        final frame = _sampleFrame(ms);
        final isAnimatingOrConfirmed = _mode == _JarSceneMode.dropping ||
            _mode == _JarSceneMode.confirmed ||
            _mode == _JarSceneMode.retrieving ||
            _mode == _JarSceneMode.returning;

        // Use exact frozen snapshot during motion so the newly saved or opened
        // note never appears in both the moving path and the background stack.
        final List<GratitudeNote> painterNotes;
        if (isAnimatingOrConfirmed && _activeNote != null) {
          painterNotes = <GratitudeNote>[
            ..._animatingStackSnapshot,
            _activeNote!,
          ];
        } else if (_mode == _JarSceneMode.reading && _activeNote != null) {
          painterNotes = _animatingStackSnapshot;
        } else {
          painterNotes = jarNotes;
        }

        final showPaper = _mode == _JarSceneMode.composing ||
            _mode == _JarSceneMode.dropping ||
            _mode == _JarSceneMode.retrieving ||
            _mode == _JarSceneMode.returning;
        final hasMovingNote = isAnimatingOrConfirmed;
        final showConfirmation = _mode == _JarSceneMode.dropping ||
            _mode == _JarSceneMode.confirmed;

        final vineProgress = _isFlourishing75
            ? Curves.easeOutCubic.transform(_vineFlourishController.value)
            : 1.0;
        final crystalHighlight =
            _isFlourishing75 ? _vineFlourishController.value : 0.0;

        return CustomPaint(
          key: const Key('gratitude_jar_canvas'),
          size: Size.infinite,
          painter: GratitudeJarScenePainter(
            assets: loaded,
            frame: frame,
            notes: painterNotes,
            maxNotes: currentJar.maxNotes,
            writtenPaperImage: _frozenPaperImage,
            excludedNoteId: (hasMovingNote || _mode == _JarSceneMode.reading)
                ? _activeNote?.id
                : null,
            showPaper: showPaper,
            hasMovingNote: hasMovingNote,
            showConfirmation: showConfirmation,
            showHeader: true,
            safePadding: safePad,
            liteMode: liteMode,
            shakeProgress: reducedMotion ? 0.0 : _shakeController.value,
            shakeSeed: _shakeSeed,
            engravedName: permittedName,
            vineGrowthProgress: vineProgress,
            crystalHighlightProgress: crystalHighlight,
            sanctuaryId: sanctuaryId,
            paperColorCode: _mode == _JarSceneMode.composing
                ? _selectedPaperTone
                : (_activeNote?.colorCode ?? _selectedPaperTone),
            restingJarYOffset: _mode == _JarSceneMode.resting ? -66.0 : 0.0,
            restingJarScaleMultiplier:
                _mode == _JarSceneMode.resting ? 1.12 : 1.0,
            accentOverride: accentColor,
          ),
        );
      },
    );
  }

  Widget _buildRestingMetaHeader({
    required GratitudeJar currentJar,
    required int noteCount,
    required int pct,
    required GratitudeJarStage stage,
    required Color accentColor,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _promptRenameJar(context, currentJar),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  currentJar.name,
                  style: const TextStyle(
                    fontFamily: 'JarBook',
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF492938),
                  ),
                ),
                const SizedBox(width: 5),
                const Icon(
                  Icons.edit_outlined,
                  size: 14,
                  color: Color(0xFF7B5057),
                ),
              ],
            ),
          ),
        ),
        Text(
          '$noteCount / ${currentJar.maxNotes} blessings ($pct%) · '
          '${DiaryDateFormat.shortDate(currentJar.startDate)}'
          '${currentJar.endDate != null ? " → ${DiaryDateFormat.shortDate(currentJar.endDate!)}" : " → Present"}',
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: Color(0xFF6B4845),
          ),
        ),
        const SizedBox(height: 5),
        Container(
          key: const Key('jar_milestone_badge'),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          decoration: BoxDecoration(
            color: const Color(0xD9FFF9EC),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: accentColor.withValues(alpha: 0.45),
            ),
          ),
          child: Text(
            'Stage ${stage.percent}% · ${stage.label}',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: Color(0xFF492938),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildComposingOverlay({
    required GratitudeJarStageLayout stageLayout,
    required EdgeInsets safePad,
    required double viewInsetsBottom,
    required GratitudeJarPalette palette,
  }) {
    final keyboardOpen = viewInsetsBottom > 40.0;
    final paperRect = stageLayout.designToViewportRect(
      GratitudeJarStageLayout.restingPaperDesignRect,
    );
    final isFrozenForSave = _isSubmitting && _frozenPaperImage != null;

    // When the keyboard is closed, align the editable TextField directly onto
    // the painted 342 x 204 paper rect so the submit handoff has zero jump.
    if (!keyboardOpen) {
      final textDir =
          GratitudeJarTypography.detectParagraphDirection(_draftController.text);
      final fieldFontSize =
          (GratitudeJarTypography.containsUrduOrArabic(_draftController.text)
                  ? 22.0
                  : 26.0) *
              stageLayout.scale;

      return Stack(
        fit: StackFit.expand,
        children: [
          if (_loadedAssets == null && !isFrozenForSave)
            Positioned.fromRect(
              rect: paperRect,
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF8E6),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: const Color(0xFFC89852), width: 1.2),
                ),
              ),
            ),
          if (!isFrozenForSave)
            Positioned(
              left: paperRect.left + 20.0 * stageLayout.scale,
              top: paperRect.top + 64.0 * stageLayout.scale,
              width: paperRect.width - 40.0 * stageLayout.scale,
              height: paperRect.height - 76.0 * stageLayout.scale,
              child: Directionality(
                textDirection: textDir,
                child: TextField(
                  controller: _draftController,
                  focusNode: _draftFocusNode,
                  keyboardType: TextInputType.multiline,
                  maxLines: null,
                  expands: true,
                  textAlign: TextAlign.center,
                  textAlignVertical: TextAlignVertical.center,
                  cursorColor: palette.primary,
                  onTap: () {
                    if (!_draftFocusNode.hasFocus) {
                      _draftFocusNode.requestFocus();
                    }
                    SystemChannels.textInput.invokeMethod<void>('TextInput.show');
                  },
                  onChanged: (_) => setState(() {}),
                  style: GratitudeJarTypography.noteTextStyle(
                    text: _draftController.text,
                    fontSize: fieldFontSize.clamp(16.0, 28.0),
                    color: const Color(0xFF42293A),
                    height: 1.28,
                  ),
                  decoration: InputDecoration(
                    filled: false,
                    fillColor: Colors.transparent,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    isCollapsed: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 2,
                    ),
                    hintText: 'Write a moment you want to keep…',
                    hintStyle: TextStyle(
                      fontFamily: 'JarHand',
                      fontSize: (23.0 * stageLayout.scale).clamp(16.0, 25.0),
                      color: const Color(0xFF9C7B6E),
                    ),
                  ),
                ),
              ),
            ),

          // Tone chips, optional error banner, and rounded Drop into Jar button.
          Positioned(
            left: safePad.left + 16,
            right: safePad.right + 16,
            bottom: safePad.bottom + 14,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_saveError != null) _buildSaveErrorBanner(_saveError!),
                _buildToneSelectorRow(),
                const SizedBox(height: 10),
                _buildPrimaryDropButton(
                  palette: palette,
                  onPressed: _isSubmitting ? null : _submitDraft,
                ),
              ],
            ),
          ),
        ],
      );
    }

    // Keyboard open: keep warm illustrated paper, tone row, error banner, and
    // Drop into Jar button smoothly scrollable & reachable above the keyboard.
    return Positioned.fill(
      child: Padding(
        padding: EdgeInsets.only(
          top: safePad.top + 56,
          left: safePad.left + 16,
          right: safePad.right + 16,
          bottom: viewInsetsBottom + 12,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _PaperSurfaceCard(
                palette: palette,
                paperColorCode: _selectedPaperTone,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: 112,
                    maxHeight: 185,
                  ),
                  child: Directionality(
                    textDirection: GratitudeJarTypography.detectParagraphDirection(
                      _draftController.text,
                    ),
                    child: TextField(
                      controller: _draftController,
                      focusNode: _draftFocusNode,
                      keyboardType: TextInputType.multiline,
                      maxLines: null,
                      textAlign: TextAlign.center,
                      cursorColor: palette.primary,
                      onTap: () {
                        if (!_draftFocusNode.hasFocus) {
                          _draftFocusNode.requestFocus();
                        }
                        SystemChannels.textInput
                            .invokeMethod<void>('TextInput.show');
                      },
                      onChanged: (_) => setState(() {}),
                      style: GratitudeJarTypography.noteTextStyle(
                        text: _draftController.text,
                        fontSize: GratitudeJarTypography.containsUrduOrArabic(
                          _draftController.text,
                        )
                            ? 20
                            : 24,
                        color: const Color(0xFF42293A),
                        height: 1.32,
                      ),
                      decoration: const InputDecoration(
                        filled: false,
                        fillColor: Colors.transparent,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        hintText: 'Write a moment you want to keep…',
                        hintStyle: TextStyle(
                          fontFamily: 'JarHand',
                          fontSize: 22,
                          color: Color(0xFF9C7B6E),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (_saveError != null) ...[
                const SizedBox(height: 8),
                _buildSaveErrorBanner(_saveError!),
              ],
              const SizedBox(height: 10),
              _buildToneSelectorRow(),
              const SizedBox(height: 10),
              _buildPrimaryDropButton(
                palette: palette,
                onPressed: _isSubmitting ? null : _submitDraft,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildReadingOverlay({
    required GratitudeJarStageLayout stageLayout,
    required EdgeInsets safePad,
    required GratitudeJarPalette palette,
    required GratitudeNote note,
  }) {
    final textDir = GratitudeJarTypography.detectParagraphDirection(note.note);
    final isUrdu = GratitudeJarTypography.containsUrduOrArabic(note.note);

    return Positioned.fill(
      child: Padding(
        padding: EdgeInsets.only(
          top: stageLayout.stageRect.top + 118.0 * stageLayout.scale,
          left: safePad.left + 20,
          right: safePad.right + 20,
          bottom: safePad.bottom + 18,
        ),
        child: Column(
          children: [
            Flexible(
              child: _PaperSurfaceCard(
                palette: palette,
                paperColorCode: note.colorCode,
                subtitle: DiaryDateFormat.longDate(note.createdAt),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: 110,
                    maxHeight: 280,
                  ),
                  child: SingleChildScrollView(
                    child: Directionality(
                      textDirection: textDir,
                      child: SelectableText(
                        note.note,
                        textAlign: TextAlign.center,
                        style: GratitudeJarTypography.noteTextStyle(
                          text: note.note,
                          fontSize: isUrdu ? 21 : 25,
                          color: const Color(0xFF42293A),
                          height: 1.38,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const Spacer(),
            SizedBox(
              width: math.min(260, stageLayout.stageRect.width * 0.68),
              height: 50,
              child: FilledButton(
                key: const Key('jar_return_to_jar_button'),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF422B47),
                  foregroundColor: const Color(0xFFFFFAF3),
                  shape: const StadiumBorder(),
                  elevation: 3,
                ),
                onPressed: _returnOpenedNoteToJar,
                child: const Text(
                  'Return to Jar',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSaveErrorBanner(String message) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xF2FFF1F0),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFD9534F)),
      ),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: Color(0xFFB42318),
        ),
      ),
    );
  }

  Widget _buildToneSelectorRow() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xD9FFF9EC),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0x448D5841)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Ribbon:',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: Color(0xFF6B4845),
              ),
            ),
            const SizedBox(width: 8),
            for (final opt in _jarRibbonStyles) ...[
              Tooltip(
                message: opt.$2,
                child: GestureDetector(
                  key: Key('jar_ribbon_color_${opt.$1.toRadixString(16)}'),
                  onTap: () => setState(() => _selectedPaperTone = opt.$1),
                  child: Container(
                    width: 24,
                    height: 24,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: opt.$3,
                      border: Border.all(
                        color: opt.$1 == _selectedPaperTone
                            ? const Color(0xFF422B47)
                            : opt.$4,
                        width: opt.$1 == _selectedPaperTone ? 2.4 : 1.3,
                      ),
                    ),
                    child: opt.$1 == _selectedPaperTone
                        ? const Icon(
                            Icons.check_rounded,
                            size: 13,
                            color: Colors.white,
                          )
                        : null,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPrimaryDropButton({
    required GratitudeJarPalette palette,
    required VoidCallback? onPressed,
  }) {
    final hasText = _draftController.text.trim().isNotEmpty;
    return SizedBox(
      width: 248,
      height: 50,
      child: ElevatedButton(
        key: const Key('jar_roll_and_drop_button'),
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF422B47),
          foregroundColor: const Color(0xFFFFFAF3),
          disabledBackgroundColor: const Color(0x99422B47),
          disabledForegroundColor: const Color(0xCCFFFAF3),
          elevation: 4,
          shadowColor: const Color(0x55704636),
          shape: const StadiumBorder(),
        ),
        onPressed: (hasText && !_isSubmitting) ? onPressed : null,
        child: _isSubmitting
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: Color(0xFFFFFAF3),
                ),
              )
            : Text(
                _saveError != null ? 'Retry Drop into Jar' : 'Drop into Jar',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
      ),
    );
  }

  Widget _buildRestingBottomControls({
    required List<GratitudeNote> jarNotes,
    required GratitudeJarPalette palette,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 6,
          children: [
            _PillDeskChip(
              icon: Icons.vibration_rounded,
              label: 'Shake Jar',
              enabled: jarNotes.isNotEmpty,
              onTap: () => _shakeJar(jarNotes),
            ),
            _PillDeskChip(
              icon: Icons.auto_awesome_rounded,
              label: 'Pick a Blessing',
              enabled: jarNotes.isNotEmpty,
              onTap: () => _pickRandomBlessing(jarNotes),
            ),
            _PillDeskChip(
              icon: Icons.visibility_outlined,
              label: 'Unpack Jar',
              enabled: jarNotes.isNotEmpty,
              onTap: () => _showNotesSheet(context, jarNotes),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: 248,
          height: 50,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF422B47),
              foregroundColor: const Color(0xFFFFFAF3),
              elevation: 4,
              shadowColor: const Color(0x55704636),
              shape: const StadiumBorder(),
            ),
            icon: const Icon(Icons.edit_note_rounded, size: 20),
            label: const Text(
              'Drop a Note',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            onPressed: _enterComposeMode,
          ),
        ),
      ],
    );
  }

  Widget _buildConfirmedControls({
    required List<GratitudeNote> jarNotes,
    required GratitudeJarPalette palette,
  }) {
    final activeNote = _activeNote;
    return Semantics(
      liveRegion: true,
      label: 'A little moment, safely kept.',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_loadedAssets == null)
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: Text(
                'A little moment, safely kept.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'JarHand',
                  fontSize: 26,
                  color: Color(0xFF573542),
                ),
              ),
            ),
          if (_pendingRolloverSwitch)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xE6FFF9EC),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: const Color(0xFFD4AF37)),
            ),
            child: const Text(
              'Jar complete! A fresh new jar is ready when you continue.',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Color(0xFF492938),
              ),
            ),
          ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (activeNote != null) ...[
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: ElevatedButton(
                    key: const Key('jar_open_my_note_button'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF422B47),
                      foregroundColor: const Color(0xFFFFFAF3),
                      shape: const StadiumBorder(),
                      elevation: 3,
                    ),
                    onPressed: () => _openExistingNote(activeNote, jarNotes),
                    child: const Text(
                      'Open my note',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
            ],
            SizedBox(
              height: 48,
              child: OutlinedButton(
                key: const Key('jar_done_confirmed_button'),
                style: OutlinedButton.styleFrom(
                  backgroundColor: const Color(0xE0FFF9EC),
                  foregroundColor: const Color(0xFF492938),
                  side: const BorderSide(color: Color(0x66492938)),
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                ),
                onPressed: _exitToResting,
                child: const Text(
                  'Done',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ),
      ],
      ),
    );
  }

  void _showNotesSheet(BuildContext context, List<GratitudeNote> notes) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFFFF8EC),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.72,
          minChildSize: 0.42,
          maxChildSize: 0.94,
          expand: false,
          builder: (ctx, scrollController) {
            return Column(
              children: [
                const SizedBox(height: 12),
                Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0x556B4845),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 12, 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Your Jar of Blessings (${notes.length})',
                        style: const TextStyle(
                          fontFamily: 'JarBook',
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF492938),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, color: Color(0xFF492938)),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: Color(0x33C89852)),
                Expanded(
                  child: ListView.builder(
                    controller: scrollController,
                    padding: const EdgeInsets.all(16),
                    itemCount: notes.length,
                    itemBuilder: (ctx, i) {
                      final note = notes[i];
                      final dir = GratitudeJarTypography.detectParagraphDirection(
                        note.note,
                      );
                      final isUrdu =
                          GratitudeJarTypography.containsUrduOrArabic(note.note);

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Material(
                          color: Color.lerp(
                            const Color(0xFFFFF9EA),
                            Color(note.colorCode),
                            note.colorCode == 0xFFE5A93C ? 0.04 : 0.14,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                            side: const BorderSide(
                              color: Color(0xFFC89852),
                              width: 1.0,
                            ),
                          ),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () {
                              Navigator.pop(ctx);
                              _openExistingNote(note, notes);
                            },
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(16, 12, 8, 14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        DateFormatters.entryHeader(
                                          note.createdAt,
                                        ),
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFF8D5841),
                                        ),
                                      ),
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.auto_stories_outlined,
                                            size: 16,
                                            color: Color(0xFF8D5841),
                                          ),
                                          IconButton(
                                            icon: const Icon(
                                              Icons.delete_outline,
                                              size: 17,
                                              color: Color(0xFF7B4B44),
                                            ),
                                            visualDensity: VisualDensity.compact,
                                            tooltip: 'Delete note',
                                            onPressed: () async {
                                              await ref
                                                  .read(
                                                    gratitudeNotesProvider
                                                        .notifier,
                                                  )
                                                  .deleteNote(note.id);
                                              if (ctx.mounted) {
                                                Navigator.pop(ctx);
                                              }
                                            },
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Directionality(
                                    textDirection: dir,
                                    child: Text(
                                      note.note,
                                      style:
                                          GratitudeJarTypography.noteTextStyle(
                                        text: note.note,
                                        fontSize: isUrdu ? 18 : 20,
                                        color: const Color(0xFF42293A),
                                        height: 1.38,
                                      ),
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
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showJarShelfSheet(
    BuildContext context, {
    required List<GratitudeJar> jars,
    required GratitudeJar currentJar,
    required List<GratitudeNote> allNotes,
  }) {
    final palette = ref.read(resolvedGratitudeJarPaletteProvider);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFFFFF8EC),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Jar Shelf',
                style: TextStyle(
                  fontFamily: 'JarBook',
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF492938),
                ),
              ),
              const SizedBox(height: 12),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: jars.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (ctx, i) {
                    final jar = jars[i];
                    final count =
                        allNotes.where((n) => n.jarId == jar.id).length;
                    final isCurrent = jar.id == currentJar.id;
                    return ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(
                          color: isCurrent
                              ? palette.primary
                              : const Color(0x44C89852),
                          width: isCurrent ? 1.8 : 1.0,
                        ),
                      ),
                      tileColor: const Color(0xFFFFFDF7),
                      leading: Image.asset(
                        palette.iconAssetPath,
                        width: 38,
                        height: 38,
                        errorBuilder: (_, __, ___) => Icon(
                          jar.isCompleted
                              ? Icons.inventory_2_rounded
                              : Icons.local_florist_outlined,
                          color: palette.primary,
                        ),
                      ),
                      title: Text(
                        jar.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF492938),
                        ),
                      ),
                      subtitle: Text(
                        '$count / ${jar.maxNotes} blessings · '
                        '${DiaryDateFormat.shortDate(jar.startDate)}'
                        '${jar.endDate != null ? " → ${DiaryDateFormat.shortDate(jar.endDate!)}" : ""}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      trailing: jar.isCompleted
                          ? const Chip(
                              label: Text('Sealed', style: TextStyle(fontSize: 11)),
                              visualDensity: VisualDensity.compact,
                            )
                          : isCurrent
                              ? const Icon(Icons.check_circle, color: Color(0xFF422B47))
                              : null,
                      onTap: () {
                        ref
                            .read(selectedGratitudeJarIdProvider.notifier)
                            .select(jar.id);
                        Navigator.pop(ctx);
                      },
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

  void _showAboutDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFFFFF8EC),
        title: const Text(
          'About the Gratitude Jar',
          style: TextStyle(
            fontFamily: 'JarBook',
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: Color(0xFF492938),
          ),
        ),
        content: const Text(
          'The Gratitude Jar is your private sanctuary for small moments of joy. '
          'Every note is saved safely offline on your device before it curls into a ribbon-tied scroll and settles inside your glass jar.\n\n'
          'Tap Pick a Blessing or Unpack Jar whenever you want to unroll and revisit a memory.',
          style: TextStyle(fontSize: 13.5, height: 1.5, color: Color(0xFF42293A)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Understood'),
          ),
        ],
      ),
    );
  }

  Future<void> _promptRenameJar(BuildContext context, GratitudeJar jar) async {
    final controller = TextEditingController(text: jar.name);
    final nextName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFFFFF8EC),
        title: const Text('Name This Jar'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'e.g., 2026 Blessings'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (nextName != null && nextName.trim().isNotEmpty) {
      await ref.read(gratitudeJarsProvider.notifier).renameJar(jar.id, nextName);
    }
  }
}

class _CircleDeskButton extends StatelessWidget {
  const _CircleDeskButton({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.active = false,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: active ? const Color(0xE8FFF7EA) : const Color(0xBFFFF7EA),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(icon, size: 20, color: const Color(0xFF492938)),
          ),
        ),
      ),
    );
  }
}

class _PillDeskChip extends StatelessWidget {
  const _PillDeskChip({
    required this.icon,
    required this.label,
    required this.onTap,
    this.enabled = true,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1.0 : 0.45,
      child: Material(
        color: const Color(0xD9FFF9EC),
        shape: const StadiumBorder(
          side: BorderSide(color: Color(0x448D5841)),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: enabled ? onTap : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 15, color: const Color(0xFF583341)),
                const SizedBox(width: 5),
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF492938),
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

/// Reusable warm paper card backed by the supplied `<palette>_paper.png`
/// artwork (used for keyboard-elevated composing and full scrollable note reading).
class _PaperSurfaceCard extends StatelessWidget {
  const _PaperSurfaceCard({
    required this.palette,
    required this.paperColorCode,
    required this.child,
    this.subtitle,
  });

  final GratitudeJarPalette palette;
  final int paperColorCode;
  final Widget child;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final wash = GratitudeJarPaperRenderer.toneWashForCode(paperColorCode);
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8E6),
        borderRadius: BorderRadius.circular(8),
        boxShadow: const [
          BoxShadow(
            color: Color(0x38492516),
            blurRadius: 14,
            offset: Offset(0, 6),
          ),
        ],
        image: DecorationImage(
          image: AssetImage(palette.paperAssetPath),
          fit: BoxFit.fill,
        ),
      ),
      child: Container(
        decoration: BoxDecoration(
          color: wash ?? Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        padding: const EdgeInsets.fromLTRB(22, 42, 22, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              (subtitle ?? 'A LITTLE MEMORY').toUpperCase(),
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                letterSpacing: 1.9,
                color: Color(0xFF8D5841),
              ),
            ),
            const SizedBox(height: 10),
            child,
          ],
        ),
      ),
    );
  }
}
