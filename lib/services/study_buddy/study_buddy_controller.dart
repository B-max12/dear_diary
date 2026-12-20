import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/utils/app_uuid.dart';
import '../../domain/entities/study_buddy_session.dart';
import '../reminders/reminder_service.dart';

/// Controllable clock abstraction providing both same-boot monotonic elapsed ms
/// and UTC wall-clock time (for reboot-aware recovery & deterministic testing).
abstract class StudyBuddyClock {
  DateTime nowWall();
  int monotonicMs();
}

class SystemStudyBuddyClock implements StudyBuddyClock {
  SystemStudyBuddyClock() {
    _stopwatch.start();
  }

  static final Stopwatch _stopwatch = Stopwatch()..start();

  @override
  DateTime nowWall() => DateTime.now().toUtc();

  @override
  int monotonicMs() => _stopwatch.elapsedMilliseconds;
}

/// Platform alert bridge for BunBun study completion notifications.
/// Strictly privacy-safe (zero diary data) and honest when permissions fail.
abstract class StudyBuddyAlertBridge {
  Future<({bool scheduled, String? note})> scheduleCompletion({
    required DateTime fireAtUtc,
    required String sessionId,
  });

  Future<void> cancelCompletion();
}

class ReminderStudyBuddyAlertBridge implements StudyBuddyAlertBridge {
  const ReminderStudyBuddyAlertBridge();

  @override
  Future<({bool scheduled, String? note})> scheduleCompletion({
    required DateTime fireAtUtc,
    required String sessionId,
  }) async {
    final ok = await ReminderService.instance.scheduleStudyBuddyAlert(
      fireAt: fireAtUtc.toLocal(),
      sessionId: sessionId,
    );
    if (ok) {
      return (scheduled: true, note: null);
    }
    return (
      scheduled: false,
      note:
          'Background notification is unavailable or denied. Your timer still finishes accurately when you return.',
    );
  }

  @override
  Future<void> cancelCompletion() =>
      ReminderService.instance.cancelStudyBuddyAlert();
}

/// Persistent, deadline-driven Study Buddy controller (Section 07A).
class StudyBuddyNotifier extends Notifier<StudyBuddySession> {
  StudyBuddyNotifier({
    StudyBuddyClock? clock,
    StudyBuddyAlertBridge? alertBridge,
    math.Random? random,
    this.enableUiTicker = true,
  })  : _clock = clock ?? SystemStudyBuddyClock(),
        _alertBridge = alertBridge ?? const ReminderStudyBuddyAlertBridge(),
        _random = random ?? math.Random();

  static const String prefsKey = 'dear_diary.study_buddy_session.v1';

  final StudyBuddyClock _clock;
  final StudyBuddyAlertBridge _alertBridge;
  final math.Random _random;
  final bool enableUiTicker;

  Timer? _uiTimer;
  bool _startingGuard = false;
  bool _hydrated = false;

  @override
  StudyBuddySession build() {
    ref.onDispose(() {
      _uiTimer?.cancel();
      _uiTimer = null;
    });
    if (!_hydrated) {
      _hydrated = true;
      Future.microtask(restoreFromDisk);
    }
    return const StudyBuddySession();
  }

