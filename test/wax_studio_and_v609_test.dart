import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:dear_diary/core/constants/app_constants.dart';
import 'package:dear_diary/core/theme_engine/sanctuary_theme_tokens.dart';
import 'package:dear_diary/domain/entities/notebook_settings.dart';
import 'package:dear_diary/domain/entities/wax_seal_snapshot.dart';
import 'package:dear_diary/presentation/providers/diary_providers.dart';
import 'package:dear_diary/presentation/screens/today/today_screen.dart';
import 'package:dear_diary/presentation/screens/workshop/wax_seal_carver_screen.dart';
import 'package:dear_diary/services/security/stamp_service.dart';

import 'helpers/app_overrides.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('v6.0.9 Release Polish — Classic Cover, Timeline, Dark Ink & Version Parity', () {
    test('Classic cover artwork is distinct from Storybook and both WebP assets exist', () {
      expect(
        SanctuaryThemeRegistry.classic.assets.heroDay,
        isNot(equals(SanctuaryThemeRegistry.storybook.assets.heroDay)),
      );
      expect(
        SanctuaryThemeRegistry.classic.assets.heroNight,
        isNot(equals(SanctuaryThemeRegistry.storybook.assets.heroNight)),
      );
      expect(
        File(SanctuaryThemeRegistry.classic.assets.heroDay).existsSync(),
        isTrue,
      );
      expect(
        File(SanctuaryThemeRegistry.classic.assets.heroNight).existsSync(),
        isTrue,
      );
    });

    test('pubspec.yaml and AppConstants version match cleanly (7.0.0+16)', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      expect(
        pubspec,
        contains(
          'version: ${AppConstants.appVersionName}+${AppConstants.appVersionCode}',
        ),
      );
      expect(AppConstants.appVersionName, '7.0.0');
      expect(AppConstants.appVersionCode, 16);
    });

    test('Dark-mode accessible ink delivers >= 4.5:1 contrast on dark paper without mutating settings', () {
      const defaults = NotebookSettings();
      final darkPaper = resolvePaper(defaults, Brightness.dark);
      final rawInk = resolveInk(defaults);
      final accessibleInk = resolveAccessibleInk(defaults, darkPaper.page);

      expect(contrastRatio(rawInk, darkPaper.page), lessThan(2.0));
      expect(contrastRatio(accessibleInk, darkPaper.page), greaterThan(10.0));
      expect(accessibleInk, const Color(0xFFF0DECA));
      // Light mode keeps original darkBrown ink untouched
      final lightPaper = resolvePaper(defaults, Brightness.light);
      expect(resolveAccessibleInk(defaults, lightPaper.page), rawInk);
    });

    testWidgets(
      'Classic TodayScreen displays historical entries right on Timeline even when zero entries exist for today',
      (tester) async {
        final o = AppTestOverrides();
        addTearDown(o.dispose);
        final container = ProviderContainer(overrides: o.overrides);
        addTearDown(container.dispose);

        await container.read(diaryRepositoryProvider).create(
              entryDate: DateTime(2026, 6, 27),
              title: 'Past June Memory',
              content: 'Visible immediately on Classic Timeline.',
            );

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MediaQuery(
              data: MediaQueryData(disableAnimations: true),
              child: MaterialApp(home: TodayScreen()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Past June Memory'), findsOneWidget);
        expect(
          find.text('Visible immediately on Classic Timeline.'),
          findsOneWidget,
        );
        expect(find.textContaining('27 Jun 2026'), findsOneWidget);
      },
    );
  });

  group('Wax Studio Kit — Immutable Snapshots, Persistence Failure & Custom Signatures', () {
    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      StampService.instance.resetCache();
      StampService.instance.testWriteOverride = null;
    });

    tearDown(() {
      StampService.instance.testWriteOverride = null;
      StampService.instance.resetCache();
    });

    test('Legacy records decode cleanly without overwriting stored preferences', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'dear_diary_stamp_entry_legacy-1': jsonEncode({
          'stampedAt': '2026-06-27T20:01:00.000',
          'motif': 'quillInk',
          'waxColor': 'crimson',
          'initials': 'AH',
        }),
      });
      StampService.instance.resetCache();

      final stamp = await StampService.instance.getEntryStamp('legacy-1');
      expect(stamp, isNotNull);
      expect(stamp!.design.shape, 'circle');
      expect(stamp.design.border, 'ropeTwist');
      expect(stamp.design.waxColorName, 'Crimson');
      expect(stamp.design.dusting, 'none');
      expect(stamp.design.underlay, 'none');
      expect(stamp.design.initialsText, 'AH');
    });

    test('Stamping captures immutable snapshot; later default changes never mutate historical entries', () async {
      const jadeShield = WaxSealSnapshot(
        shape: 'shield',
        motif: 'botanicalBranch',
        border: 'doubleRing',
        waxColorName: 'Emerald Jade',
        dusting: 'goldLeaf',
        underlay: 'satinRibbon',
        patinaIntensity: 0.25,
      );
      await StampService.instance.saveDefaultSeal(jadeShield.toJson());

      final stampedAt = DateTime(2026, 12, 24, 20, 15);
      await StampService.instance.stampEntry(
        'entry-jade',
        stampedAt: stampedAt,
      );

      // Now user switches Wax Studio default to Midnight Blue Heart
      const heartBlue = WaxSealSnapshot(
        shape: 'heart',
        motif: 'roseBlossom',
        border: 'laurelWreath',
        waxColorName: 'Midnight Blue',
      );
      await StampService.instance.saveDefaultSeal(heartBlue.toJson());

      // Simulate cold restart
      StampService.instance.resetCache();

      final restored = await StampService.instance.getEntryStamp('entry-jade');
      expect(restored, isNotNull);
      expect(restored!.stampedAt, stampedAt);
      expect(restored.design.shape, 'shield');
      expect(restored.design.motif, 'botanicalBranch');
      expect(restored.design.border, 'doubleRing');
      expect(restored.design.waxColorName, 'Emerald Jade');
      expect(restored.design.dusting, 'goldLeaf');
      expect(restored.design.underlay, 'satinRibbon');
      expect(restored.design.patinaIntensity, 0.25);
    });

    test('Persistence failure throws and NEVER mutates in-memory stamped cache', () async {
      StampService.instance.testWriteOverride = (key, value) async => false;

      await expectLater(
        StampService.instance.stampEntry('entry-fail'),
        throwsA(isA<StateError>()),
      );
      expect(await StampService.instance.isEntryStamped('entry-fail'), isFalse);
    });

    test('Custom handwritten signature persists across restarts and embeds in WaxSealSnapshot', () async {
      final sig = SavedCustomSignature(
        id: 'sig-1',
        name: 'Awab Sign',
        strokes: const [
          [
            [0.15, 0.65],
            [0.42, 0.28],
            [0.78, 0.62],
          ],
        ],
        createdAt: DateTime(2026, 12, 24),
      );
      await StampService.instance.saveCustomSignature(sig);

      final customSeal = WaxSealSnapshot(
        shape: 'circle',
        motif: 'customSignature',
        border: 'ropeTwist',
        waxColorName: 'Crimson',
        customSignatureStrokes: sig.strokes,
        customSignatureId: sig.id,
      );
      await StampService.instance.stampEntry('entry-signed', design: customSeal);

      StampService.instance.resetCache();

      final savedSigs = await StampService.instance.getSavedSignatures();
      expect(savedSigs.length, 1);
      expect(savedSigs.single.name, 'Awab Sign');
      expect(savedSigs.single.strokes.single.length, 3);

      final stamped = await StampService.instance.getEntryStamp('entry-signed');
      expect(stamped!.design.motif, 'customSignature');
      expect(stamped.design.hasCustomSignature, isTrue);
      expect(stamped.design.customSignatureId, 'sig-1');
    });

    testWidgets(
      'Wax Studio renders all 5 tabs and lets user draw & save a Custom Sign on the signature board',
      (tester) async {
        await tester.pumpWidget(
          const ProviderScope(
            child: MediaQuery(
              data: MediaQueryData(
                size: Size(412, 860),
                disableAnimations: true,
              ),
              child: MaterialApp(home: WaxSealCarverScreen()),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.text('Wax Studio'), findsOneWidget);
        expect(find.byKey(const Key('wax_tab_wax')), findsOneWidget);
        expect(find.byKey(const Key('wax_tab_shape')), findsOneWidget);
        expect(find.byKey(const Key('wax_tab_motif')), findsOneWidget);
        expect(find.byKey(const Key('wax_tab_border')), findsOneWidget);
        expect(find.byKey(const Key('wax_tab_finish')), findsOneWidget);

        // Open Motif tab -> tap Add Custom Sign button
        await tester.tap(find.byKey(const Key('wax_tab_motif')));
        await tester.pump();
        expect(
          find.byKey(const Key('wax_add_custom_sign_button')),
          findsOneWidget,
        );

        await tester.ensureVisible(
          find.byKey(const Key('wax_add_custom_sign_button')),
        );
        await tester.tap(find.byKey(const Key('wax_add_custom_sign_button')));
        await tester.pumpAndSettle();

        expect(find.text('Custom Sign Board'), findsOneWidget);
        final board = find.byKey(const Key('wax_signature_pad_canvas'));
        expect(board, findsOneWidget);

        // Draw a stroke on the signature board
        final rect = tester.getRect(board);
        final gesture = await tester.startGesture(
          Offset(rect.left + 40, rect.center.dy),
        );
        await gesture.moveBy(const Offset(90, -30));
        await gesture.moveBy(const Offset(80, 40));
        await gesture.up();
        await tester.pump();

        // Save & apply the signature
        await tester.ensureVisible(
          find.byKey(const Key('signature_save_apply_button')),
        );
        await tester.tap(find.byKey(const Key('signature_save_apply_button')));
        await tester.pumpAndSettle();

        // Verify signature saved persistently and studio returned cleanly
        final sigs = await StampService.instance.getSavedSignatures();
        expect(sigs.length, 1);
        expect(find.text('Edit Custom Sign on Stamp'), findsOneWidget);
      },
    );
  });
}
