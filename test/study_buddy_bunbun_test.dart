import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:dear_diary/core/theme_engine/sanctuary_theme_id.dart';
import 'package:dear_diary/core/theme_engine/sanctuary_theme_provider.dart';
import 'package:dear_diary/domain/entities/study_buddy_session.dart';
import 'package:dear_diary/presentation/providers/customization_providers.dart';
import 'package:dear_diary/presentation/screens/reminders/reminders_screen.dart';
import 'package:dear_diary/services/reminders/reminder_service.dart';
import 'package:dear_diary/services/study_buddy/study_buddy_controller.dart';

class _FakeClock implements StudyBuddyClock {
  _FakeClock(this._wallUtc, this._monoMs);

  DateTime _wallUtc;
  int _monoMs;

  void advance(Duration delta) {
    _wallUtc = _wallUtc.add(delta);
    _monoMs += delta.inMilliseconds;
  }

  /// Simulates a device reboot where monotonic uptime resets near 0 while wall
  /// clock advances by [wallDelta].
  void simulateReboot(Duration wallDelta) {
    _wallUtc = _wallUtc.add(wallDelta);
    _monoMs = 500;
  }

  @override
  DateTime nowWall() => _wallUtc;

  @override
  int monotonicMs() => _monoMs;
}

class _FakeAlertBridge implements StudyBuddyAlertBridge {
  _FakeAlertBridge({this.permitNotifications = true});

  bool permitNotifications;
  int scheduleCalls = 0;
  int cancelCalls = 0;

  @override
  Future<({bool scheduled, String? note})> scheduleCompletion({
    required DateTime fireAtUtc,
    required String sessionId,
  }) async {
    scheduleCalls++;
    if (permitNotifications) {
      return (scheduled: true, note: null);
    }
    return (
      scheduled: false,
      note: 'Notifications denied on this device. Timer still completes on return.',
    );
  }