  Future<void> restoreFromDisk() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = StudyBuddySession.tryParse(prefs.getString(prefsKey));
      if (saved != null) {
        state = saved;
        await reconcileNow();
        if (state.state == StudyBuddyState.running) {
          _ensureUiTicker();
        }
      }
    } catch (_) {}
  }

  Future<void> _persist(StudyBuddySession next) async {
    state = next;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(prefsKey, next.toJsonString());
    } catch (_) {}
  }

  void _ensureUiTicker() {
    if (!enableUiTicker) return;
    _uiTimer?.cancel();
    _uiTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      reconcileNow();
    });
  }

  void _stopUiTicker() {
    _uiTimer?.cancel();
    _uiTimer = null;
  }

  /// Validates a custom duration in seconds (allows 1s..4h so 30:01 & custom
  /// minute inputs work cleanly while rejecting 0, negative, or absurd values).
  static String? validateCustomDuration(Duration duration) {
    if (duration.inSeconds < 1) {
      return 'Enter at least 1 minute.';
    }
    if (duration.inMinutes > 240) {
      return 'Keep a single focus block at 240 minutes or less.';
    }
    return null;
  }

  Future<void> wakeUp() async {
    if (state.state != StudyBuddyState.sleeping) return;
    await _persist(state.copyWith(state: StudyBuddyState.awake));
  }

  Future<void> deferForLater() async {
    if (state.isActiveSession) return;
    await _persist(
      state.copyWith(
        state: StudyBuddyState.sleeping,
        clearBreakActivity: true,
        clearAlertStatusNote: true,
      ),
    );
  }

  Future<void> openDurationPicker() async {
    if (state.isActiveSession) return;
    await _persist(
      state.copyWith(
        state: StudyBuddyState.choosing,
        clearBreakActivity: true,
      ),
    );
  }

  /// Starts a single focus session with monotonic + wall-clock deadlines.
  /// Guarded against rapid double taps or starting while a session already runs.
  Future<bool> startSession(Duration duration) async {
    if (_startingGuard || state.isActiveSession) return false;
    final validationError = validateCustomDuration(duration);
    if (validationError != null) return false;

    _startingGuard = true;
    try {
      final totalSeconds = duration.inSeconds;
      final nowMono = _clock.monotonicMs();
      final nowWall = _clock.nowWall();
      final monoDeadline = nowMono + totalSeconds * 1000;
      final wallDeadline =
          nowWall.millisecondsSinceEpoch + totalSeconds * 1000;
      final newId = AppUuid.generate();

      final alertRes = await _alertBridge.scheduleCompletion(
        fireAtUtc: DateTime.fromMillisecondsSinceEpoch(
          wallDeadline,
          isUtc: true,
        ),
        sessionId: newId,
      );

      final next = StudyBuddySession(
        sessionId: newId,
        state: StudyBuddyState.running,
        targetDurationSeconds: totalSeconds,
        accumulatedStudySeconds: 0,
        remainingSeconds: totalSeconds,
        segmentStartedMonotonicMs: nowMono,
        monotonicDeadlineMs: monoDeadline,
        wallDeadlineEpochMs: wallDeadline,
        highFiveAwarded: false,
        highFiveTapped: false,
        completionRecorded: false,
        breakActivity: null,
        alertScheduled: alertRes.scheduled,
        alertStatusNote: alertRes.note,
        completedSessionsCount: state.completedSessionsCount,
      );
      await _persist(next);
      _ensureUiTicker();
      return true;
    } finally {
      _startingGuard = false;
    }
  }

  /// Computes remaining milliseconds using the same-boot monotonic clock when
  /// valid, and seamlessly falls back to [wallDeadlineEpochMs] after a reboot.
  int _computeRemainingMs(StudyBuddySession s) {
    final nowMono = _clock.monotonicMs();
    final nowWallMs = _clock.nowWall().millisecondsSinceEpoch;
    final startMono = s.segmentStartedMonotonicMs;
    final monoDeadline = s.monotonicDeadlineMs;
    final wallDeadline = s.wallDeadlineEpochMs;

    final sameBootValid = startMono != null &&
        monoDeadline != null &&
        nowMono >= startMono;
    if (sameBootValid) {
      return monoDeadline - nowMono;
    }
    if (wallDeadline != null) {
      return wallDeadline - nowWallMs;
    }
    return s.remainingSeconds * 1000;
  }

  /// Reconciles active timer against real clock (safe to call repeatedly on
  /// screen resume, process recreation, reboot, or duplicate callbacks).
  Future<void> reconcileNow() async {
    final current = state;
    if (current.state != StudyBuddyState.running) return;
    if (current.completionRecorded) {
      _stopUiTicker();
      return;
    }

    final remainingMs = _computeRemainingMs(current);
    if (remainingMs <= 0) {
      // Natural completion — recorded strictly ONCE!
      _stopUiTicker();
      await _alertBridge.cancelCompletion();

      final totalStudied = current.targetDurationSeconds;
      final qualifies =
          totalStudied > StudyBuddySession.highFiveThresholdSeconds;
      final completed = current.copyWith(
        state: StudyBuddyState.completed,
        accumulatedStudySeconds: totalStudied,
        remainingSeconds: 0,
        clearDeadlines: true,
        completionRecorded: true,
        highFiveAwarded: qualifies,
        highFiveTapped: false,
        alertScheduled: false,
        completedSessionsCount: current.completedSessionsCount + 1,
      );
      await _persist(completed);
      return;
    }

    final remainingSec = (remainingMs / 1000).ceil().clamp(
          1,
          current.targetDurationSeconds,
        );
    final elapsedActive =
        (current.targetDurationSeconds - remainingSec).clamp(
      0,
      current.targetDurationSeconds,
    );
    if (remainingSec != current.remainingSeconds ||
        elapsedActive != current.accumulatedStudySeconds) {
      state = current.copyWith(
        remainingSeconds: remainingSec,
        accumulatedStudySeconds: elapsedActive,
      );
    }
  }

  /// Pauses the running session, persisting exact remaining time and active
  /// study seconds while clearing deadlines so paused time NEVER counts.
  Future<void> pause() async {
    if (state.state != StudyBuddyState.running) return;
    await reconcileNow();
    if (state.state != StudyBuddyState.running) return;

    _stopUiTicker();
    await _alertBridge.cancelCompletion();

    final remainingMs = _computeRemainingMs(state);
    final remainingSec = (remainingMs / 1000).ceil().clamp(
          1,
          state.targetDurationSeconds,
        );
    final activeStudied =
        (state.targetDurationSeconds - remainingSec).clamp(
      0,
      state.targetDurationSeconds,
    );

    await _persist(
      state.copyWith(
        state: StudyBuddyState.paused,
        remainingSeconds: remainingSec,
        accumulatedStudySeconds: activeStudied,
        clearDeadlines: true,
        alertScheduled: false,
      ),
    );
  }

  /// Rebuilds a fresh monotonic + wall deadline from persisted [remainingSeconds].
  Future<void> resume() async {
    if (state.state != StudyBuddyState.paused) return;
    final rem = state.remainingSeconds;
    if (rem <= 0) {
      await reconcileNow();
      return;
    }

    final nowMono = _clock.monotonicMs();
    final nowWall = _clock.nowWall();
    final monoDeadline = nowMono + rem * 1000;
    final wallDeadline = nowWall.millisecondsSinceEpoch + rem * 1000;

    final alertRes = await _alertBridge.scheduleCompletion(
      fireAtUtc: DateTime.fromMillisecondsSinceEpoch(
        wallDeadline,
        isUtc: true,
      ),
      sessionId: state.sessionId ?? AppUuid.generate(),
    );

    await _persist(
      state.copyWith(
        state: StudyBuddyState.running,
        segmentStartedMonotonicMs: nowMono,
        monotonicDeadlineMs: monoDeadline,
        wallDeadlineEpochMs: wallDeadline,
        alertScheduled: alertRes.scheduled,
        alertStatusNote: alertRes.note,
      ),
    );
    _ensureUiTicker();
  }

  /// Stops / cancels a running or paused session early. NEVER qualifies for
  /// natural completion or High-Five reward.
  Future<void> cancelSession() async {
    if (!state.isActiveSession) return;
    _stopUiTicker();
    await _alertBridge.cancelCompletion();

    await _persist(
      state.copyWith(
        state: StudyBuddyState.cancelled,
        clearDeadlines: true,
        highFiveAwarded: false,
        highFiveTapped: false,
        completionRecorded: false,
        alertScheduled: false,
      ),
    );
  }

  /// Records the user's High-Five tap (or accessible equivalent) once per session.
  Future<void> tapHighFive() async {
    if (!state.qualifiesForHighFive || state.highFiveTapped) return;
    await _persist(state.copyWith(highFiveTapped: true));
  }

  /// Starts a break where BunBun independently picks a random local activity
  /// and keeps that exact choice through rotation, navigation, and resume.
  Future<void> startBreak() async {
    if (state.isActiveSession) return;
    final chosen = BunBunBreakActivity
        .values[_random.nextInt(BunBunBreakActivity.values.length)];
    await _persist(
      state.copyWith(
        state: StudyBuddyState.breakTime,
        breakActivity: chosen,
        clearDeadlines: true,
        alertScheduled: false,
      ),
    );
  }

  Future<void> startAnotherSession() async {
    if (state.isActiveSession) return;
    await _persist(
      state.copyWith(
        state: StudyBuddyState.choosing,
        clearBreakActivity: true,
        highFiveAwarded: false,
        highFiveTapped: false,
        completionRecorded: false,
      ),
    );
  }
}

final studyBuddyProvider =
    NotifierProvider<StudyBuddyNotifier, StudyBuddySession>(
  StudyBuddyNotifier.new,
);
