import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:dear_diary/core/theme/app_theme.dart';
import 'package:dear_diary/core/theme_engine/sanctuary_theme_id.dart';
import 'package:dear_diary/core/theme_engine/sanctuary_theme_provider.dart';
import 'package:dear_diary/domain/entities/app_customizations.dart';
import 'package:dear_diary/domain/entities/gratitude_note.dart';
import 'package:dear_diary/domain/entities/study_buddy_session.dart';
import 'package:dear_diary/presentation/providers/ai_providers.dart';
import 'package:dear_diary/presentation/providers/calendar_providers.dart';
import 'package:dear_diary/presentation/providers/chat_providers.dart';
import 'package:dear_diary/presentation/providers/customization_providers.dart';
import 'package:dear_diary/presentation/providers/diary_providers.dart';
import 'package:dear_diary/presentation/providers/lookup_providers.dart';
import 'package:dear_diary/presentation/screens/calendar/calendar_screen.dart';
import 'package:dear_diary/presentation/screens/chat/chat_screen.dart';
import 'package:dear_diary/presentation/screens/diary/sanctuary_entry_editor_screen.dart';
import 'package:dear_diary/presentation/screens/diary/sanctuary_entry_reader_screen.dart';
import 'package:dear_diary/presentation/screens/home/more_screen.dart';
import 'package:dear_diary/presentation/screens/settings/my_world_studio_screen.dart';
import 'package:dear_diary/presentation/screens/today/today_screen.dart';
import 'package:dear_diary/presentation/widgets/bunbun_room_painter.dart';
import 'package:dear_diary/presentation/widgets/gratitude_jar_painter.dart';
import 'package:dear_diary/presentation/widgets/sanctuary_insights_overview.dart';
import 'package:dear_diary/services/ai/core/ai_service.dart';
import 'package:dear_diary/services/ai/providers/mock_provider.dart';

import 'helpers/app_overrides.dart';

