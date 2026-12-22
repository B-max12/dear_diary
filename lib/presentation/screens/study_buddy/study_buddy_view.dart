import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme_engine/sanctuary_theme_provider.dart';
import '../../../domain/entities/app_customizations.dart';
import '../../../domain/entities/study_buddy_session.dart';
import '../../../services/study_buddy/bunbun_rig.dart';
import '../../../services/study_buddy/study_buddy_controller.dart';
import '../../providers/customization_providers.dart';
import '../../widgets/bunbun_room_painter.dart';

/// Full-height interactive BunBun Study Buddy scene powered by the 30 fps
/// articulated [BunBunRig] and 4 illustrated room skins (`meadow`, `jade`,
/// `lilac`, `amber`) with zero network dependency.
class StudyBuddyView extends ConsumerStatefulWidget {
  const StudyBuddyView({
    super.key,
    this.topOverlayInset = 0.0,
  });

  /// Reserved height below top SafeArea for the overlaid Alarm / Study Buddy switcher.
  final double topOverlayInset;

  @override
  ConsumerState<StudyBuddyView> createState() => _StudyBuddyViewState();
}

class _StudyBuddyViewState extends ConsumerState<StudyBuddyView>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final Ticker _ticker;
  final ValueNotifier<double> _sceneClockSec = ValueNotifier<double>(0.0);
  final BunBunAudioPlayer _audio = BunBunAudioPlayer();

  BunBunLoadedScene? _loadedScene;
  String? _loadingSkin;
  int _loadGeneration = 0;

  // Visual state tracking (independent of 1s countdown updates)
  StudyBuddyState? _lastVisualState;
  BunBunBreakActivity? _lastBreakActivity;
  double _stateEnteredClockSec = 0.0;
  double _pausedFrozenClipSec = 0.0;
  int _lastPageSoundCycle = -1;
  bool _playingHighHit = false;
  double _highHitStartedSec = 0.0;
  bool _highFiveTapLock = false;
  Timer? _highHitTimer;

  int _selectedPresetMinutes = 30;
  Duration? _lastTickElapsed;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ticker = createTicker(_onTick)..start();
  }

  @override
  void dispose() {
    _highHitTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    _sceneClockSec.dispose();
    _loadedScene?.dispose();
    _loadedScene = null;
    unawaited(_audio.dispose());
    super.dispose();
  }

  void _onTick(Duration elapsed) {
    final prev = _lastTickElapsed;
    _lastTickElapsed = elapsed;
    if (prev == null) return;
    final dt = (elapsed - prev).inMicroseconds / 1000000.0;
    if (dt <= 0 || dt > 0.25) return;

    final nextSec = _sceneClockSec.value + dt;
    _sceneClockSec.value = nextSec;

    // Trigger page.wav once at 2.89s of each 4s desk cycle during active focus.
    final session = ref.read(studyBuddyProvider);
    if (session.state == StudyBuddyState.running && _audio.isEnabled) {
      final clipSec = math.max(0.0, nextSec - _stateEnteredClockSec);
      final cycle = (clipSec / 4.0).floor();
      final inCycle = clipSec - cycle * 4.0;
      if (inCycle >= 2.89 && cycle > _lastPageSoundCycle) {
        _lastPageSoundCycle = cycle;
        unawaited(_audio.playCue('page.wav'));
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      unawaited(_audio.stop());
    } else if (state == AppLifecycleState.resumed) {
      // Skip missed page sounds on resume
      final clipSec = math.max(0.0, _sceneClockSec.value - _stateEnteredClockSec);
      _lastPageSoundCycle = (clipSec / 4.0).floor();
      ref.read(studyBuddyProvider.notifier).reconcileNow();
    }
  }

  Future<void> _ensureSkinLoaded(String skinId) async {
    if (_loadedScene?.spec.id == skinId || _loadingSkin == skinId) return;
    _loadingSkin = skinId;
    final gen = ++_loadGeneration;
    try {
      final loaded = await BunBunLoadedScene.load(skinId);
      if (!mounted || gen != _loadGeneration) {
        loaded.dispose();
        return;
      }
      final previous = _loadedScene;
      setState(() {
        _loadedScene = loaded;
        _loadingSkin = null;
      });
      previous?.dispose();
    } catch (_) {
      if (mounted && gen == _loadGeneration) {
        _loadingSkin = null;
      }
    }
  }

  void _syncVisualState(StudyBuddySession session) {
    final now = _sceneClockSec.value;
    if (_lastVisualState != session.state ||
        (session.state == StudyBuddyState.breakTime &&
            _lastBreakActivity != session.breakActivity)) {
      final prev = _lastVisualState;
      _lastVisualState = session.state;
      _lastBreakActivity = session.breakActivity;

      if (session.state == StudyBuddyState.paused &&
          prev == StudyBuddyState.running) {
        _pausedFrozenClipSec = math.max(0.0, now - _stateEnteredClockSec);
      } else if (session.state == StudyBuddyState.running &&
          prev == StudyBuddyState.paused) {
        _stateEnteredClockSec = now - _pausedFrozenClipSec;
        _lastPageSoundCycle = (_pausedFrozenClipSec / 4.0).floor();
      } else {
        _stateEnteredClockSec = now;
        _lastPageSoundCycle = -1;
      }

      if (session.state != StudyBuddyState.completed) {
        _playingHighHit = false;
        _highFiveTapLock = false;
      }

      // Play short opt-in cues on genuine foreground transitions
      if (prev != null && _audio.isEnabled) {
        if (session.state == StudyBuddyState.awake) {
          unawaited(_audio.playCue('wake.wav'));
        } else if (session.state == StudyBuddyState.running &&
            prev != StudyBuddyState.paused) {
          unawaited(_audio.playCue('start.wav'));
        } else if (session.state == StudyBuddyState.completed) {
          unawaited(_audio.playCue('finish.wav'));
        } else if (session.state == StudyBuddyState.breakTime &&
            session.breakActivity == BunBunBreakActivity.listeningToMusic) {
          unawaited(_audio.playCue('music.wav'));
        }
      }
    }
  }

  bool _isReducedMotion(BuildContext context, AppCustomizations custom) {
    return MediaQuery.disableAnimationsOf(context) ||
        custom.liteMode == LiteModeSetting.manual;
  }

  Future<void> _handleHighFiveTap(StudyBuddyNotifier notifier, bool reduced) async {
    if (_highFiveTapLock) return;
    _highFiveTapLock = true;
    HapticFeedback.mediumImpact();
    unawaited(_audio.playCue('high.wav'));
    if (!reduced) {
      setState(() {
        _playingHighHit = true;
        _highHitStartedSec = _sceneClockSec.value;
      });
      _highHitTimer?.cancel();
      _highHitTimer = Timer(const Duration(milliseconds: 1250), () {
        if (mounted) {
          setState(() => _playingHighHit = false);
        }
      });
    }
    await notifier.tapHighFive();
  }

  Future<void> _confirmStopSession(StudyBuddyNotifier notifier, BunBunRoomSpec spec) async {
    final endNow = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFFFFF9E8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          'End this session?',
          style: TextStyle(
            fontFamily: 'BunNunito',
            fontWeight: FontWeight.w700,
            color: spec.ink,
          ),
        ),
        content: Text(
          'You can always come back when you\'re ready.',
          style: TextStyle(color: spec.ink.withValues(alpha: 0.82)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep going'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: spec.main,
              foregroundColor: const Color(0xFFFFF9E4),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('End now'),
          ),
        ],
      ),
    );
    if (endNow == true && mounted) {
      unawaited(_audio.playCue('touch.wav'));
      await notifier.cancelSession();
    }
  }

  Future<void> _showCustomDurationDialog(BunBunRoomSpec spec) async {
    final minsCtrl = TextEditingController(text: '25');
    String? err;
    final picked = await showDialog<Duration>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFFFFF9E8),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Text(
            'Custom Study Time',
            style: TextStyle(
              fontFamily: 'BunNunito',
              fontWeight: FontWeight.w700,
              color: spec.ink,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Enter focus minutes (1 – 240):',
                style: TextStyle(color: spec.ink.withValues(alpha: 0.85)),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('bunbun_custom_minutes_field'),
                controller: minsCtrl,
                keyboardType: TextInputType.number,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: 'Minutes',
                  suffixText: 'min',
                  errorText: err,
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              key: const Key('bunbun_custom_confirm_button'),
              style: FilledButton.styleFrom(
                backgroundColor: spec.main,
                foregroundColor: const Color(0xFFFFF9E4),
              ),
              onPressed: () {
                final parsed = int.tryParse(minsCtrl.text.trim());
                if (parsed == null) {
                  setDialogState(
                    () => err = 'Enter a whole number of minutes.',
                  );
                  return;
                }
                final dur = Duration(minutes: parsed);
                final vErr = StudyBuddyNotifier.validateCustomDuration(dur);
                if (vErr != null) {
                  setDialogState(() => err = vErr);
                  return;
                }
                Navigator.of(ctx).pop(dur);
              },
              child: const Text('Start focus'),
            ),
          ],
        ),
      ),
    );
    minsCtrl.dispose();
    if (picked != null && mounted) {
      setState(() => _selectedPresetMinutes = picked.inMinutes);
      await ref.read(studyBuddyProvider.notifier).startSession(picked);
    }
  }

  Future<void> _showRoomPickerSheet(BunBunRoomSpec activeSpec) async {
    final currentPref = ref.read(bunBunRoomPreferenceProvider);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFFFFF9E7),
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Choose a room',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'BunNunito',
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF463622),
                ),
              ),
              const SizedBox(height: 10),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: currentPref == null
                        ? activeSpec.main
                        : const Color(0xFFD9BB8C),
                    width: currentPref == null ? 2 : 1,
                  ),
                ),
                tileColor: currentPref == null
                    ? activeSpec.light.withValues(alpha: 0.65)
                    : const Color(0xFFFFF4DC),
                leading: Icon(Icons.auto_awesome_rounded, color: activeSpec.main),
                title: const Text(
                  'Follow app theme',
                  style: TextStyle(
                    fontFamily: 'BunNunito',
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF463622),
                  ),
                ),
                subtitle: const Text(
                  'Automatically match your active Dear Diary UI',
                  style: TextStyle(fontSize: 12, color: Color(0xFF735637)),
                ),
                trailing: currentPref == null
                    ? Icon(Icons.check_circle_rounded, color: activeSpec.main)
                    : null,
                onTap: () {
                  ref.read(bunBunRoomPreferenceProvider.notifier).setRoom(null);
                  Navigator.of(ctx).pop();
                },
              ),
              const SizedBox(height: 12),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.55,
                children: [
                  for (final room in BunBunRoomSpec.all)
                    Builder(
                      builder: (_) {
                        final selected = currentPref == room.id;
                        return InkWell(
                          key: Key('bunbun_room_choice_${room.id}'),
                          borderRadius: BorderRadius.circular(18),
                          onTap: () {
                            ref
                                .read(bunBunRoomPreferenceProvider.notifier)
                                .setRoom(room.id);
                            Navigator.of(ctx).pop();
                          },
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: selected
                                    ? room.main
                                    : const Color(0xFFD9BB8C),
                                width: selected ? 2.6 : 1.1,
                              ),
                              color: room.light,
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                Image.asset(
                                  room.bedAsset,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) =>
                                      ColoredBox(color: room.soft),
                                ),
                                Align(
                                  alignment: Alignment.bottomCenter,
                                  child: Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 6,
                                    ),
                                    color: selected
                                        ? room.main
                                        : const Color(0xEEF6E6C9),
                                    child: Text(
                                      room.title,
                                      textAlign: TextAlign.center,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: 'BunNunito',
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: selected
                                            ? const Color(0xFFFFF9E4)
                                            : const Color(0xFF463622),
                                      ),
                                    ),
                                  ),
                                ),
                                if (selected)
                                  Positioned(
                                    top: 6,
                                    right: 6,
                                    child: CircleAvatar(
                                      radius: 12,
                                      backgroundColor: room.main,
                                      child: const Icon(
                                        Icons.check_rounded,
                                        size: 15,
                                        color: Colors.white,
                                      ),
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
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(studyBuddyProvider);
    final notifier = ref.read(studyBuddyProvider.notifier);
    final sanctuaryDef = ref.watch(activeSanctuaryThemeProvider);
    final atmosphere = ref.watch(sanctuaryAtmosphereProvider);
    final custom = ref.watch(appCustomizationsProvider);
    final roomSpec = ref.watch(resolvedBunBunRoomSpecProvider);
    final soundEnabled = ref.watch(bunBunSoundEnabledProvider);
    _audio.setEnabled(soundEnabled);

    final isNight = atmosphere.resolveIsNight(
      Theme.of(context).brightness,
      DateTime.now(),
    );
    final reducedMotion = _isReducedMotion(context, custom);

    _syncVisualState(session);
    if (_loadedScene?.spec.id != roomSpec.id && _loadingSkin != roomSpec.id) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_ensureSkinLoaded(roomSpec.id));
      });
    }

    final safePad = MediaQuery.paddingOf(context);
    final topHeaderClearance = safePad.top + widget.topOverlayInset;
    final showHighFivePaw = session.qualifiesForHighFive &&
        !session.highFiveTapped &&
        !_playingHighHit;

    return TickerMode(
      enabled: !reducedMotion,
      child: LayoutBuilder(
        key: const Key('study_buddy_root'),
        builder: (context, constraints) {
          final viewport = Size(constraints.maxWidth, constraints.maxHeight);
          final stageScale = math.min(
            viewport.width / 432.0,
            viewport.height / 864.0,
          );
          final stageW = 432.0 * stageScale;
          final stageH = 864.0 * stageScale;
          final stageLeft = (viewport.width - stageW) * 0.5;
          final stageTop = (viewport.height - stageH) * 0.5;

          // Exact paw hit rectangle in viewport coordinates matching scene.js (209,286,210,283)
          final pawRect = Rect.fromLTWH(
            stageLeft + 209.0 * stageScale,
            stageTop + 286.0 * stageScale,
            210.0 * stageScale,
            283.0 * stageScale,
          );

          return Stack(
            fit: StackFit.expand,
            children: [
              // 1. Full-bleed illustrated BunBun room & 30fps articulated rig canvas
              RepaintBoundary(
                child: GestureDetector(
                  key: const Key('bunbun_room_tap_target'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    if (session.state == StudyBuddyState.sleeping) {
                      HapticFeedback.lightImpact();
                      unawaited(_audio.playCue('wake.wav'));
                      notifier.wakeUp();
                    } else if (showHighFivePaw) {
                      unawaited(_handleHighFiveTap(notifier, reducedMotion));
                    }
                  },
                  child: _loadedScene != null
                      ? CustomPaint(
                          key: const Key('bunbun_room_canvas'),
                          size: Size.infinite,
                          painter: _BunBunKitScenePainter(
                            scene: _loadedScene!,
                            session: session,
                            clockListenable: _sceneClockSec,
                            stateEnteredSec: _stateEnteredClockSec,
                            pausedClipSec: _pausedFrozenClipSec,
                            playingHighHit: _playingHighHit,
                            highHitStartedSec: _highHitStartedSec,
                            isNight: isNight,
                            reducedMotion: reducedMotion,
                          ),
                        )
                      : CustomPaint(
                          key: const Key('bunbun_room_canvas'),
                          size: Size.infinite,
                          painter: BunBunRoomPainter(
                            state: session.state,
                            sanctuaryId: sanctuaryDef.id,
                            isDark: isNight,
                            breakActivity: session.breakActivity,
                            showHighFivePaw: session.qualifiesForHighFive,
                            highFiveTapped: session.highFiveTapped,
                            animPhase: 0.0,
                            reducedMotion: reducedMotion,
                            accentOverride: roomSpec.main,
                          ),
                        ),
                ),
              ),

              // 2. Top-left & top-right quick room palette + sound buttons
              Positioned(
                top: topHeaderClearance + 8,
                left: safePad.left + 14,
                right: safePad.right + 14,
                child: Row(
                  children: [
                    _BunBunCircleIconButton(
                      key: const Key('bunbun_sound_toggle'),
                      icon: soundEnabled
                          ? Icons.volume_up_rounded
                          : Icons.volume_off_rounded,
                      tooltip: soundEnabled ? 'Mute sounds' : 'Enable sounds',
                      inkColor: roomSpec.dark,
                      onTap: () {
                        ref
                            .read(bunBunSoundEnabledProvider.notifier)
                            .toggle();
                      },
                    ),
                    const Spacer(),
                    if (session.completedSessionsCount > 0) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xAA442E1E),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: const Color(0x78FFF3C5)),
                        ),
                        child: Text(
                          '⭐ ${session.completedSessionsCount}',
                          style: const TextStyle(
                            fontFamily: 'BunNunito',
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFFFFF9E4),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    _BunBunCircleIconButton(
                      key: const Key('bunbun_room_picker_button'),
                      icon: Icons.palette_outlined,
                      tooltip: 'Choose room',
                      inkColor: roomSpec.dark,
                      onTap: () => _showRoomPickerSheet(roomSpec),
                    ),
                  ],
                ),
              ),

              // 3. Ivory speech bubble above BunBun
              Positioned(
                top: topHeaderClearance + 58,
                left: safePad.left + 22,
                right: safePad.right + 22,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 340),
                    child: _BunBunSpeechBubble(
                      headline: _bubbleHeadline(session, _playingHighHit),
                      subtitle: _bubbleSubtitle(session, _playingHighHit),
                      inkColor: roomSpec.ink,
                    ),
                  ),
                ),
              ),

              // 4. Dedicated accessible High-Five paw hotspot aligned to rig paw
              if (showHighFivePaw)
                Positioned.fromRect(
                  rect: pawRect,
                  child: Semantics(
                    button: true,
                    label: 'High five BunBun',
                    child: InkWell(
                      key: const Key('bunbun_high_five_paw'),
                      borderRadius: BorderRadius.circular(999),
                      onTap: () =>
                          _handleHighFiveTap(notifier, reducedMotion),
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),

              // 5. Responsive bottom controls dock (safe-area + landscape scrollable)
              Positioned(
                left: safePad.left + 16,
                right: safePad.right + 16,
                bottom: safePad.bottom + 14,
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: 360,
                      maxHeight: math.max(180.0, viewport.height * 0.44),
                    ),
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (session.isActiveSession &&
                              session.alertStatusNote != null) ...[
                            Container(
                              key: const Key('bunbun_alert_denied_banner'),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              margin: const EdgeInsets.only(bottom: 10),
                              decoration: BoxDecoration(
                                color: const Color(0xECFFF7DD),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: Colors.amber.shade700,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.notifications_off_outlined,
                                    size: 16,
                                    color: Colors.amber.shade800,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      session.alertStatusNote!,
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFF463622),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          _buildStateControls(
                            session: session,
                            notifier: notifier,
                            spec: roomSpec,
                            reducedMotion: reducedMotion,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  String _bubbleHeadline(StudyBuddySession s, bool highHit) {
    if (highHit) return 'High five!';
    return switch (s.state) {
      StudyBuddyState.sleeping => 'Just five more minutes…',
      StudyBuddyState.awake => 'Hey, you\'re here!',
      StudyBuddyState.choosing => 'How long shall we study?',
      StudyBuddyState.running => 'You\'ve got this!',
      StudyBuddyState.paused => 'A little pause',
      StudyBuddyState.completed =>
        s.qualifiesForHighFive && !s.highFiveTapped
            ? 'You did it!'
            : 'You did it!',
      StudyBuddyState.cancelled => 'That\'s okay!',
      StudyBuddyState.breakTime =>
        s.breakExpired ? 'Welcome back!' : 'Time for a break!',
    };
  }

  String _bubbleSubtitle(StudyBuddySession s, bool highHit) {
    if (highHit) return 'Team BunBun!';
    return switch (s.state) {
      StudyBuddyState.sleeping => 'Tap BunBun to wake me up.',
      StudyBuddyState.awake => 'Ready to study together?',
      StudyBuddyState.choosing => 'Choose your focus time.',
      StudyBuddyState.running => 'I\'m reading right beside you.',
      StudyBuddyState.paused => 'I\'ll wait right here.',
      StudyBuddyState.completed =>
        s.qualifiesForHighFive && !s.highFiveTapped
            ? 'Give me a high five!'
            : '${(s.accumulatedStudySeconds / 60).floor()} minutes of focus together.',
      StudyBuddyState.cancelled =>
        'Every few minutes count. Ready whenever you are.',
      StudyBuddyState.breakTime => s.breakExpired
          ? 'Ready for the next page?'
          : (s.breakActivity?.subtitle ?? 'Let\'s breathe together.'),
    };
  }

  Widget _buildStateControls({
    required StudyBuddySession session,
    required StudyBuddyNotifier notifier,
    required BunBunRoomSpec spec,
    required bool reducedMotion,
  }) {
    switch (session.state) {
      case StudyBuddyState.sleeping:
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _BunBunPillButton(
              key: const Key('bunbun_wake_button'),
              label: 'Wake up',
              icon: Icons.pets_rounded,
              solid: true,
              spec: spec,
              onPressed: () {
                HapticFeedback.lightImpact();
                notifier.wakeUp();
              },
            ),
            const SizedBox(height: 8),
            _BunBunDarkBadge(label: spec.title),
          ],
        );

      case StudyBuddyState.awake:
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _BunBunPillButton(
              key: const Key('bunbun_lets_go_button'),
              label: 'Yes, let\'s go',
              icon: Icons.favorite_rounded,
              solid: true,
              spec: spec,
              onPressed: () {
                unawaited(_audio.playCue('touch.wav'));
                notifier.openDurationPicker();
              },
            ),
            const SizedBox(height: 8),
            _BunBunPillButton(
              key: const Key('bunbun_quick_break_button'),
              label: 'Just a break for now',
              solid: false,
              spec: spec,
              onPressed: () {
                unawaited(_audio.playCue('touch.wav'));
                notifier.startBreak();
              },
            ),
            const SizedBox(height: 8),
            _BunBunPillButton(
              key: const Key('bunbun_defer_button'),
              label: 'Maybe later',
              solid: false,
              spec: spec,
              onPressed: () {
                unawaited(_audio.playCue('touch.wav'));
                notifier.deferForLater();
              },
            ),
          ],
        );

      case StudyBuddyState.choosing:
        const presets = [15, 30, 45, 60];
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 10,
              mainAxisSpacing: 8,
              childAspectRatio: 3.1,
              children: [
                for (final mins in presets)
                  _BunBunPillButton(
                    key: Key('bunbun_preset_$mins'),
                    label: '$mins min',
                    icon: _selectedPresetMinutes == mins
                        ? Icons.check_rounded
                        : Icons.timer_outlined,
                    solid: _selectedPresetMinutes == mins,
                    compact: true,
                    spec: spec,
                    onPressed: () {
                      unawaited(_audio.playCue('touch.wav'));
                      setState(() => _selectedPresetMinutes = mins);
                    },
                  ),
              ],
            ),
            const SizedBox(height: 8),
            _BunBunPillButton(
              key: const Key('bunbun_custom_time_button'),
              label: 'Custom time',
              icon: Icons.add_rounded,
              solid: false,
              compact: true,
              spec: spec,
              onPressed: () => _showCustomDurationDialog(spec),
            ),
            const SizedBox(height: 8),
            _BunBunPillButton(
              key: const Key('bunbun_start_focus_button'),
              label: 'Start focus · $_selectedPresetMinutes min',
              icon: Icons.play_arrow_rounded,
              solid: true,
              spec: spec,
              onPressed: () => notifier.startSession(
                Duration(minutes: _selectedPresetMinutes),
              ),
            ),
          ],
        );

      case StudyBuddyState.running:
      case StudyBuddyState.paused:
        final isPaused = session.state == StudyBuddyState.paused;
        final remainingFraction =
            (1.0 - session.progressFraction).clamp(0.0, 1.0);
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Translucent warm-brown focus disc + pale-gold decreasing progress arc
            SizedBox(
              width: 168,
              height: 168,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CustomPaint(
                    size: const Size(168, 168),
                    painter: _BunBunTimerDiscPainter(
                      remainingFraction: remainingFraction,
                      knobFill: spec.soft,
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          session.formattedRemaining,
                          key: const Key('bunbun_timer_display'),
                          style: TextStyle(
                            fontFamily: 'BunNunito',
                            fontSize:
                                session.remainingSeconds >= 3600 ? 28 : 36,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFFFFF9E4),
                          ),
                        ),
                      ),
                      Text(
                        isPaused ? 'Paused' : 'Time left',
                        style: const TextStyle(
                          fontFamily: 'BunNunito',
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: Color(0xE6FFF9E4),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  width: 184,
                  child: _BunBunPillButton(
                    key: const Key('bunbun_pause_resume_button'),
                    label: isPaused ? 'Resume' : 'Pause',
                    icon: isPaused
                        ? Icons.play_arrow_rounded
                        : Icons.pause_rounded,
                    solid: false,
                    spec: spec,
                    onPressed: () {
                      unawaited(_audio.playCue('touch.wav'));
                      if (isPaused) {
                        notifier.resume();
                      } else {
                        notifier.pause();
                      }
                    },
                  ),
                ),
                const SizedBox(width: 12),
                _BunBunCircleIconButton(
                  key: const Key('bunbun_stop_button'),
                  icon: Icons.stop_rounded,
                  tooltip: 'End study session',
                  inkColor: spec.dark,
                  size: 52,
                  onTap: () => _confirmStopSession(notifier, spec),
                ),
              ],
            ),
          ],
        );

      case StudyBuddyState.completed:
        if (_playingHighHit) {
          return const SizedBox(height: 56);
        }
        if (session.qualifiesForHighFive && !session.highFiveTapped) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _BunBunPillButton(
                key: const Key('bunbun_high_five_button'),
                label: 'Tap the paw!',
                icon: Icons.pets_rounded,
                solid: true,
                spec: spec,
                onPressed: () => _handleHighFiveTap(notifier, reducedMotion),
              ),
              const SizedBox(height: 8),
              _BunBunPillButton(
                label: 'Take a break',
                solid: false,
                spec: spec,
                onPressed: notifier.startBreak,
              ),
            ],
          );
        }
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _BunBunPillButton(
              key: const Key('bunbun_start_again_button'),
              label: 'Start again',
              icon: Icons.replay_rounded,
              solid: true,
              spec: spec,
              onPressed: notifier.startAnotherSession,
            ),
            const SizedBox(height: 8),
            _BunBunPillButton(
              key: const Key('bunbun_take_break_button'),
              label: 'Take a break',
              solid: false,
              spec: spec,
              onPressed: notifier.startBreak,
            ),
            const SizedBox(height: 8),
            _BunBunPillButton(
              label: 'Back to bed',
              solid: false,
              compact: true,
              spec: spec,
              onPressed: notifier.deferForLater,
            ),
          ],
        );

      case StudyBuddyState.cancelled:
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _BunBunPillButton(
              label: 'Choose new time',
              icon: Icons.timer_outlined,
              solid: true,
              spec: spec,
              onPressed: notifier.startAnotherSession,
            ),
            const SizedBox(height: 8),
            _BunBunPillButton(
              label: 'Back to bed',
              solid: false,
              spec: spec,
              onPressed: notifier.deferForLater,
            ),
          ],
        );

      case StudyBuddyState.breakTime:
        final act = session.breakActivity ?? BunBunBreakActivity.justRelaxing;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 320),
                child: Container(
                  key: ValueKey('bunbun_break_activity_${act.name}'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xCC442E1E),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: const Color(0x88FFF3C5)),
                  ),
                  child: Row(
                    key: const Key('bunbun_break_activity_card'),
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.auto_awesome_rounded,
                        size: 15,
                        color: Color(0xFFFFE599),
                      ),
                      const SizedBox(width: 7),
                      Text(
                        session.breakExpired
                            ? 'Break complete · ${act.title}'
                            : '${session.formattedBreakRemaining} · ${act.title}',
                        style: const TextStyle(
                          fontFamily: 'BunNunito',
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFFFF9E4),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            _BunBunPillButton(
              label: 'Back to study',
              icon: Icons.menu_book_rounded,
              solid: session.breakExpired,
              spec: spec,
              onPressed: notifier.startAnotherSession,
            ),
          ],
        );
    }
  }
}

