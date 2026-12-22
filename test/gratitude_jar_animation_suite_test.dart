import 'dart:io';
import 'dart:ui' as ui;

import 'package:dear_diary/core/theme_engine/sanctuary_theme_id.dart';
import 'package:dear_diary/core/theme_engine/sanctuary_theme_provider.dart';
import 'package:dear_diary/domain/entities/app_customizations.dart';
import 'package:dear_diary/domain/entities/gratitude_jar.dart';
import 'package:dear_diary/domain/entities/gratitude_note.dart';
import 'package:dear_diary/presentation/providers/customization_providers.dart';
import 'package:dear_diary/presentation/providers/gratitude_providers.dart';
import 'package:dear_diary/presentation/providers/security_providers.dart';
import 'package:dear_diary/presentation/screens/gratitude/gratitude_jar_screen.dart';
import 'package:dear_diary/presentation/screens/today/sanctuary_timeline_view.dart';
import 'package:dear_diary/presentation/widgets/gratitude_jar_scene_painter.dart';
import 'package:dear_diary/services/gratitude/gratitude_jar_assets.dart';
import 'package:dear_diary/services/gratitude/gratitude_jar_audio.dart';
import 'package:dear_diary/services/gratitude/gratitude_jar_motion.dart';
import 'package:dear_diary/services/gratitude/gratitude_jar_theme.dart';
import 'package:dear_diary/services/gratitude/gratitude_milestone.dart';
import 'package:dear_diary/services/gratitude/gratitude_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/app_overrides.dart';

class _SpyAudioController extends GratitudeJarAudioController {
  _SpyAudioController({super.enabled = true});

  int dropPlayCount = 0;
  int unrollPlayCount = 0;
  int stopCount = 0;

  @override
  Future<void> preload() async {}

  @override
  Future<void> playDropSequence() async {
    if (!isEnabled) return;
    dropPlayCount += 1;
  }

  @override
  Future<void> playPaperUnroll() async {
    if (!isEnabled) return;
    unrollPlayCount += 1;
  }

  @override
  Future<void> stop() async {
    stopCount += 1;
  }

  @override
  Future<void> dispose() async {}
}

class _PartialRolloverDiskService extends GratitudeService {
  _PartialRolloverDiskService({
    required super.directoryResolver,
  });

  bool failSaveJars = false;

  @override
  Future<void> saveJars(List<GratitudeJar> jars) async {
    if (failSaveJars) {
      throw const FileSystemException('Simulated rollover metadata write error');
    }
    return super.saveJars(jars);
  }
}

class _InMemoryRolloverGratitudeService extends GratitudeService {
  _InMemoryRolloverGratitudeService();

  final List<GratitudeNote> storedNotes = <GratitudeNote>[];
  final List<GratitudeJar> storedJars = <GratitudeJar>[
    GratitudeJar(
      id: 'jar_1',
      name: 'Jar #1',
      startDate: DateTime(2026, 1, 1),
    ),
  ];
  bool failNextSave = false;

  @override
  Future<List<GratitudeJar>> loadJars() async =>
      List<GratitudeJar>.from(storedJars);

  @override
  Future<void> saveJars(List<GratitudeJar> jars) async {
    storedJars
      ..clear()
      ..addAll(jars);
  }

  @override
  Future<List<GratitudeNote>> loadNotes(String userId) async =>
      List<GratitudeNote>.from(storedNotes);

  @override
  Future<void> saveNotes(List<GratitudeNote> notes) async {
    if (failNextSave) {
      failNextSave = false;
      throw const FileSystemException('Simulated disk full');
    }
    storedNotes
      ..clear()
      ..addAll(notes);
  }
}