Future<void> _loadFontIfPresent(String family, List<String> paths) async {
  final existing = paths.where((p) => File(p).existsSync()).toList();
  if (existing.isEmpty) return;
  final loader = FontLoader(family);
  for (final p in existing) {
    final bytes = await File(p).readAsBytes();
    loader.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await loader.load();
}

Future<void> _preloadTestFonts() async {
  const sdkFonts = '/home/awab/development/flutter/bin/cache/artifacts/material_fonts';
  await _loadFontIfPresent('MaterialIcons', ['$sdkFonts/MaterialIcons-Regular.otf']);
  await _loadFontIfPresent('Roboto', [
    '$sdkFonts/Roboto-Regular.ttf',
    '$sdkFonts/Roboto-Medium.ttf',
    '$sdkFonts/Roboto-Bold.ttf',
  ]);
  await _loadFontIfPresent('serif', [
    '/usr/share/fonts/gsfonts/P052-Roman.otf',
    '/usr/share/fonts/gsfonts/P052-Bold.otf',
  ]);
  await _loadFontIfPresent('Courier', [
    '/usr/share/fonts/Adwaita/AdwaitaMono-Regular.ttf',
    '/usr/share/fonts/Adwaita/AdwaitaMono-Bold.ttf',
  ]);
  await _loadFontIfPresent('monospace', [
    '/usr/share/fonts/Adwaita/AdwaitaMono-Regular.ttf',
    '/usr/share/fonts/Adwaita/AdwaitaMono-Bold.ttf',
  ]);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final outDirPath = Platform.environment['VISUAL_QA_OUT_DIR'];
  final Directory? outDir =
      (outDirPath != null && outDirPath.isNotEmpty) ? Directory(outDirPath) : null;

  setUpAll(() async {
    await _preloadTestFonts();
    if (outDir != null && !outDir.existsSync()) {
      outDir.createSync(recursive: true);
    }
  });

  Future<void> captureWidget({
    required WidgetTester tester,
    required ProviderContainer container,
    required Widget child,
    required String fileName,
    Size viewport = const Size(390, 844),
    ThemeMode themeMode = ThemeMode.light,
    TextDirection textDirection = TextDirection.ltr,
    double textScale = 1.0,
    Future<void> Function(WidgetTester)? afterPump,
  }) async {
    final errors = <FlutterErrorDetails>[];
    final prevHandler = FlutterError.onError;
    FlutterError.onError = (details) {
      errors.add(details);
    };
    try {
      await tester.binding.setSurfaceSize(viewport);
      final boundaryKey = GlobalKey();

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: themeMode,
            builder: (ctx, w) => Directionality(
              textDirection: textDirection,
              child: MediaQuery(
                data: MediaQuery.of(ctx).copyWith(
                  textScaler: TextScaler.linear(textScale),
                ),
                child: RepaintBoundary(
                  key: boundaryKey,
                  child: w ?? const SizedBox.shrink(),
                ),
              ),
            ),
            home: KeyedSubtree(
              key: ValueKey('qa_host_$fileName'),
              child: child,
            ),
          ),
        ),
      );
      // Let real I/O asset image decoding flush cleanly before snapping PNG
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 160)));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
      await tester.pump(const Duration(milliseconds: 250));
      if (afterPump != null) {
        await afterPump(tester);
        await tester.pump(const Duration(milliseconds: 200));
      }

      // Assert zero RenderFlex overflow / layout exceptions
      final overflowErrors = errors
          .where((e) => e.exceptionAsString().contains('overflowed'))
          .toList();
      expect(
        overflowErrors,
        isEmpty,
        reason: 'Overflow detected while rendering $fileName: '
            '${overflowErrors.map((e) => e.exceptionAsString()).join('\n')}',
      );

      if (outDir != null) {
        await tester.runAsync(() async {
          final boundary = boundaryKey.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
          if (boundary != null) {
            final image = await boundary.toImage(pixelRatio: 1.0);
            final byteData =
                await image.toByteData(format: ui.ImageByteFormat.png);
            if (byteData != null) {
              final file = File('${outDir.path}/$fileName.png');
              await file.writeAsBytes(
                byteData.buffer.asUint8List(),
                flush: true,
              );
            }
            image.dispose();
          }
        });
      }
    } finally {
      FlutterError.onError = prevHandler;
      await tester.binding.setSurfaceSize(null);
    }
  }

  testWidgets(
    'Section 11 Visual QA — Renders all 5 Sanctuaries × core panels + Dark, RTL, 320px Small, 1.5x Large Text, Lite Mode with zero overflow',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final o = AppTestOverrides(displayName: 'Aisha');
      addTearDown(o.dispose);
      final container = ProviderContainer(
        overrides: [
          ...o.overrides,
          primaryAIProviderProvider.overrideWith((ref) async => MockProvider()),
          aiServiceProvider.overrideWith(
            (ref) async => AIService(primary: MockProvider()),
          ),
          chatMessagesProvider.overrideWith((ref) => Stream.value(const [])),
        ],
      );
      addTearDown(container.dispose);

      // Seed deterministic synthetic entries on fixed dates (Nov 8, Nov 7, Nov 6 2026)
      // plus 4 recent entries with moods within this week so Insights Mood Flow
      // renders a real data-driven curve & highlights!
      final repo = container.read(diaryRepositoryProvider);
      final lookupRepo = container.read(lookupRepositoryProvider);
      await lookupRepo.ensureDefaultsFor('u-1');
      final moods = await lookupRepo.getMoods();
      final happyId = moods.isNotEmpty ? moods.first.id : null;
      final calmId = moods.length > 1 ? moods[1].id : happyId;
      final lovedId = moods.length > 2 ? moods[2].id : happyId;
      final now = DateTime.now();
      await repo.create(
        entryDate: now.subtract(const Duration(days: 5)),
        title: 'Early Morning Focus',
        content: 'Quiet tea and clear writing before the city woke up.',
        moodId: calmId,
      );
      await repo.create(
        entryDate: now.subtract(const Duration(days: 3)),
        title: 'Midweek Breakthrough',
        content: 'Finished two hard chapters and took a long evening walk.',
        moodId: happyId,
      );
      await repo.create(
        entryDate: now.subtract(const Duration(days: 1)),
        title: 'Grateful Evening',
        content: 'Shared warm dinner and quiet conversation with family.',
        moodId: calmId,
      );
      await repo.create(
        entryDate: now,
        title: 'Peaceful Sunday Reflections',
        content: 'Feeling centered and ready for the week ahead.',
        moodId: lovedId,
      );
      final nov8 = await repo.create(
        entryDate: DateTime(2026, 11, 8, 9, 30),
        title: 'Autumn Tea by the Window',
        content:
            'Hello man. How are you? I am writing on a book.\nThe evening light settled warmly across the garden while the kettle hummed quietly.',
        moodId: calmId,
      );
      await repo.create(
        entryDate: DateTime(2026, 11, 7, 19, 15),
        title: 'Quiet Walk at Dusk',
        content:
            'Golden leaves lined the winding lane past the old wooden bridge.',
      );
      await repo.create(
        entryDate: DateTime(2026, 11, 6, 8, 10),
        title: 'Morning Sketchbook Notes',
        content:
            'Started a calm chapter with fresh ink and clear intentions.',
      );

      container
          .read(calendarMonthProvider.notifier)
          .setMonth(DateTime(2026, 11));
      container
          .read(calendarSelectedDateProvider.notifier)
          .select(DateTime(2026, 11, 8));

      final themes = <({SanctuaryThemeId id, String slug})>[
        (id: SanctuaryThemeId.storybook, slug: 'storybook'),
        (id: SanctuaryThemeId.typewriter, slug: 'typewriter'),
        (id: SanctuaryThemeId.etherealGlass, slug: 'ethereal_glass'),
        (id: SanctuaryThemeId.jadeSerenity, slug: 'jade_serenity'),
        (id: SanctuaryThemeId.myWorld, slug: 'my_world'),
      ];

      final customNotifier = container.read(appCustomizationsProvider.notifier);

      for (final t in themes) {
        customNotifier.setUiStyle(t.id.uiStyle);
        expect(container.read(activeSanctuaryIdProvider), t.id);

        await captureWidget(
          tester: tester,
          container: container,
          child: const TodayScreen(),
          fileName: '${t.slug}_timeline',
        );
        await captureWidget(
          tester: tester,
          container: container,
          child: SanctuaryEntryEditorScreen(
            initialDate: DateTime(2026, 11, 8),
            initialTitle: 'Autumn Tea by the Window',
            initialContent: 'Hello man. How are you? I am writing on a book.',
          ),
          fileName: '${t.slug}_new_entry',
        );
        await captureWidget(
          tester: tester,
          container: container,
          child: SanctuaryEntryReaderScreen(entryId: nov8.id),
          fileName: '${t.slug}_reader',
        );
        await captureWidget(
          tester: tester,
          container: container,
          child: const CalendarScreen(),
          fileName: '${t.slug}_calendar',
        );
        await captureWidget(
          tester: tester,
          container: container,
          child: const ChatScreen(),
          fileName: '${t.slug}_safina',
        );
        await captureWidget(
          tester: tester,
          container: container,
          child: Consumer(
            builder: (ctx, ref, _) {
              final def = ref.watch(activeSanctuaryThemeProvider);
              final tokens = def.tokensFor(false);
              return Scaffold(
                backgroundColor: tokens.background,
                body: const SafeArea(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.all(16),
                    child: SanctuaryInsightsOverview(),
                  ),
                ),
              );
            },
          ),
          fileName: '${t.slug}_insights',
        );
        await captureWidget(
          tester: tester,
          container: container,
          child: const MoreScreen(),
          fileName: '${t.slug}_more',
        );
      }

      // Derived v2 Screen Captures: Gratitude Jar 75% Vine & Leaf Crown across themes
      final notes150 = List.generate(
        150,
        (i) => GratitudeNote(
          id: 'jar_qa_$i',
          userId: 'u-1',
          jarId: 'jar_qa',
          note: 'Blessing $i',
          createdAt: DateTime(2026, 11, 8),
          colorCode: const [
            0xFFE5A93C,
            0xFF6A8E7F,
            0xFFEC4899,
            0xFF3B82F6,
            0xFF8B5CF6,
          ][i % 5],
        ),
      );
      for (final themeId in SanctuaryThemeId.values) {
        customNotifier.setUiStyle(themeId.uiStyle);
        await captureWidget(
          tester: tester,
          container: container,
          child: Consumer(
            builder: (ctx, ref, _) {
              final def = ref.watch(activeSanctuaryThemeProvider);
              final tokens = def.tokensFor(false);
              return Scaffold(
                backgroundColor:
                    themeId.usesSanctuaryChrome ? tokens.background : const Color(0xFFFAF6EE),
                appBar: AppBar(title: Text('Gratitude Jar 75% · ${themeId.name}')),
                body: Center(
                  child: CustomPaint(
                    size: const Size(268, 372),
                    painter: GratitudeJarPainter(
                      notes: notes150,
                      maxNotes: 200,
                      isDark: false,
                      sanctuaryId: themeId,
                      engravedName: 'Awab',
                      vineGrowthProgress: 1.0,
                      accentOverride: tokens.primaryAccent,
                    ),
                  ),
                ),
              );
            },
          ),
          fileName: 'derived_jar75_${themeId.name}',
        );
      }

      // Derived v2 Screen Captures: BunBun Study Buddy theme rooms & poses
      final bunbunCases = <({
        String slug,
        SanctuaryThemeId theme,
        StudyBuddyState state,
        bool highFive,
        BunBunBreakActivity? breakAct,
      })>[
        (
          slug: 'derived_bunbun_storybook_sleeping',
          theme: SanctuaryThemeId.storybook,
          state: StudyBuddyState.sleeping,
          highFive: false,
          breakAct: null,
        ),
        (
          slug: 'derived_bunbun_typewriter_focus',
          theme: SanctuaryThemeId.typewriter,
          state: StudyBuddyState.running,
          highFive: false,
          breakAct: null,
        ),
        (
          slug: 'derived_bunbun_ethereal_highfive',
          theme: SanctuaryThemeId.etherealGlass,
          state: StudyBuddyState.completed,
          highFive: true,
          breakAct: null,
        ),
        (
          slug: 'derived_bunbun_jade_break',
          theme: SanctuaryThemeId.jadeSerenity,
          state: StudyBuddyState.breakTime,
          highFive: false,
          breakAct: BunBunBreakActivity.teaTime,
        ),
      ];
      for (final bc in bunbunCases) {
        await captureWidget(
          tester: tester,
          container: container,
          child: Scaffold(
            backgroundColor: const Color(0xFFF6F2E8),
            appBar: AppBar(title: Text('BunBun · ${bc.theme.name}')),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: AspectRatio(
                  aspectRatio: 1.05,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: CustomPaint(
                      painter: BunBunRoomPainter(
                        state: bc.state,
                        sanctuaryId: bc.theme,
                        isDark: false,
                        showHighFivePaw: bc.highFive,
                        breakActivity: bc.breakAct,
                        reducedMotion: true,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          fileName: bc.slug,
        );
      }

      // My World Studio (Row 2 Col 5)
      customNotifier.setUiStyle(SanctuaryThemeId.myWorld.uiStyle);
      await captureWidget(
        tester: tester,
        container: container,
        child: const MyWorldStudioScreen(),
        fileName: 'my_world_studio',
      );

      // Accessibility & State Variants Matrix
      // 1. Dark Mode (Typewriter Midnight)
      customNotifier.setUiStyle(SanctuaryThemeId.typewriter.uiStyle);
      await captureWidget(
        tester: tester,
        container: container,
        child: SanctuaryEntryEditorScreen(
          initialDate: DateTime(2026, 11, 8),
          initialTitle: 'Midnight Study Draft',
          initialContent: 'Hello man. How are you? I am writing on a book.',
        ),
        fileName: 'variant_typewriter_dark',
        themeMode: ThemeMode.dark,
      );

      // 2. Small Narrow Screen (320×640) — T4 bounds verification
      await captureWidget(
        tester: tester,
        container: container,
        child: SanctuaryEntryEditorScreen(
          initialDate: DateTime(2026, 11, 8),
          initialTitle: 'Narrow Screen Check',
          initialContent: 'Hello man. How are you? I am writing on a book.',
        ),
        fileName: 'variant_typewriter_small_320',
        viewport: const Size(320, 640),
      );

      // 3. Large Text Scale (1.5×) — T4 bounds verification
      await captureWidget(
        tester: tester,
        container: container,
        child: SanctuaryEntryEditorScreen(
          initialDate: DateTime(2026, 11, 8),
          initialTitle: 'Large Text Check',
          initialContent: 'Hello man. How are you? I am writing on a book.',
        ),
        fileName: 'variant_typewriter_large_text_1_5x',
        textScale: 1.5,
      );

      // 4. RTL Urdu Layout (Storybook)
      customNotifier.setUiStyle(SanctuaryThemeId.storybook.uiStyle);
      customNotifier.setLocaleCode('ur');
      await captureWidget(
        tester: tester,
        container: container,
        child: SanctuaryEntryEditorScreen(
          initialDate: DateTime(2026, 11, 8),
          initialTitle: 'آٹھ نومبر کی کہانی',
          initialContent: 'آج آپ کیسا محسوس کر رہے ہیں؟ آج موسم بہت خوشگوار ہے۔',
        ),
        fileName: 'variant_storybook_rtl_urdu',
        textDirection: TextDirection.rtl,
      );
      customNotifier.setLocaleCode('en');

      // 5. Ethereal Glass Lite Mode + Reduced Dynamic Blur
      customNotifier.setUiStyle(SanctuaryThemeId.etherealGlass.uiStyle);
      customNotifier.setLiteMode(LiteModeSetting.manual);
      customNotifier.setReduceDynamicBlur(true);
      await captureWidget(
        tester: tester,
        container: container,
        child: const TodayScreen(),
        fileName: 'variant_ethereal_glass_lite',
      );
      customNotifier.setLiteMode(LiteModeSetting.off);
      customNotifier.setReduceDynamicBlur(false);

      // 6. Jade Serenity focused editor with realistic Pen Nib active
      customNotifier.setUiStyle(SanctuaryThemeId.jadeSerenity.uiStyle);
      await captureWidget(
        tester: tester,
        container: container,
        child: SanctuaryEntryEditorScreen(
          initialDate: DateTime(2026, 11, 8),
          initialTitle: 'Lotus Pavilion',
          initialContent: 'Brush strokes along quiet water.',
        ),
        fileName: 'variant_jade_pen_active',
        afterPump: (t) async {
          final bodyFinder = find.byKey(const Key('sanctuary_body_input'));
          if (bodyFinder.evaluate().isNotEmpty) {
            await t.tap(bodyFinder);
            await t.pump(const Duration(milliseconds: 150));
          }
        },
      );
      // Clean unmount so Drift stream query timers settle cleanly before test end
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
    },
  );
}
