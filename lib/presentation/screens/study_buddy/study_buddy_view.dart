import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme_engine/sanctuary_theme_provider.dart';
import '../../../domain/entities/study_buddy_session.dart';
import '../../../services/study_buddy/study_buddy_controller.dart';
import '../../providers/customization_providers.dart';
import '../../widgets/bunbun_room_painter.dart';

/// Full interactive BunBun Study Buddy companion view embedded alongside Alarm
/// (Section 07A). Completely local, offline, theme-adapted, and lifecycle-safe.
class StudyBuddyView extends ConsumerStatefulWidget {
  const StudyBuddyView({super.key});

  @override
  ConsumerState<StudyBuddyView> createState() => _StudyBuddyViewState();
}

class _StudyBuddyViewState extends ConsumerState<StudyBuddyView>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _ambientController;
  int _selectedPresetMinutes = 30;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ambientController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ambientController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(studyBuddyProvider.notifier).reconcileNow();
    }
  }

  Future<void> _showCustomDurationDialog() async {
    final minsCtrl = TextEditingController(text: '25');
    String? err;
    final picked = await showDialog<Duration>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Custom Study Time'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Enter focus minutes (1 – 240):'),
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
              onPressed: () {
                final parsed = int.tryParse(minsCtrl.text.trim());
                if (parsed == null) {
                  setDialogState(() => err = 'Enter a whole number of minutes.');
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
              child: const Text('Use Duration'),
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final session = ref.watch(studyBuddyProvider);
    final notifier = ref.read(studyBuddyProvider.notifier);
    final sanctuaryDef = ref.watch(activeSanctuaryThemeProvider);
    final atmosphere = ref.watch(sanctuaryAtmosphereProvider);
    final isNight = atmosphere.resolveIsNight(theme.brightness, DateTime.now());
    final useSanctuary = sanctuaryDef.id.usesSanctuaryChrome;
    final tokens = sanctuaryDef.tokensFor(isNight);
    final custom = ref.watch(appCustomizationsProvider);
    final reducedMotion =
        MediaQuery.disableAnimationsOf(context) || custom.effectiveLiteMode;

    final accent = useSanctuary ? tokens.primaryAccent : const Color(0xFF7B8E56);
    final cardSurface = useSanctuary
        ? tokens.surface
        : (isNight ? const Color(0xFF23252A) : const Color(0xFFFFFAF0));
    final textPrimary =
        useSanctuary ? tokens.textPrimary : theme.colorScheme.onSurface;
    final textSecondary = useSanctuary
        ? tokens.textSecondary
        : theme.colorScheme.onSurfaceVariant;
    final borderCol = useSanctuary
        ? tokens.border
        : theme.colorScheme.outlineVariant.withValues(alpha: 0.45);
    final headingFont =
        useSanctuary ? (sanctuaryDef.headingFontFamily ?? 'serif') : 'serif';

    return SingleChildScrollView(
      key: const Key('study_buddy_root'),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top companion status bar
          Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: accent.withValues(alpha: 0.16),
                child: const Text('🐰', style: TextStyle(fontSize: 18)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'BunBun · Study Buddy',
                      style: TextStyle(
                        fontFamily: headingFont,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: textPrimary,
                      ),
                    ),
                    Text(
                      _statusSubtitle(session),
                      style: TextStyle(fontSize: 12, color: textSecondary),
                    ),
                  ],
                ),
              ),
              if (session.completedSessionsCount > 0)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '⭐ ${session.completedSessionsCount} done',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: textPrimary,
                    ),
                  ),
                ),
            ],
          ),

          const SizedBox(height: 12),

          // Interactive Layered BunBun Room Illustration
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 320, maxWidth: 400),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: AspectRatio(
                  aspectRatio: 1.15,
                  child: GestureDetector(
                key: const Key('bunbun_room_tap_target'),
                onTap: () {
                  if (session.state == StudyBuddyState.sleeping) {
                    HapticFeedback.lightImpact();
                    notifier.wakeUp();
                  } else if (session.qualifiesForHighFive &&
                      !session.highFiveTapped) {
                    HapticFeedback.mediumImpact();
                    notifier.tapHighFive();
                  }
                },
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    AnimatedBuilder(
                      animation: _ambientController,
                      builder: (context, _) => CustomPaint(
                        key: const Key('bunbun_room_canvas'),
                        painter: BunBunRoomPainter(
                          state: session.state,
                          sanctuaryId: sanctuaryDef.id,
                          isDark: isNight,
                          breakActivity: session.breakActivity,
                          showHighFivePaw: session.qualifiesForHighFive,
                          highFiveTapped: session.highFiveTapped,
                          animPhase:
                              reducedMotion ? 0.0 : _ambientController.value,
                          reducedMotion: reducedMotion,
                          accentOverride: tokens.primaryAccent,
                        ),
                      ),
                    ),
                    // Speech bubble overlay at top of room
                    Positioned(
                      top: 12,
                      left: 16,
                      right: 16,
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: cardSurface.withValues(alpha: 0.94),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: borderCol),
                            boxShadow: const [
                              BoxShadow(
                                color: Colors.black12,
                                blurRadius: 8,
                                offset: Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Text(
                            _speechBubbleText(session),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: textPrimary,
                            ),
                          ),
                        ),
                      ),
                    ),
                    // Dedicated tappable High-Five paw hotspot when > 30m completes
                    if (session.qualifiesForHighFive && !session.highFiveTapped)
                      Positioned(
                        right: 26,
                        top: 90,
                        child: Semantics(
                          button: true,
                          label: 'Tap BunBun paw for a high five',
                          child: InkWell(
                            key: const Key('bunbun_high_five_paw'),
                            borderRadius: BorderRadius.circular(48),
                            onTap: () {
                              HapticFeedback.mediumImpact();
                              notifier.tapHighFive();
                            },
                            child: const SizedBox(width: 96, height: 112),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
            ),
          ),

          const SizedBox(height: 16),

          // Honest background notification notice if platform permission denied
          if (session.isActiveSession && session.alertStatusNote != null) ...[
            Container(
              key: const Key('bunbun_alert_denied_banner'),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.amber.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.amber.withValues(alpha: 0.45)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.notifications_off_outlined,
                      size: 16, color: Colors.amber),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      session.alertStatusNote!,
                      style: TextStyle(fontSize: 11.5, color: textPrimary),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],

          // State-specific controls panel
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cardSurface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: borderCol),
            ),
            child: _buildControlsForState(
              session: session,
              notifier: notifier,
              accent: accent,
              textPrimary: textPrimary,
              textSecondary: textSecondary,
              borderCol: borderCol,
              headingFont: headingFont,
            ),
          ),
        ],
      ),
    );
  }

  String _statusSubtitle(StudyBuddySession s) => switch (s.state) {
        StudyBuddyState.sleeping => 'Sleeping softly · Tap BunBun to wake',
        StudyBuddyState.awake => 'Awake and ready to keep you company',
        StudyBuddyState.choosing => 'Pick how long you want to focus',
        StudyBuddyState.running => 'Focusing together · ${s.formattedRemaining} left',
        StudyBuddyState.paused => 'Paused · ${s.formattedRemaining} remaining',
        StudyBuddyState.completed =>
          s.qualifiesForHighFive && !s.highFiveTapped
              ? 'Long session complete · High Five!'
              : 'Focus session complete!',
        StudyBuddyState.cancelled => 'Session ended early',
        StudyBuddyState.breakTime =>
          'Break · ${s.breakActivity?.title ?? 'Relaxing'}',
      };

  String _speechBubbleText(StudyBuddySession s) => switch (s.state) {
        StudyBuddyState.sleeping =>
          "I'm still sleeping... Tap me to wake me up!",
        StudyBuddyState.awake =>
          'Hey! Ready to study together? Let\'s make it productive!',
        StudyBuddyState.choosing => 'How long do you want to study?',
        StudyBuddyState.running => 'You got this! I\'m studying right beside you.',
        StudyBuddyState.paused => 'Take a breath — press Resume whenever ready.',
        StudyBuddyState.completed => s.qualifiesForHighFive
            ? (s.highFiveTapped
                ? 'High Five! What an amazing focus streak!'
                : 'YOU DID IT!! Come on, tap my paw for a HIGH FIVE!')
            : 'That was great! You\'re making steady progress!',
        StudyBuddyState.cancelled =>
          'Every few minutes count. Ready to start fresh anytime.',
        StudyBuddyState.breakTime =>
          'Break time! ${s.breakActivity?.emoji ?? '✨'} ${s.breakActivity?.subtitle ?? 'Relaxing for a bit...'}',
      };

  Widget _buildControlsForState({
    required StudyBuddySession session,
    required StudyBuddyNotifier notifier,
    required Color accent,
    required Color textPrimary,
    required Color textSecondary,
    required Color borderCol,
    required String headingFont,
  }) {
    final onAccent =
        accent.computeLuminance() > 0.55 ? Colors.black87 : Colors.white;

    switch (session.state) {
      case StudyBuddyState.sleeping:
        return Column(
          children: [
            Text(
              'Tap BunBun above or press Wake Up to start your focus session.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: textSecondary),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const Key('bunbun_wake_button'),
                style: FilledButton.styleFrom(
                  backgroundColor: accent,
                  foregroundColor: onAccent,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.wb_sunny_outlined, size: 18),
                label: const Text('Wake Up'),
                onPressed: notifier.wakeUp,
              ),
            ),
          ],
        );

      case StudyBuddyState.awake:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilledButton(
              key: const Key('bunbun_lets_go_button'),
              style: FilledButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: onAccent,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: notifier.openDurationPicker,
              child: const Text('Yes! Let\'s go'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              key: const Key('bunbun_defer_button'),
              onPressed: notifier.deferForLater,
              child: const Text('Maybe later'),
            ),
            const SizedBox(height: 8),
            TextButton(
              key: const Key('bunbun_quick_break_button'),
              onPressed: notifier.startBreak,
              child: const Text('Just a break for now'),
            ),
          ],
        );

      case StudyBuddyState.choosing:
        const presets = [15, 30, 45, 60];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Selected: $_selectedPresetMinutes min'
              '${_selectedPresetMinutes > 30 ? ' (High-Five eligible!)' : ''}',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: headingFont,
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                for (final mins in presets)
                  ChoiceChip(
                    key: Key('bunbun_preset_$mins'),
                    label: Text('$mins min'),
                    selected: _selectedPresetMinutes == mins,
                    onSelected: (_) =>
                        setState(() => _selectedPresetMinutes = mins),
                  ),
                ActionChip(
                  key: const Key('bunbun_custom_time_button'),
                  avatar: const Icon(Icons.timer_outlined, size: 16),
                  label: const Text('Custom time'),
                  onPressed: _showCustomDurationDialog,
                ),
              ],
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              key: const Key('bunbun_start_focus_button'),
              style: FilledButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: onAccent,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.play_arrow_rounded),
              label: Text('Start Focus ($_selectedPresetMinutes:00)'),
              onPressed: () => notifier.startSession(
                Duration(minutes: _selectedPresetMinutes),
              ),
            ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: notifier.deferForLater,
              child: const Text('Not right now'),
            ),
          ],
        );

      case StudyBuddyState.running:
      case StudyBuddyState.paused:
        final isPaused = session.state == StudyBuddyState.paused;
        return Column(
          children: [
            SizedBox(
              width: 148,
              height: 148,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CustomPaint(
                    size: const Size(148, 148),
                    painter: _StudyProgressRingPainter(
                      progress: session.progressFraction,
                      accent: accent,
                      trackColor: borderCol,
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        session.formattedRemaining,
                        key: const Key('bunbun_timer_display'),
                        style: TextStyle(
                          fontFamily: headingFont,
                          fontSize: 30,
                          fontWeight: FontWeight.w800,
                          color: textPrimary,
                        ),
                      ),
                      Text(
                        isPaused ? 'Paused' : 'Time Left',
                        style: TextStyle(fontSize: 12, color: textSecondary),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    key: const Key('bunbun_pause_resume_button'),
                    style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: onAccent,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    icon: Icon(
                      isPaused
                          ? Icons.play_arrow_rounded
                          : Icons.pause_rounded,
                    ),
                    label: Text(isPaused ? 'Resume' : 'Pause'),
                    onPressed: isPaused ? notifier.resume : notifier.pause,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    key: const Key('bunbun_stop_button'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    icon: const Icon(Icons.stop_rounded),
                    label: const Text('Stop'),
                    onPressed: notifier.cancelSession,
                  ),
                ),
              ],
            ),
          ],
        );

      case StudyBuddyState.completed:
        if (session.qualifiesForHighFive && !session.highFiveTapped) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'You focused for ${(session.accumulatedStudySeconds / 60).floor()}+ minutes straight!',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: headingFont,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                key: const Key('bunbun_high_five_button'),
                style: FilledButton.styleFrom(
                  backgroundColor: accent,
                  foregroundColor: onAccent,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                icon: const Icon(Icons.front_hand_rounded),
                label: const Text('Tap the Paw — High Five!'),
                onPressed: () {
                  HapticFeedback.mediumImpact();
                  notifier.tapHighFive();
                },
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: notifier.startBreak,
                child: const Text('Continue to Break'),
              ),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              session.highFiveTapped
                  ? 'High Five complete! BunBun is proud of you.'
                  : 'Great study session! Ready for your next step?',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: headingFont,
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              key: const Key('bunbun_start_again_button'),
              style: FilledButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: onAccent,
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
              onPressed: notifier.startAnotherSession,
              child: const Text('Start Another Session'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              key: const Key('bunbun_take_break_button'),
              onPressed: notifier.startBreak,
              child: const Text('Take a Break'),
            ),
          ],
        );

      case StudyBuddyState.cancelled:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: onAccent,
              ),
              onPressed: notifier.startAnotherSession,
              child: const Text('Choose New Time'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: notifier.deferForLater,
              child: const Text('Let BunBun Sleep'),
            ),
          ],
        );

      case StudyBuddyState.breakTime:
        final act = session.breakActivity ?? BunBunBreakActivity.justRelaxing;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              key: const Key('bunbun_break_activity_card'),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Text(act.emoji, style: const TextStyle(fontSize: 26)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'BunBun chose: ${act.title}',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: textPrimary,
                          ),
                        ),
                        Text(
                          act.subtitle,
                          style: TextStyle(fontSize: 12, color: textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: onAccent,
              ),
              onPressed: notifier.startAnotherSession,
              child: const Text('Back to Study'),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: notifier.deferForLater,
              child: const Text('Let BunBun Nap'),
            ),
          ],
        );
    }
  }
}

class _StudyProgressRingPainter extends CustomPainter {
  const _StudyProgressRingPainter({
    required this.progress,
    required this.accent,
    required this.trackColor,
  });

  final double progress;
  final Color accent;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 8;
    const strokeW = 9.0;

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = trackColor.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeW,
    );

    final sweep = (progress.clamp(0.0, 1.0)) * math.pi * 2;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      sweep,
      false,
      Paint()
        ..color = accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeW
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _StudyProgressRingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.accent != accent ||
      oldDelegate.trackColor != trackColor;
}