/// Renders the exact `432 × 864` BunBun stage (room cover, warm lamp glow,
/// dust motes, contact shadows, 30 fps articulated [BunBunRig] actor, and
/// state-specific front particles / confetti).
class _BunBunKitScenePainter extends CustomPainter {
  _BunBunKitScenePainter({
    required this.scene,
    required this.session,
    required this.clockListenable,
    required this.stateEnteredSec,
    required this.pausedClipSec,
    required this.playingHighHit,
    required this.highHitStartedSec,
    required this.isNight,
    required this.reducedMotion,
  }) : super(repaint: clockListenable);

  final BunBunLoadedScene scene;
  final StudyBuddySession session;
  final ValueNotifier<double> clockListenable;
  final double stateEnteredSec;
  final double pausedClipSec;
  final bool playingHighHit;
  final double highHitStartedSec;
  final bool isNight;
  final bool reducedMotion;

  static double _smoothstep(double x, double a, double b) {
    final t = ((x - a) / (b - a)).clamp(0.0, 1.0);
    return t * t * (3.0 - 2.0 * t);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || scene.isDisposed) return;

    final t = reducedMotion ? 0.0 : clockListenable.value;
    final dt = reducedMotion ? 0.0 : math.max(0.0, t - stateEnteredSec);
    final spec = scene.spec;

