import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:dear_diary/core/theme_engine/sanctuary_theme_id.dart';
import 'package:dear_diary/domain/entities/gratitude_note.dart';
import 'package:dear_diary/presentation/widgets/gratitude_jar_painter.dart';
import 'package:dear_diary/services/gratitude/gratitude_milestone.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Section 07 — Gratitude Jar Milestones (25% / 50% / 75% Final Design)', () {
    test('exact fill thresholds never round up early (149/200 stays 50%, 150/200 reaches 75%)', () {
      expect(GratitudeMilestone.stageFor(0, 200), GratitudeJarStage.base);
      expect(GratitudeMilestone.stageFor(49, 200), GratitudeJarStage.base);
      expect(GratitudeMilestone.flooredPercent(49, 200), 24);

      expect(GratitudeMilestone.stageFor(50, 200), GratitudeJarStage.lattice25);
      expect(GratitudeMilestone.stageFor(99, 200), GratitudeJarStage.lattice25);
      expect(GratitudeMilestone.flooredPercent(99, 200), 49);

      expect(GratitudeMilestone.stageFor(100, 200), GratitudeJarStage.crowned50);
      expect(GratitudeMilestone.stageFor(149, 200), GratitudeJarStage.crowned50);
      expect(GratitudeMilestone.flooredPercent(149, 200), 74);
      expect(GratitudeMilestone.stageFor(149, 200).hasVinesAndLeaves, isFalse);

      expect(GratitudeMilestone.stageFor(150, 200), GratitudeJarStage.vineCrown75);
      expect(GratitudeMilestone.flooredPercent(150, 200), 75);
      expect(GratitudeMilestone.stageFor(150, 200).hasLattice, isTrue);
      expect(GratitudeMilestone.stageFor(150, 200).hasArchedLidAndCrystal, isTrue);
      expect(GratitudeMilestone.stageFor(150, 200).hasEngravedPlaque, isTrue);
      expect(GratitudeMilestone.stageFor(150, 200).hasVinesAndLeaves, isTrue);

      expect(GratitudeMilestone.stageFor(151, 200), GratitudeJarStage.vineCrown75);
      expect(GratitudeMilestone.stageFor(200, 200), GratitudeJarStage.sealed100);
      expect(GratitudeMilestone.stageFor(200, 200).hasVinesAndLeaves, isTrue);
    });

    test('engraved plaque uses permitted display name and falls back to blank plaque when missing or generic', () {
      expect(GratitudeMilestone.sanitizeEngravingName('Awab'), 'Awab');
      expect(GratitudeMilestone.sanitizeEngravingName('  Sara Khan  '), 'Sara Khan');
      expect(GratitudeMilestone.sanitizeEngravingName(null), isNull);
      expect(GratitudeMilestone.sanitizeEngravingName('   '), isNull);
      expect(GratitudeMilestone.sanitizeEngravingName('My journal'), isNull);
      expect(GratitudeMilestone.sanitizeEngravingName('Guest'), isNull);
    });

    test('700ms 75% flourish triggers strictly once per jar cycle and never replays on restore, retry, theme switch, or re-entry', () async {
      expect(GratitudeMilestone.vineFlourishDuration, const Duration(milliseconds: 700));

      // Below threshold: does not trigger
      final below = await GratitudeMilestone.evaluateCommittedCrossing(
        jarId: 'jar_cycle_1',
        previousCount: 148,
        newCount: 149,
        maxNotes: 200,
        reducedMotion: false,
      );
      expect(below, isFalse);
      expect(await GratitudeMilestone.is75FlourishConsumed('jar_cycle_1'), isFalse);

      // First committed crossing 149 -> 150 triggers flourish ONCE
      final firstCrossing = await GratitudeMilestone.evaluateCommittedCrossing(
        jarId: 'jar_cycle_1',
        previousCount: 149,
        newCount: 150,
        maxNotes: 200,
        reducedMotion: false,
      );
      expect(firstCrossing, isTrue);
      expect(await GratitudeMilestone.is75FlourishConsumed('jar_cycle_1'), isTrue);

      // Replay attempt after deletion/re-add, retry, restore, or re-entry is blocked
      final replayAttempt = await GratitudeMilestone.evaluateCommittedCrossing(
        jarId: 'jar_cycle_1',
        previousCount: 149,
        newCount: 150,
        maxNotes: 200,
        reducedMotion: false,
      );
      expect(replayAttempt, isFalse);

      // Lite / reduced-motion crossing marks consumed silently without animation
      final liteCrossing = await GratitudeMilestone.evaluateCommittedCrossing(
        jarId: 'jar_cycle_lite',
        previousCount: 149,
        newCount: 150,
        maxNotes: 200,
        reducedMotion: true,
      );
      expect(liteCrossing, isFalse);
      expect(await GratitudeMilestone.is75FlourishConsumed('jar_cycle_lite'), isTrue);

      // Independent new jar cycle earns its own one-time flourish
      final newCycle = await GratitudeMilestone.evaluateCommittedCrossing(
        jarId: 'jar_cycle_2',
        previousCount: 149,
        newCount: 150,
        maxNotes: 200,
        reducedMotion: false,
      );
      expect(newCycle, isTrue);
    });

    testWidgets('GratitudeJarPainter renders 0%, 25%, 50%, 75% across all 6 themes (with & without name, hinged lid open)', (tester) async {
      List<GratitudeNote> makeNotes(int count) => List.generate(
            count,
            (i) => GratitudeNote(
              id: 'n_$i',
              userId: 'u-1',
              jarId: 'jar_1',
              note: 'Grateful moment $i',
              createdAt: DateTime(2026, 12, 1),
              colorCode: 0xFFE5A93C,
            ),
          );

      for (final themeId in SanctuaryThemeId.values) {
        for (final count in [10, 50, 100, 150]) {
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: Center(
                  child: CustomPaint(
                    size: const Size(256, 356),
                    painter: GratitudeJarPainter(
                      notes: makeNotes(count),
                      maxNotes: 200,
                      isDark: false,
                      sanctuaryId: themeId,
                      engravedName: count == 150 ? 'Awab' : null,
                      lidOpenProgress: count == 150 ? 0.8 : 0.0,
                      vineGrowthProgress: 1.0,
                      crystalHighlightProgress: count == 150 ? 0.5 : 0.0,
                      accentOverride: const Color(0xFF8B5CF6),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pump();
          expect(tester.takeException(), isNull,
              reason: 'Painter threw for $themeId at $count/200');
        }
      }
    });
  });
}
