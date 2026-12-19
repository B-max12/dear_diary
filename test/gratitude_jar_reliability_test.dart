import 'dart:io';

import 'package:dear_diary/domain/entities/app_customizations.dart';
import 'package:dear_diary/domain/entities/gratitude_jar.dart';
import 'package:dear_diary/domain/entities/gratitude_note.dart';
import 'package:dear_diary/presentation/providers/customization_providers.dart';
import 'package:dear_diary/presentation/providers/gratitude_providers.dart';
import 'package:dear_diary/presentation/screens/gratitude/gratitude_jar_screen.dart';
import 'package:dear_diary/services/gratitude/gratitude_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/app_overrides.dart';

class _InMemoryGratitudeService extends GratitudeService {
  _InMemoryGratitudeService({this.failNextSave = false});

  final List<GratitudeNote> stored = <GratitudeNote>[];
  bool failNextSave;

  @override
  Future<List<GratitudeJar>> loadJars() async => [
        GratitudeJar(
          id: 'jar_1',
          name: 'Jar #1',
          startDate: DateTime(2026, 1, 1),
        ),
      ];

  @override
  Future<List<GratitudeNote>> loadNotes(String userId) async =>
      List<GratitudeNote>.from(stored);

  @override
  Future<void> saveNotes(List<GratitudeNote> notes) async {
    if (failNextSave) {
      failNextSave = false;
      throw const FileSystemException('Simulated disk full');
    }
    stored
      ..clear()
      ..addAll(notes);
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Section 07 — Gratitude Jar Durability & Crash Safety', () {
    test('Atomic disk persistence survives relaunch across service instances', () async {
      final tempDir = await Directory.systemTemp.createTemp('jar_disk_');
      addTearDown(() async {
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });

      final writer = GratitudeService(directoryResolver: () async => tempDir);
      final saved = await writer.addNote(
        userId: 'u-1',
        text: 'Grateful for quiet autumn rain.',
      );
      expect(saved.note, 'Grateful for quiet autumn rain.');

      // Fresh instance simulating app relaunch
      final relaunched = GratitudeService(directoryResolver: () async => tempDir);
      final loaded = await relaunched.loadNotes('u-1');
      expect(loaded, hasLength(1));
      expect(loaded.single.id, saved.id);
      expect(loaded.single.note, 'Grateful for quiet autumn rain.');
    });

    testWidgets(
      'Roll & Drop saves exactly once before animation, stays on screen (never exits), works in Lite/reduced-motion',
      (tester) async {
        final service = _InMemoryGratitudeService();
        final o = AppTestOverrides();
        addTearDown(o.dispose);
        final container = ProviderContainer(
          overrides: [
            ...o.overrides,
            gratitudeServiceProvider.overrideWithValue(service),
          ],
        );
        addTearDown(container.dispose);

        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(
              home: MediaQuery(
                data: MediaQueryData(
                  size: Size(390, 844),
                  disableAnimations: true,
                ),
                child: GratitudeJarScreen(),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));

        await tester.tap(find.text('Drop a Note'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        await tester.enterText(
          find.byType(TextField),
          'Grateful for quiet autumn rain.',
        );
        await tester.pump(const Duration(milliseconds: 60));

        // Rapid double-tap must save ONCE and NEVER pop GratitudeJarScreen
        final rollBtn = find.byKey(const Key('jar_roll_and_drop_button'));
        await tester.ensureVisible(rollBtn);
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(rollBtn);
        await tester.tap(rollBtn, warnIfMissed: false);
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.byType(GratitudeJarScreen), findsOneWidget);
        expect(service.stored, hasLength(1));
        expect(service.stored.single.note, 'Grateful for quiet autumn rain.');
      },
    );

    testWidgets(
      'Failed storage retains draft inside sheet for retry and succeeds on retry',
      (tester) async {
        final service = _InMemoryGratitudeService(failNextSave: true);
        final o = AppTestOverrides();
        addTearDown(o.dispose);
        final container = ProviderContainer(
          overrides: [
            ...o.overrides,
            gratitudeServiceProvider.overrideWithValue(service),
          ],
        );
        addTearDown(container.dispose);

        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(
              home: MediaQuery(
                data: MediaQueryData(
                  size: Size(390, 844),
                  disableAnimations: true,
                ),
                child: GratitudeJarScreen(),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));

        await tester.tap(find.text('Drop a Note'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        await tester.enterText(find.byType(TextField), 'Retryable blessing');
        await tester.pump(const Duration(milliseconds: 60));

        // First tap fails -> sheet remains open with draft intact
        final rollBtn = find.byKey(const Key('jar_roll_and_drop_button'));
        await tester.ensureVisible(rollBtn);
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(rollBtn);
        await tester.pump(const Duration(milliseconds: 250));

        expect(find.textContaining('Your draft is still here'), findsOneWidget);
        expect(find.text('Retryable blessing'), findsOneWidget);
        expect(service.stored, isEmpty);

        // Retry succeeds
        await tester.tap(rollBtn);
        await tester.pump(const Duration(milliseconds: 250));

        expect(service.stored, hasLength(1));
        expect(service.stored.single.note, 'Retryable blessing');
      },
    );

    testWidgets('Distinct theme vessels render cleanly for all 5 sanctuaries', (
      tester,
    ) async {
      final service = _InMemoryGratitudeService();
      await service.addNote(userId: 'u-1', text: 'Shared blessing across themes');

      final o = AppTestOverrides();
      addTearDown(o.dispose);
      final container = ProviderContainer(
        overrides: [
          ...o.overrides,
          gratitudeServiceProvider.overrideWithValue(service),
        ],
      );
      addTearDown(container.dispose);

      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      for (final style in const [
        AppUiStyle.villageCartoon,
        AppUiStyle.oldTypewriter,
        AppUiStyle.glassmorphism,
        AppUiStyle.chineseLook,
        AppUiStyle.polymorphism,
      ]) {
        await container.read(appCustomizationsProvider.notifier).setUiStyle(style);
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(
              home: MediaQuery(
                data: MediaQueryData(
                  size: Size(390, 844),
                  disableAnimations: true,
                ),
                child: GratitudeJarScreen(),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 180));
        expect(tester.takeException(), isNull,
            reason: 'Theme $style must render Gratitude Jar cleanly');
        expect(find.textContaining('1 / 200 blessings'), findsOneWidget);
      }
    });
  });
}