    final isDeskMode = session.state == StudyBuddyState.choosing ||
        session.state == StudyBuddyState.running ||
        session.state == StudyBuddyState.paused;
    final isSleepingCam = session.state == StudyBuddyState.sleeping ||
        session.state == StudyBuddyState.awake ||
        session.state == StudyBuddyState.cancelled;

    // 1. Edge-to-edge room backdrop under system bars (cover fit).
    final coverScale = math.max(size.width / 432.0, size.height / 864.0);
    final coverOffsetX = (size.width - 432.0 * coverScale) * 0.5;
    final coverOffsetY = (size.height - 864.0 * coverScale) * 0.5;

    final stageScale = math.min(size.width / 432.0, size.height / 864.0);
    final stageOffsetX = (size.width - 432.0 * stageScale) * 0.5;
    final stageOffsetY = (size.height - 864.0 * stageScale) * 0.5;

    canvas.save();
    canvas.translate(coverOffsetX, coverOffsetY);
    canvas.scale(coverScale, coverScale);

    var ax = 216.0;
    var ay = 420.0;
    final move = reducedMotion ? 0.0 : math.sin(t * 0.42) * 1.9;

    if (!isDeskMode) {
      final bed = scene.bedImage;
      var s = math.max(432.0 / bed.width, 864.0 / bed.height);
      s *= isSleepingCam ? spec.zoom : 1.1;
      final w = bed.width * s;
      final h = bed.height * s;
      final x = (216.0 - spec.pillow.dx * s + move).clamp(432.0 - w, 0.0);
      final targetY = isSleepingCam ? 446.0 : 393.0;
      final y = (targetY - spec.pillow.dy * s).clamp(864.0 - h, 0.0);
      canvas.drawImageRect(
        bed,
        Rect.fromLTWH(0, 0, bed.width.toDouble(), bed.height.toDouble()),
        Rect.fromLTWH(x, y, w, h),
        Paint()..filterQuality = FilterQuality.medium,
      );
      ax = x + spec.pillow.dx * s;
      ay = y + spec.pillow.dy * s;
    } else {
      // Exact single quadrant of studies.webp with zero neighbor bleed.
      canvas.drawImageRect(
        scene.studiesImage,
        spec.deskRect,
        const Rect.fromLTWH(0, 0, 432, 864),
        Paint()..filterQuality = FilterQuality.medium,
      );
    }