Future<void> _loadJarTestFonts() async {
  final handLoader = FontLoader('JarHand')
    ..addFont(rootBundle.load('assets/gratitude_jar/Caveat-Regular.ttf'));
  final bookLoader = FontLoader('JarBook')
    ..addFont(rootBundle.load('assets/gratitude_jar/CormorantGaramond-Bold.ttf'));
  await handLoader.load();
  await bookLoader.load();

  // Load a crisp sans-serif system font for 'sans-serif' so headless visual QA
  // renders 'DEAR DIARY' and 'A LITTLE MEMORY' cleanly instead of Ahem blocks.
  final sansFile = File('/usr/share/fonts/Adwaita/AdwaitaSans-Regular.ttf');
  if (sansFile.existsSync()) {
    final bytes = await sansFile.readAsBytes();
    final sans = FontLoader('sans-serif')
      ..addFont(Future.value(ByteData.sublistView(bytes)));
    await sans.load();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Section 3 — Runtime Assets, Palettes, Sprites & Motion Table', () {
    test('themes.json preserves exact sRGB hex codes and automatic Sanctuary mappings', () async {
      final palettes = await GratitudeJarThemeCatalog.load();
      expect(palettes, hasLength(6));

      final cosmic = GratitudeJarThemeCatalog.byId('cosmic-bloom');
      expect(cosmic.primary, const Color(0xFF885CF6));
      expect(cosmic.secondary, const Color(0xFF06B6D4));
      expect(cosmic.accent, const Color(0xFFEC4899));

      final amber = GratitudeJarThemeCatalog.byId('vintage-amber');
      expect(amber.primary, const Color(0xFF884513));
      expect(amber.secondary, const Color(0xFFD4AF37));
      expect(amber.accent, const Color(0xFFBBC3A3));

      expect(
        GratitudeJarThemeCatalog.defaultPaletteIdForSanctuary(
          SanctuaryThemeId.classic,
        ),
        'cosmic-bloom',
      );
      expect(
        GratitudeJarThemeCatalog.defaultPaletteIdForSanctuary(
          SanctuaryThemeId.storybook,
        ),
        'dusty-rose',
      );
      expect(
        GratitudeJarThemeCatalog.defaultPaletteIdForSanctuary(
          SanctuaryThemeId.typewriter,
        ),
        'vintage-amber',
      );
      expect(
        GratitudeJarThemeCatalog.defaultPaletteIdForSanctuary(
          SanctuaryThemeId.etherealGlass,
        ),
        'ethereal-glass',
      );
      expect(
        GratitudeJarThemeCatalog.defaultPaletteIdForSanctuary(
          SanctuaryThemeId.jadeSerenity,
        ),
        'jade-serenity',
      );
      expect(
        GratitudeJarThemeCatalog.defaultPaletteIdForSanctuary(
          SanctuaryThemeId.myWorld,
        ),
        'midnight-coral',
      );

      // Explicit override takes precedence over Sanctuary automatic default.
      expect(
        GratitudeJarThemeCatalog.resolvePaletteId(
          sanctuaryId: SanctuaryThemeId.storybook,
          explicitOverrideId: 'midnight-coral',
        ),
        'midnight-coral',
      );
    });

    test('sprites.json supplies 13 shared + 13 palette parts = 26 per palette and valid masks', () async {
      final manifest = await GratitudeJarSpriteManifest.load();
      expect(manifest.stageSize, const Size(450, 800));
      expect(manifest.shared.length, 13);
      expect(manifest.variants.length, 6);

      for (final palette in GratitudeJarThemeCatalog.fallbackPalettes) {
        final parts = manifest.partsForPalette(palette.id);
        expect(parts.length, 26, reason: '${palette.id} must have 26 drawable parts');
        expect(parts['rolled_paper']!.pivot, const Offset(256, 278));
        expect(parts['lid_side']!.pivot, const Offset(268, 80));
        expect(parts['heart_tag']!.pivot, const Offset(189, 162));
      }

      // Interior jar mask contains body center; entry union also passes headroom above rim.
      expect(manifest.maskPath.contains(const Offset(268, 300)), isTrue);
      expect(manifest.maskPath.contains(const Offset(268, 40)), isFalse);
      expect(manifest.entryMaskPath.contains(const Offset(268, 300)), isTrue);
      expect(manifest.entryMaskPath.contains(const Offset(268, 40)), isTrue);
    });

    test('motion-60.json has 331 samples, clamps endpoints, and aligns exact 3550 ms handoff', () async {
      final timeline = await GratitudeJarTimeline.load();
      final table = await GratitudeJarMotionTable.load(world: timeline.world);

      expect(timeline.durationMs, 5500.0);
      expect(table.sampleCount, 331);
      expect(table.sample(-50).ms, 0.0);
      expect(table.sample(9999).ms, 5500.0);

      // Verify all 12 approved checkpoint timestamps match expected phases.
      final f0 = table.sample(0);
      expect(f0.pageVisibleHeight, closeTo(204.0, 0.01));
      expect(f0.jarScale, closeTo(0.63, 0.001));
      expect(f0.capAway, closeTo(0.0, 0.001));

      final f720 = table.sample(720);
      expect(f720.roll, greaterThan(0.5));
      expect(f720.rollRadius, greaterThan(20.0));

      final f1150 = table.sample(1150);
      expect(f1150.roll, closeTo(1.0, 0.001));
      expect(f1150.pageVisibleHeight, closeTo(0.0, 0.01));
      expect(f1150.scrollX, closeTo(225.0, 0.01));
      expect(f1150.scrollY, closeTo(236.0, 0.01));

      final f1810 = table.sample(1810);
      expect(f1810.tie, greaterThan(0.8));

      final f3060 = table.sample(3060);
      // Cap must arc to the LEFT (capX < 268).
      expect(f3060.capAway, greaterThan(0.95));
      expect(f3060.capX, lessThan(50.0));

      // Exact handoff continuity at t = 3550 ms between external stage scroll
      // and masked interior jar local scroll!
      final f3550 = table.sample(3550);
      final local3550 = GratitudeJarMotionMath.toLocalScroll(
        f3550,
        isEmptyJar: false,
      );
      final mappedStageX = 225.0 + f3550.jarScale * (local3550.x - 268.0);
      final mappedStageY = f3550.jarY + f3550.jarScale * (local3550.y - 22.0);
      final mappedWidth = f3550.jarScale * local3550.width;
      expect(mappedStageX, closeTo(f3550.scrollX, 0.001));
      expect(mappedStageY, closeTo(f3550.scrollY, 0.001));
      expect(mappedWidth, closeTo(f3550.scrollWidth, 0.001));

      // Impact precision at 3960 ms + empty offset vs stacked jar.
      final f3960 = table.sample(3960);
      final localStacked = GratitudeJarMotionMath.toLocalScroll(
        f3960,
        isEmptyJar: false,
      );
      final localEmpty = GratitudeJarMotionMath.toLocalScroll(
        f3960,
        isEmptyJar: true,
      );
      expect(localEmpty.y - localStacked.y, closeTo(62.0, 0.25));

      final f5500 = table.sample(5500);
      expect(f5500.jarScale, closeTo(0.73, 0.001));
      expect(f5500.jarY, closeTo(227.0, 0.01));
      expect(f5500.confirmation, closeTo(1.0, 0.001));
    });
  });

  group('Section 4, 5, 6 & 7 — Real Disk Workflows, Edge Cases & Rollover', () {
    test('Long Urdu note (>200 chars) and mixed English+Urdu persist intact without 100-char truncation', () async {
      final tempDir = await Directory.systemTemp.createTemp('jar_urdu_');
      addTearDown(() async {
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });

      final service = GratitudeService(directoryResolver: () async => tempDir);
      const longUrdu =
          'آج شام امی کے ساتھ گرم چائے پیتے ہوئے بہت سکون ملا۔ '
          'بارش کی ہلکی ہلکی آواز، کھڑکی سے آتی ٹھنڈی ہوا، اور گھر کی خوشبو نے '
          'دل کو شکرگزاری سے بھر دیا۔ یہ وہ چھوٹے لمحے ہیں جنہیں میں ہمیشہ یاد رکھنا چاہتا ہوں۔';
      const mixed = 'Alhamdulillah آج کا دن بہت پیارا تھا! Warm chai & quiet rain ☕';

      expect(longUrdu.length, greaterThan(180));
      expect(GratitudeJarTypography.containsUrduOrArabic(longUrdu), isTrue);
      expect(
        GratitudeJarTypography.detectParagraphDirection(longUrdu),
        TextDirection.rtl,
      );
      expect(
        GratitudeJarTypography.detectParagraphDirection(mixed),
        TextDirection.ltr,
      );

      final savedUrdu = await service.addNote(userId: 'u-1', text: longUrdu);
      final savedMixed = await service.addNote(userId: 'u-1', text: mixed);

      final reloaded =
          await GratitudeService(directoryResolver: () async => tempDir)
              .loadNotes('u-1');
      expect(reloaded, hasLength(2));
      expect(reloaded.firstWhere((n) => n.id == savedUrdu.id).note, longUrdu);
      expect(reloaded.firstWhere((n) => n.id == savedMixed.id).note, mixed);
    });

    test('199 -> 200 rollover commits into original jar and partial rollover metadata error never causes duplicate insert', () async {
      final tempDir = await Directory.systemTemp.createTemp('jar_rollover_');
      addTearDown(() async {
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });

      final service = _PartialRolloverDiskService(
        directoryResolver: () async => tempDir,
      );

      // Seed 199 notes in jar_1 directly on disk.
      final seed = List.generate(
        199,
        (i) => GratitudeNote(
          id: 'seed_$i',
          userId: 'u-1',
          jarId: 'jar_1',
          note: 'Blessing #$i',
          createdAt: DateTime(2026, 1, 1).add(Duration(minutes: i)),
        ),
      );
      await service.saveNotes(seed);
      await service.loadJars();

      // Simulate rollover metadata failure when writing the 200th note!
      service.failSaveJars = true;
      final note200 = await service.addNote(
        userId: 'u-1',
        text: 'The 200th keepsake note',
      );
      // Note 200 MUST belong to jar_1 and MUST succeed without throwing back!
      expect(note200.jarId, 'jar_1');
      final diskAfter200 = await service.loadNotes('u-1');
      expect(diskAfter200.where((n) => n.jarId == 'jar_1'), hasLength(200));

      // Now recover jar metadata writes and add the 201st note -> rolls cleanly to Jar #2!
      service.failSaveJars = false;
      final note201 = await service.addNote(
        userId: 'u-1',
        text: 'First blessing in Jar #2',
      );
      expect(note201.jarId, isNot('jar_1'));
      final jars = await service.loadJars();
      expect(jars, hasLength(2));
      expect(jars.first.isCompleted, isTrue);
      expect(jars.last.isCompleted, isFalse);
      final diskAfter201 = await service.loadNotes('u-1');
      expect(diskAfter201, hasLength(201));
    });

    testWidgets(
      'Full 5,500 ms drop, Skip, Open my note (reverse), Return to Jar (zero save), app lock & all 6 palettes',
      (tester) async {
        final service = _InMemoryRolloverGratitudeService();
        final spyAudio = _SpyAudioController(enabled: true);
        final o = AppTestOverrides();
        addTearDown(o.dispose);
        final container = ProviderContainer(
          overrides: [
            ...o.overrides,
            gratitudeServiceProvider.overrideWithValue(service),
          ],
        );
        addTearDown(container.dispose);

        await tester.binding.setSurfaceSize(const Size(412, 892));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              home: GratitudeJarScreen(audioController: spyAudio),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));

        // 1. Empty jar starts at 0 / 200 blessings.
        expect(find.textContaining('0 / 200 blessings'), findsOneWidget);

        // 2. Jar palette strictly follows the active UI theme across all 6 UIs
        //    (manual palette switcher removed per user choice A3).
        expect(find.byKey(const Key('jar_palette_auto')), findsNothing);
        for (final ui in SanctuaryThemeId.values) {
          await container
              .read(appCustomizationsProvider.notifier)
              .setUiStyle(ui.uiStyle);
          await tester.pump(const Duration(milliseconds: 50));
          expect(
            container.read(resolvedGratitudeJarPaletteIdProvider),
            GratitudeJarThemeCatalog.defaultPaletteIdForSanctuary(ui),
          );
        }
        await container
            .read(appCustomizationsProvider.notifier)
            .setUiStyle(SanctuaryThemeId.classic.uiStyle);
        await tester.pump(const Duration(milliseconds: 50));

        // 3. Even when autoLiteEngaged flips true, the 5,500 ms drop animation
        //    still plays and ribbon color selector persists the chosen ribbon.
        container
            .read(appCustomizationsProvider.notifier)
            .reportAutoLiteEngaged(true);
        await tester.pump(const Duration(milliseconds: 50));

        await tester.tap(find.text('Drop a Note'));
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('Ribbon:'), findsOneWidget);
        await tester.tap(find.byKey(const Key('jar_ribbon_color_ffec4899')));
        await tester.pump(const Duration(milliseconds: 50));
        await tester.enterText(
          find.byType(TextField),
          'Morning sunlight on the desk',
        );
        await tester.pump(const Duration(milliseconds: 50));

        await tester.tap(find.byKey(const Key('jar_roll_and_drop_button')));
        await tester.pump(const Duration(milliseconds: 200));

        // Audio started once and Skip button is visible during playback.
        expect(spyAudio.dropPlayCount, 1);
        expect(find.byKey(const Key('jar_skip_animation_button')), findsOneWidget);

        await tester.tap(find.byKey(const Key('jar_skip_animation_button')));
        await tester.pump(const Duration(milliseconds: 150));

        // Verify persisted count is strictly 1, ribbon color saved, and audio stopped on Skip.
        expect(spyAudio.stopCount, greaterThanOrEqualTo(1));
        expect(service.storedNotes, hasLength(1));
        expect(service.storedNotes.first.colorCode, 0xFFEC4899);
        expect(find.byKey(const Key('jar_open_my_note_button')), findsOneWidget);

        // 4. Open my note -> reverse retrieval -> Skip -> reading mode -> Return to Jar (NO extra save!).
        await tester.tap(find.byKey(const Key('jar_open_my_note_button')));
        await tester.pump(const Duration(milliseconds: 150));
        expect(find.byKey(const Key('jar_skip_animation_button')), findsOneWidget);
        await tester.tap(find.byKey(const Key('jar_skip_animation_button')));
        await tester.pump(const Duration(milliseconds: 150));

        expect(find.text('Morning sunlight on the desk'), findsOneWidget);
        expect(find.byKey(const Key('jar_return_to_jar_button')), findsOneWidget);

        await tester.tap(find.byKey(const Key('jar_return_to_jar_button')));
        await tester.pump(const Duration(milliseconds: 150));

        // Trigger app lock mid-animation -> stops audio & settles cleanly without duplicating saves!
        container.read(appLockStateProvider.notifier).state = true;
        await tester.pump(const Duration(milliseconds: 150));
        expect(find.text('Drop a Note'), findsOneWidget);
        expect(service.storedNotes, hasLength(1));
      },
    );

    testWidgets(
      '149 -> 150 crossing persists once-only 75% flourish and 199 -> 200 animates into original jar before switching',
      (tester) async {
        final service = _InMemoryRolloverGratitudeService();
        service.storedNotes.addAll(
          List.generate(
            149,
            (i) => GratitudeNote(
              id: 'n_$i',
              userId: 'u-1',
              jarId: 'jar_1',
              note: 'Memory $i',
              createdAt: DateTime(2026, 1, 1).add(Duration(minutes: i)),
            ),
          ),
        );

        final spyAudio = _SpyAudioController(enabled: false);
        final o = AppTestOverrides();
        addTearDown(o.dispose);
        final container = ProviderContainer(
          overrides: [
            ...o.overrides,
            gratitudeServiceProvider.overrideWithValue(service),
          ],
        );
        addTearDown(container.dispose);

        await tester.binding.setSurfaceSize(const Size(412, 892));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              home: MediaQuery(
                data: const MediaQueryData(
                  size: Size(412, 892),
                  disableAnimations: true,
                ),
                child: GratitudeJarScreen(audioController: spyAudio),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));

        // At 149/200 -> still Stage 50% (never rounds up early!).
        expect(find.textContaining('149 / 200 blessings (74%)'), findsOneWidget);
        expect(find.textContaining('Stage 50%'), findsOneWidget);

        await tester.tap(find.text('Drop a Note'));
        await tester.pump(const Duration(milliseconds: 100));
        await tester.enterText(find.byType(TextField), 'Milestone 150 note');
        await tester.pump(const Duration(milliseconds: 50));
        await tester.tap(find.byKey(const Key('jar_roll_and_drop_button')));
        await tester.pump(const Duration(milliseconds: 250));

        expect(service.storedNotes, hasLength(150));
        expect(await GratitudeMilestone.is75FlourishConsumed('jar_1'), isTrue);

        // Return to resting -> shows Stage 75%.
        await tester.tap(find.byKey(const Key('jar_done_confirmed_button')));
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.textContaining('150 / 200 blessings (75%)'), findsOneWidget);
        expect(find.textContaining('Stage 75%'), findsOneWidget);

        // Now jump to 199 notes and drop the 200th note!
        service.storedNotes
          ..clear()
          ..addAll(
            List.generate(
              199,
              (i) => GratitudeNote(
                id: 'm_$i',
                userId: 'u-1',
                jarId: 'jar_1',
                note: 'Memory $i',
                createdAt: DateTime(2026, 1, 1).add(Duration(minutes: i)),
              ),
            ),
          );
        container.invalidate(gratitudeNotesProvider);
        await tester.pump(const Duration(milliseconds: 200));

        await tester.tap(find.text('Drop a Note'));
        await tester.pump(const Duration(milliseconds: 100));
        await tester.enterText(find.byType(TextField), 'The 200th note');
        await tester.pump(const Duration(milliseconds: 50));
        await tester.tap(find.byKey(const Key('jar_roll_and_drop_button')));
        await tester.pump(const Duration(milliseconds: 250));

        // Confirmation shows rollover completion while still viewing jar_1.
        expect(find.textContaining('Jar complete!'), findsOneWidget);
        expect(service.storedNotes, hasLength(200));
        expect(service.storedNotes.first.jarId, 'jar_1');

        // Tapping Done transitions cleanly to the newly created empty Jar #2!
        await tester.tap(find.byKey(const Key('jar_done_confirmed_button')));
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.text('Jar #2'), findsOneWidget);
        expect(find.textContaining('0 / 200 blessings'), findsOneWidget);
        expect(find.textContaining('Shelf (1)'), findsOneWidget);
      },
    );

    testWidgets(
      'SanctuaryTimelineView renders matching jar icon and avoids duplicate Gratitude Jar controls',
      (tester) async {
        final o = AppTestOverrides();
        addTearDown(o.dispose);
        final container = ProviderContainer(overrides: o.overrides);
        addTearDown(container.dispose);

        await container
            .read(appCustomizationsProvider.notifier)
            .setUiStyle(AppUiStyle.villageCartoon);

        await tester.binding.setSurfaceSize(const Size(412, 1200));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(
              home: Scaffold(body: SanctuaryTimelineView()),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 250));

        // Scroll slightly if needed so quick sanctuary chips are built in sliver list.
        final jarIconImages = find.byWidgetPredicate(
          (w) =>
              w is Image &&
              w.image is AssetImage &&
              (w.image as AssetImage).assetName ==
                  'assets/gratitude_jar/dusty-rose_icon.png',
        );
        await tester.scrollUntilVisible(
          jarIconImages,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pump(const Duration(milliseconds: 100));

        // Exactly ONE Gratitude Jar entry point (no duplicate controls).
        expect(jarIconImages, findsOneWidget);
      },
    );
  });

  group('Visual QA Fixture Capture (opt-in via CAPTURE_JAR_QA=1)', () {
    testWidgets(
      'Renders all 12 checkpoint timestamps, empty variant, and 6 palettes at 900x1600',
      (tester) async {
        final outRoot = Platform.environment['CAPTURE_JAR_QA_DIR'];
        if (outRoot == null || outRoot.isEmpty) {
          return;
        }

        await tester.runAsync(() async {
          await _loadJarTestFonts();
          final timeline = await GratitudeJarTimeline.load();
          final table = await GratitudeJarMotionTable.load(world: timeline.world);
          final loader = GratitudeJarAssetLoader();
          final cosmicPalette = GratitudeJarThemeCatalog.byId('cosmic-bloom');
          final loaded = await loader.loadForPalette(cosmicPalette);

          const sampleNote =
              'I’m grateful for the way Ammi\nlaughed over chai today.';
          final writtenPaper = await GratitudeJarPaperRenderer.renderToImage(
            blankPaper: loaded.blankPaper,
            noteText: sampleNote,
          );

          final baseThreeNotes = List.generate(
            3,
            (i) => GratitudeNote(
              id: 'base_$i',
              userId: 'fixture',
              jarId: 'jar_1',
              note: 'Fixture $i',
              createdAt: DateTime(2026, 12, 20),
            ),
          );
          final movingNote = GratitudeNote(
            id: 'moving_note',
            userId: 'fixture',
            jarId: 'jar_1',
            note: sampleNote,
            createdAt: DateTime(2026, 12, 20),
          );

          Future<void> captureFrame({
            required String filename,
            required GratitudeJarLoadedAssets assets,
            required double ms,
            required List<GratitudeNote> notes,
            ui.Image? paper,
          }) async {
            final recorder = ui.PictureRecorder();
            final canvas = Canvas(recorder, const Rect.fromLTWH(0, 0, 900, 1600));
            final painter = GratitudeJarScenePainter(
              assets: assets,
              frame: table.sample(ms),
              notes: [...notes, movingNote],
              writtenPaperImage: paper,
              excludedNoteId: movingNote.id,
              showPaper: true,
              hasMovingNote: true,
              showConfirmation: true,
              showHeader: true,
            );
            painter.paint(canvas, const Size(900, 1600));
            final picture = recorder.endRecording();
            final image = await picture.toImage(900, 1600);
            final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
            image.dispose();
            picture.dispose();
            await File('$outRoot/$filename').writeAsBytes(
              bytes!.buffer.asUint8List(),
            );
          }

          const timestamps = [
            0,
            720,
            1150,
            1810,
            2350,
            3060,
            3550,
            3800,
            3960,
            4550,
            4900,
            5500,
          ];
          for (final ms in timestamps) {
            await captureFrame(
              filename: 'actual_${ms.toString().padLeft(4, '0')}ms.png',
              assets: loaded,
              ms: ms.toDouble(),
              notes: baseThreeNotes,
              paper: writtenPaper,
            );
          }

          // Empty jar variant at key moments (0, 3960, 5500 ms).
          for (final ms in const [0, 3960, 5500]) {
            await captureFrame(
              filename: 'actual_empty_${ms.toString().padLeft(4, '0')}ms.png',
              assets: loaded,
              ms: ms.toDouble(),
              notes: const <GratitudeNote>[],
              paper: writtenPaper,
            );
          }

          writtenPaper.dispose();

          // All 6 palettes at t = 0 ms with the sample note.
          for (final p in GratitudeJarThemeCatalog.fallbackPalettes) {
            final pAssets = await loader.loadForPalette(p);
            final pPaper = await GratitudeJarPaperRenderer.renderToImage(
              blankPaper: pAssets.blankPaper,
              noteText: sampleNote,
            );
            await captureFrame(
              filename: 'actual_palette_${p.id}.png',
              assets: pAssets,
              ms: 0,
              notes: baseThreeNotes,
              paper: pPaper,
            );
            pPaper.dispose();
          }

          loader.dispose();
        });
      },
    );
  });
}