  @override
  Future<void> cancelCompletion() async {
    cancelCalls++;
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  ProviderContainer makeContainer({
    required _FakeClock clock,
    required _FakeAlertBridge alerts,
    math.Random? random,
  }) {
    return ProviderContainer(
      overrides: [
        studyBuddyProvider.overrideWith(
          () => StudyBuddyNotifier(
            clock: clock,
            alertBridge: alerts,
            random: random ?? math.Random(42),
            enableUiTicker: false,
          ),
        ),
      ],
    );
  }

  group('Section 07A — BunBun Study Buddy Controllable Clock & State Machine', () {
    test('15:00 and exactly 30:00 complete with normal celebration (NO high-five)', () async {
      final clock = _FakeClock(DateTime.utc(2026, 12, 20, 10, 0), 10000);
      final alerts = _FakeAlertBridge();
      final container = makeContainer(clock: clock, alerts: alerts);
      addTearDown(container.dispose);

      final notifier = container.read(studyBuddyProvider.notifier);

      // 15:00 session
      expect(await notifier.startSession(const Duration(minutes: 15)), isTrue);
      expect(container.read(studyBuddyProvider).state, StudyBuddyState.running);
      clock.advance(const Duration(minutes: 15));
      await notifier.reconcileNow();
      var state = container.read(studyBuddyProvider);
      expect(state.state, StudyBuddyState.completed);
      expect(state.completionRecorded, isTrue);
      expect(state.qualifiesForHighFive, isFalse);
      expect(state.completedSessionsCount, 1);

      // Exactly 30:00 session — strictly MORE than 30 min required!
      await notifier.startAnotherSession();
      expect(await notifier.startSession(const Duration(minutes: 30)), isTrue);
      clock.advance(const Duration(minutes: 30));
      await notifier.reconcileNow();
      state = container.read(studyBuddyProvider);
      expect(state.state, StudyBuddyState.completed);
      expect(state.accumulatedStudySeconds, 1800);
      expect(state.qualifiesForHighFive, isFalse);
      expect(state.completedSessionsCount, 2);
    });

    test('30:01, 31:00, and 45:00 award High-Five strictly once & survive duplicate callbacks', () async {
      final clock = _FakeClock(DateTime.utc(2026, 12, 20, 11, 0), 50000);
      final alerts = _FakeAlertBridge();
      final container = makeContainer(clock: clock, alerts: alerts);
      addTearDown(container.dispose);
      final notifier = container.read(studyBuddyProvider.notifier);

      // 30:01 boundary
      expect(
        await notifier.startSession(const Duration(minutes: 30, seconds: 1)),
        isTrue,
      );
      clock.advance(const Duration(minutes: 30, seconds: 1));
      await notifier.reconcileNow();
      // Duplicate callback reconciliation MUST NOT double-count completion!
      await notifier.reconcileNow();
      await notifier.reconcileNow();

      var s = container.read(studyBuddyProvider);
      expect(s.state, StudyBuddyState.completed);
      expect(s.qualifiesForHighFive, isTrue);
      expect(s.highFiveTapped, isFalse);
      expect(s.completedSessionsCount, 1);

      await notifier.tapHighFive();
      await notifier.tapHighFive();
      expect(container.read(studyBuddyProvider).highFiveTapped, isTrue);

      // 31:00 and 45:00
      for (final mins in [31, 45]) {
        await notifier.startAnotherSession();
        expect(await notifier.startSession(Duration(minutes: mins)), isTrue);
        clock.advance(Duration(minutes: mins));
        await notifier.reconcileNow();
        s = container.read(studyBuddyProvider);
        expect(s.qualifiesForHighFive, isTrue);
      }
      expect(container.read(studyBuddyProvider).completedSessionsCount, 3);
    });

    test('long pause does NOT count paused wall time toward study duration; pause at boundary & resume finishes accurately', () async {
      final clock = _FakeClock(DateTime.utc(2026, 12, 20, 12, 0), 20000);
      final alerts = _FakeAlertBridge();
      final container = makeContainer(clock: clock, alerts: alerts);
      addTearDown(container.dispose);
      final notifier = container.read(studyBuddyProvider.notifier);

      // Start 20-minute session
      await notifier.startSession(const Duration(minutes: 20));
      clock.advance(const Duration(minutes: 19, seconds: 55));
      await notifier.pause();
      expect(container.read(studyBuddyProvider).state, StudyBuddyState.paused);
      expect(container.read(studyBuddyProvider).remainingSeconds, 5);

      // Device sleeps / stays paused for 2 HOURS — must NOT count as > 30m study!
      clock.advance(const Duration(hours: 2));
      await notifier.reconcileNow();
      expect(container.read(studyBuddyProvider).state, StudyBuddyState.paused);
      expect(container.read(studyBuddyProvider).remainingSeconds, 5);

      // Resume rebuilds monotonic deadline from 5s remaining
      await notifier.resume();
      expect(container.read(studyBuddyProvider).state, StudyBuddyState.running);
      clock.advance(const Duration(seconds: 5));
      await notifier.reconcileNow();

      final finished = container.read(studyBuddyProvider);
      expect(finished.state, StudyBuddyState.completed);
      expect(finished.accumulatedStudySeconds, 1200);
      expect(finished.qualifiesForHighFive, isFalse);
    });

    test('stopping early or cancelling a 45:00 session at 35:00 NEVER qualifies for High-Five', () async {
      final clock = _FakeClock(DateTime.utc(2026, 12, 20, 14, 0), 10000);
      final alerts = _FakeAlertBridge();
      final container = makeContainer(clock: clock, alerts: alerts);
      addTearDown(container.dispose);
      final notifier = container.read(studyBuddyProvider.notifier);

      await notifier.startSession(const Duration(minutes: 45));
      clock.advance(const Duration(minutes: 35));
      await notifier.reconcileNow();
      await notifier.cancelSession();

      final s = container.read(studyBuddyProvider);
      expect(s.state, StudyBuddyState.cancelled);
      expect(s.qualifiesForHighFive, isFalse);
      expect(s.completionRecorded, isFalse);
      expect(s.completedSessionsCount, 0);
    });

    test('background completion, process recreation, reboot recovery, duplicate start guard, denied notification honesty, and persisted random break', () async {
      final clock = _FakeClock(DateTime.utc(2026, 12, 20, 15, 0), 100000);
      final alerts = _FakeAlertBridge(permitNotifications: false);
      final c1 = makeContainer(clock: clock, alerts: alerts);
      final n1 = c1.read(studyBuddyProvider.notifier);

      // Invalid custom durations rejected
      expect(StudyBuddyNotifier.validateCustomDuration(Duration.zero), isNotNull);
      expect(StudyBuddyNotifier.validateCustomDuration(const Duration(minutes: 241)), isNotNull);
      expect(StudyBuddyNotifier.validateCustomDuration(const Duration(minutes: 35)), isNull);

      // Duplicate rapid start attempts launch strictly ONE session
      final results = await Future.wait([
        n1.startSession(const Duration(minutes: 45)),
        n1.startSession(const Duration(minutes: 45)),
      ]);
      expect(results.where((ok) => ok).length, 1);

      final running = c1.read(studyBuddyProvider);
      expect(running.alertScheduled, isFalse);
      expect(running.alertStatusNote, isNotNull);
      final originalSessionId = running.sessionId;
      c1.dispose();

      // Simulate device reboot + background completion (50 min later, mono reset to 500ms)
      clock.simulateReboot(const Duration(minutes: 50));

      final c2 = makeContainer(clock: clock, alerts: alerts, random: math.Random(7));
      addTearDown(c2.dispose);
      final n2 = c2.read(studyBuddyProvider.notifier);
      await n2.restoreFromDisk();

      final recovered = c2.read(studyBuddyProvider);
      expect(recovered.sessionId, originalSessionId);
      expect(recovered.state, StudyBuddyState.completed);
      expect(recovered.qualifiesForHighFive, isTrue);
      expect(recovered.completedSessionsCount, 1);

      // Start Break -> random activity persists across process recreation
      await n2.startBreak();
      final chosenBreak = c2.read(studyBuddyProvider).breakActivity;
      expect(chosenBreak, isNotNull);

      final c3 = makeContainer(clock: clock, alerts: alerts, random: math.Random(999));
      addTearDown(c3.dispose);
      await c3.read(studyBuddyProvider.notifier).restoreFromDisk();
      expect(c3.read(studyBuddyProvider).state, StudyBuddyState.breakTime);
      expect(c3.read(studyBuddyProvider).breakActivity, chosenBreak);
    });

    testWidgets('UI supports waking BunBun, switching themes, and opening Alarm during an active session without losing timer', (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        ReminderService.instance.stopPeriodicCheck();
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final clock = _FakeClock(DateTime.utc(2026, 12, 20, 16, 0), 10000);
      final alerts = _FakeAlertBridge();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            studyBuddyProvider.overrideWith(
              () => StudyBuddyNotifier(
                clock: clock,
                alertBridge: alerts,
                enableUiTicker: false,
              ),
            ),
          ],
          child: const MaterialApp(
            home: RemindersScreen(initialShowStudyBuddy: true),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      // Wake BunBun -> Let's go -> Start Focus
      expect(find.byKey(const Key('bunbun_wake_button')), findsOneWidget);
      await tester.tap(find.byKey(const Key('bunbun_wake_button')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('bunbun_lets_go_button')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('bunbun_start_focus_button')));
      await tester.pump();

      expect(find.byKey(const Key('bunbun_timer_display')), findsOneWidget);

      // Switch to Alarm tab mid-session: Study Buddy pill keeps showing active timer!
      await tester.tap(find.byKey(const Key('reminders_mode_alarm')));
      await tester.pump();
      expect(find.textContaining('Study Buddy ·'), findsOneWidget);

      // Switch Sanctuary theme while active -> zero exceptions, session stays running
      final container = ProviderScope.containerOf(
        tester.element(find.byType(RemindersScreen)),
      );
      await container
          .read(appCustomizationsProvider.notifier)
          .setUiStyle(SanctuaryThemeId.jadeSerenity.uiStyle);
      await tester.pump();

      // Switch back to Study Buddy -> still running cleanly!
      await tester.tap(find.byKey(const Key('reminders_mode_study_buddy')));
      await tester.pump();
      expect(find.byKey(const Key('bunbun_timer_display')), findsOneWidget);
      expect(tester.takeException(), isNull);
      ReminderService.instance.stopPeriodicCheck();
    });
  });
}