    // Room mood shading + night mode attenuation while keeping lamp warm
    var shade = 0.0;
    if (session.state == StudyBuddyState.sleeping ||
        session.state == StudyBuddyState.cancelled) {
      shade = 0.34;
    } else if (session.state == StudyBuddyState.awake) {
      shade = 0.34 * (1.0 - _smoothstep(dt, 0.0, 0.85));
    } else if (session.state == StudyBuddyState.breakTime) {
      shade = 0.08;
    } else if (session.state == StudyBuddyState.completed) {
      shade = 0.255;
    }
    if (isNight) {
      shade = (shade + 0.24).clamp(0.0, 0.62);
    }
    if (shade > 0.0) {
      canvas.drawRect(
        const Rect.fromLTWH(0, 0, 432, 864),
        Paint()..color = const Color(0xFF392235).withValues(alpha: shade),
      );
    }

    // Top/bottom vignette gradient for crisp control readability
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 432, 864),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          const Offset(0, 864),
          const [
            Color(0x40302420),
            Color(0x00432113),
            Color(0x00322621),
            Color(0x27332315),
            Color(0xAB241614),
          ],
          const [0.0, 0.2, 0.55, 0.78, 1.0],
        ),
    );

    if (isDeskMode) {
      canvas.drawRect(
        const Rect.fromLTWH(0, 521, 432, 343),
        Paint()
          ..shader = ui.Gradient.linear(
            const Offset(0, 521),
            const Offset(0, 837),
            const [Color(0x00402410), Color(0x82362309), Color(0x8C301C10)],
            const [0.0, 0.55, 1.0],
          ),
      );
    }

    // Warm lamp radial glow & gentle dust motes
    final lampCenter =
        !isDeskMode ? const Offset(207, 122) : spec.lamp;
    final lampRadius = 77.0 + (reducedMotion ? 0.0 : 3.8 * math.sin(t * 1.8));
    canvas.drawCircle(
      lampCenter,
      lampRadius,
      Paint()
        ..shader = ui.Gradient.radial(
          lampCenter,
          lampRadius,
          [
            const Color(0x88FFE998),
            const Color(0x00FFE998),
          ],
        ),
    );
    if (!reducedMotion) {
      for (var i = 0; i < 18; i++) {
        final p = (i * 0.6125 + t * 0.053) % 1.0;
        final dx = (i * 74.0 + 13.0 * math.sin(t * 0.46 + i) + 43.0) % 432.0;
        final dy = 665.0 - 510.0 * p;
        final a = (math.sin(p * math.pi) *
                (0.4 + 0.25 * math.sin(i * 7.0 + t * 2.1)))
            .clamp(0.0, 1.0);
        canvas.drawCircle(
          Offset(dx, dy),
          1.3 + (i % 3) * 0.45,
          Paint()..color = const Color(0xFFFFF7C7).withValues(alpha: a * 0.65),
        );
      }
    }
    canvas.restore();

    // 2. Uniform 432 × 864 stage for articulated BunBun actor & foreground particles
    canvas.save();
    canvas.translate(stageOffsetX, stageOffsetY);
    canvas.scale(stageScale, stageScale);

    final z = spec.sleepScale;
    switch (session.state) {
      case StudyBuddyState.sleeping:
      case StudyBuddyState.cancelled:
        final y = ay - 33.0;
        _paintContactShadow(canvas, ax, y + 58.0, 138, 31, 0.55);
        scene.rig.paint(
          canvas,
          'sleep',
          Duration(milliseconds: (dt * 1000).round()),
          Offset(ax, y),
          z,
        );
        if (!reducedMotion) _paintZzz(canvas, t, ax + 83.0, y - 40.0);

      case StudyBuddyState.awake:
        final u = reducedMotion ? 1.0 : _smoothstep(dt, 0.0, 0.9);
        final x = ui.lerpDouble(ax, 202.0, u)!;
        final y = ay - 93.0 + u * 32.0;
        _paintContactShadow(canvas, x, y + 117.0, 116, 22, 0.42);
        scene.rig.paint(
          canvas,
          'wake',
          Duration(milliseconds: (dt * 1000).round()),
          Offset(x, y),
          z + 0.11 * u,
        );

      case StudyBuddyState.choosing:
        final kx = spec.edge.dx;
        final jy = spec.edge.dy - 127.0;
        _paintContactShadow(canvas, kx, jy + 119.0, 127, 13, 0.48);
        scene.rig.paint(
          canvas,
          'choose',
          Duration(milliseconds: (dt * 1000).round()),
          Offset(kx, jy),
          1.02,
        );

      case StudyBuddyState.running:
      case StudyBuddyState.paused:
        final kx = spec.edge.dx;
        final jy = spec.edge.dy - 127.0;
        final clipSec =
            session.state == StudyBuddyState.paused ? pausedClipSec : dt;
        _paintContactShadow(canvas, kx, jy + 119.0, 127, 13, 0.48);
        scene.rig.paint(
          canvas,
          'desk',
          Duration(milliseconds: (clipSec * 1000).round()),
          Offset(kx, jy),
          1.0,
        );

      case StudyBuddyState.completed:
        if (playingHighHit) {
          final hitAge = math.max(0.0, t - highHitStartedSec);
          _paintContactShadow(canvas, 207, 563, 146, 27, 0.45);
          scene.rig.paint(
            canvas,
            'high_hit',
            Duration(milliseconds: (hitAge * 1000).round()),
            const Offset(205, 396),
            1.35,
          );
          if (!reducedMotion) _paintConfetti(canvas, hitAge);
        } else if (session.qualifiesForHighFive && !session.highFiveTapped) {
          _paintContactShadow(canvas, 207, 563, 146, 27, 0.45);
          scene.rig.paint(
            canvas,
            'high',
            Duration(milliseconds: (dt * 1000).round()),
            const Offset(205, 396),
            1.35,
          );
          if (!reducedMotion) {
            final pulse = (t % 1.48) / 1.48;
            final px = 299.0;
            final py = 423.0 + 5.0 * math.sin(t * 1.6);
            canvas.drawOval(
              Rect.fromCenter(
                center: Offset(px, py),
                width: (68.0 + 30.0 * pulse) * 2.0,
                height: (83.0 + 30.0 * pulse) * 2.0,
              ),
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 3.5
                ..color = const Color(0xFFFFF7BD)
                    .withValues(alpha: 0.72 * (1.0 - pulse)),
            );
          }
        } else {
          _paintContactShadow(canvas, 216, 537, 133, 28, 0.44);
          scene.rig.paint(
            canvas,
            'yay',
            Duration(milliseconds: (dt * 1000).round()),
            const Offset(216, 387),
            1.28,
          );
          if (!reducedMotion) _paintConfetti(canvas, dt);
        }

      case StudyBuddyState.breakTime:
        _paintContactShadow(canvas, 216, 551, 177, 27, 0.45);
        final clip = switch (session.breakActivity) {
          BunBunBreakActivity.teaTime => 'tea',
          BunBunBreakActivity.watchingReels => 'reels',
          BunBunBreakActivity.takingANap => 'nap',
          BunBunBreakActivity.readingABook => 'read',
          BunBunBreakActivity.listeningToMusic => 'tunes',
          BunBunBreakActivity.justRelaxing || null => 'rest',
        };
        scene.rig.paint(
          canvas,
          clip,
          Duration(milliseconds: (dt * 1000).round()),
          const Offset(216, 383),
          1.12,
        );
        if (!reducedMotion &&
            session.breakActivity == BunBunBreakActivity.takingANap) {
          _paintZzz(canvas, t, 302, 327);
        }
    }

    canvas.restore();
  }

  void _paintContactShadow(
    Canvas canvas,
    double cx,
    double cy,
    double rx,
    double ry,
    double opacity,
  ) {
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, cy), width: rx * 2, height: ry * 2),
      Paint()
        ..color = const Color(0xFF281810).withValues(alpha: opacity * 0.42)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
    );
  }

  void _paintZzz(Canvas canvas, double t, double x, double y) {
    for (var i = 0; i < 3; i++) {
      final k = (t / 3.0 + i / 3.0) % 1.0;
      final a = math.pow(math.sin(k * math.pi).clamp(0.0, 1.0), 0.6).toDouble();
      final tp = TextPainter(
        text: TextSpan(
          text: 'z',
          style: TextStyle(
            fontFamily: 'BunNunito',
            fontSize: 22.0 + 12.0 * k,
            fontWeight: FontWeight.w700,
            color: const Color(0xFFFFF9E4).withValues(alpha: a),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      canvas.save();
      canvas.translate(
        x + 55.0 * k + 8.0 * math.sin(k * 7.0),
        y - 101.0 * k,
      );
      canvas.rotate(-0.16 + 0.3 * math.sin(k * 4.0));
      tp.paint(canvas, Offset(-tp.width * 0.5, -tp.height * 0.5));
      canvas.restore();
    }
  }

  void _paintConfetti(Canvas canvas, double elapsed) {
    const palette = [
      Color(0xFFFFDA67),
      Color(0xFFB8D673),
      Color(0xFFFF9287),
      Color(0xFFFFE2AF),
      Color(0xFFB1E1E4),
      Color(0xFFD8B2FA),
    ];
    for (var n = 0; n < 42; n++) {
      final a = n * 2.399;
      final r = 102.0 + ((n * 37) % 216);
      final p = (elapsed - 0.022 * (n % 9)) * 1.01;
      if (p <= 0 || p > 2.36) continue;
      final decay = 1.0 - math.exp(-5.0 * p);
      final x = 241.0 + math.cos(a) * r * 1.1 * decay;
      final y = 365.0 + (math.sin(a) * r - 80.0) * decay + 145.0 * p * p;
      final alpha = (1.0 - _smoothstep(p, 1.4, 2.35)).clamp(0.0, 1.0);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(elapsed * 5.0 * a / (a + 1.0));
      final sc = 0.72 + 0.42 * math.cos(n + p * 4.0).abs();
      canvas.scale(sc, sc);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-4, -7, 8, 14),
          const Radius.circular(2),
        ),
        Paint()..color = palette[n % palette.length].withValues(alpha: alpha),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _BunBunKitScenePainter oldDelegate) =>
      oldDelegate.scene != scene ||
      oldDelegate.session.state != session.state ||
      oldDelegate.session.breakActivity != session.breakActivity ||
      oldDelegate.session.highFiveTapped != session.highFiveTapped ||
      oldDelegate.playingHighHit != playingHighHit ||
      oldDelegate.isNight != isNight ||
      oldDelegate.reducedMotion != reducedMotion;
}

class _BunBunTimerDiscPainter extends CustomPainter {
  const _BunBunTimerDiscPainter({
    required this.remainingFraction,
    required this.knobFill,
  });

  final double remainingFraction;
  final Color knobFill;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.5, size.height * 0.5);
    final radius = size.width * 0.5 - 8.0;

    // Translucent warm-brown backdrop disc
    canvas.drawCircle(
      center,
      radius + 4,
      Paint()..color = const Color(0xB8322511),
    );
    // Track ring
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8.0
        ..color = const Color(0x57FFF4D5),
    );
    // Decreasing pale-gold arc
    final p = remainingFraction.clamp(0.0001, 1.0);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      math.pi * 2 * p,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8.0
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFFFFE7A8),
    );
    // Tip bead
    final bead = Offset(
      center.dx + radius * math.sin(p * math.pi * 2),
      center.dy - radius * math.cos(p * math.pi * 2),
    );
    canvas.drawCircle(bead, 6.2, Paint()..color = knobFill);
    canvas.drawCircle(
      bead,
      6.2,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..color = const Color(0xFFFFF8E5),
    );
  }

  @override
  bool shouldRepaint(covariant _BunBunTimerDiscPainter oldDelegate) =>
      oldDelegate.remainingFraction != remainingFraction ||
      oldDelegate.knobFill != knobFill;
}

class _BunBunSpeechBubble extends StatelessWidget {
  const _BunBunSpeechBubble({
    required this.headline,
    required this.subtitle,
    required this.inkColor,
  });

  final String headline;
  final String subtitle;
  final Color inkColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF8E4),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: const Color(0xFFFFFBEB), width: 1.7),
            boxShadow: const [
              BoxShadow(
                color: Color(0x2E281810),
                blurRadius: 14,
                offset: Offset(0, 5),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                headline,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'BunNunito',
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  color: inkColor,
                ),
              ),
              if (subtitle.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'BunNunito',
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF735637),
                  ),
                ),
              ],
            ],
          ),
        ),
        CustomPaint(
          size: const Size(24, 10),
          painter: _BubbleTailPainter(),
        ),
      ],
    );
  }
}

class _BubbleTailPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(4, 0)
      ..quadraticBezierTo(10, 9, 4, 10)
      ..quadraticBezierTo(18, 8, 20, 0)
      ..close();
    canvas.drawPath(path, Paint()..color = const Color(0xFFFFF8E4));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _BunBunPillButton extends StatelessWidget {
  const _BunBunPillButton({
    super.key,
    required this.label,
    required this.solid,
    required this.spec,
    required this.onPressed,
    this.icon,
    this.compact = false,
  });

  final String label;
  final IconData? icon;
  final bool solid;
  final BunBunRoomSpec spec;
  final VoidCallback onPressed;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final fg = solid ? const Color(0xFFFFF9E4) : spec.ink;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onPressed,
        child: Ink(
          height: compact ? 46 : 52,
          padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: solid
                  ? [spec.main, spec.dark]
                  : const [Color(0xFFFFFCF0), Color(0xFFFFF1D2)],
            ),
            border: Border.all(
              color: solid ? const Color(0xFFFFF8DF) : const Color(0xFFFFF9E6),
              width: 1.6,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x30281810),
                blurRadius: 8,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: compact ? 17 : 19, color: fg),
                const SizedBox(width: 7),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'BunNunito',
                    fontSize: compact ? 14.5 : 16.5,
                    fontWeight: FontWeight.w700,
                    color: fg,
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

class _BunBunCircleIconButton extends StatelessWidget {
  const _BunBunCircleIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.inkColor,
    required this.onTap,
    this.size = 44,
  });

  final IconData icon;
  final String tooltip;
  final Color inkColor;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: const Color(0xF4FFF8E5),
        shape: const CircleBorder(
          side: BorderSide(color: Color(0xAEFFFFFF), width: 1.5),
        ),
        elevation: 3,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(icon, size: size * 0.48, color: inkColor),
          ),
        ),
      ),
    );
  }
}

class _BunBunDarkBadge extends StatelessWidget {
  const _BunBunDarkBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xAA442E1E),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0x78FFF3C5)),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontFamily: 'BunNunito',
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: Color(0xFFFFF9E4),
        ),
      ),
    );
  }
}
