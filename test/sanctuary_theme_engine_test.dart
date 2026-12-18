import 'package:dear_diary/core/theme_engine/my_world_config.dart';
import 'package:dear_diary/core/theme_engine/sanctuary_theme_id.dart';
import 'package:dear_diary/core/theme_engine/sanctuary_theme_tokens.dart';
import 'package:dear_diary/domain/entities/gratitude_note.dart';
import 'package:dear_diary/presentation/screens/jade/calligraphy_entry_screen.dart';
import 'package:dear_diary/presentation/screens/settings/my_world_studio_screen.dart';
import 'package:dear_diary/presentation/screens/typewriter/typewriter_entry_screen.dart';
import 'package:dear_diary/presentation/screens/typewriter/utils/typewriter_layout.dart';
import 'package:dear_diary/presentation/widgets/gratitude_jar_painter.dart';
import 'package:dear_diary/presentation/widgets/sanctuary/sanctuary_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Master Sanctuary Theme Engine', () {
    test('resolves all 6 sanctuaries with Day & Night tokens and deterministic art', () {
      for (final id in SanctuaryThemeId.values) {
        final def = SanctuaryThemeRegistry.resolve(id);
        expect(def.id, id);
        expect(def.tokensFor(false).background, isNotNull);
        expect(def.tokensFor(true).background, isNotNull);
        expect(def.assets.heroFor(false), isNotEmpty);
        expect(def.assets.heroFor(true), isNotEmpty);
        // Deterministic entry artwork assignment across calls
        final artA = def.assets.entryArtFor('entry-abc-123');
        final artB = def.assets.entryArtFor('entry-abc-123');
        expect(artA, artB);
      }
    });

    test('MyWorldConfig serializes cleanly and recovers safely from corrupt JSON', () {
      const cfg = MyWorldConfig(
        name: 'Moonlit Study',
        primaryColorValue: 0xFF0EA5E9,
        typography: MyWorldTypographyStyle.typewriter,
        moodPack: SanctuaryThemeId.jadeSerenity,
        surfaceMaterial: MyWorldSurfaceMaterial.marble,
        ambientMotion: false,
      );
      final restored = MyWorldConfig.fromJson(cfg.toJson());
      expect(restored.name, 'Moonlit Study');
      expect(restored.primaryColorValue, 0xFF0EA5E9);
      expect(restored.typography, MyWorldTypographyStyle.typewriter);
      expect(restored.moodPack, SanctuaryThemeId.jadeSerenity);
      expect(restored.surfaceMaterial, MyWorldSurfaceMaterial.marble);
      expect(restored.ambientMotion, isFalse);

      // Safe recovery on bogus/untrusted import payload
      final safe = MyWorldConfig.fromJson({
        'wallpaperAsset': '/etc/passwd',
        'typography': 'invalid_enum',
        'moodPack': 'not_real',
      });
      expect(
        safe.wallpaperAsset,
        MyWorldConfig.bundledWallpapers.first.asset,
      );
      expect(safe.typography, MyWorldTypographyStyle.serif);
      expect(safe.moodPack, SanctuaryThemeId.storybook);
    });
  });

  group('Integrated Mechanical Typewriter Engine', () {
    test('TypewriterLayoutEngine word-wraps and triggers margin bell at 85%', () {
      final result = TypewriterLayoutEngine.compute(
        text: 'The quick brown fox jumps over the lazy dog tonight',
        maxCharsPerLine: 28,
      );
      expect(result.lines.length, greaterThanOrEqualTo(2));
      expect(result.cursorLineIndex, result.lines.length - 1);

      final bellLine = TypewriterLayoutEngine.compute(
        text: '1234567890123456789012345',
        maxCharsPerLine: 28,
      );
      expect(bellLine.hasCrossedBellMargin, isTrue);
    });

    testWidgets('TypewriterEntryScreen renders hardware stage and accepts typing', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(430, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: TypewriterEntryScreen(autoFocusKeyboard: false),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byKey(const Key('typewriter_hidden_input')), findsOneWidget);
      expect(find.byKey(const Key('editor_char_counter')), findsOneWidget);
      expect(find.text('Save'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('typewriter_hidden_input')),
        'Hello vintage world',
      );
      await tester.pump(const Duration(milliseconds: 120));
      expect(find.text('19 / 3.000'), findsOneWidget);
    });
  });

  group('Jade Serenity Animated Feather & Bamboo Brush Calligraphy', () {
    testWidgets('CalligraphyEntryScreen switches between Feather Quill & Bamboo Brush', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(430, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(home: CalligraphyEntryScreen()),
        ),
      );
      await tester.pump(const Duration(milliseconds: 150));

      expect(find.text('Jade Scroll'), findsOneWidget);
      expect(find.textContaining('Feather Quill active'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('calligraphy_body_input')),
        'Like water through mountains.',
      );
      await tester.pump(const Duration(milliseconds: 150));

      // Switch to Bamboo Brush
      await tester.tap(find.text('🖌️'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.textContaining('Bamboo Brush active'), findsOneWidget);

      // Stamp red vermilion seal
      await tester.tap(find.text('Stamp Seal'));
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.text('Sealed 印'), findsOneWidget);
    });
  });

  group('Storybook & My World Widgets + Realistic Gratitude Jar Painter', () {
    testWidgets('Storybook Sanctuary widgets render cleanly without overflow', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(412, 915));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      const def = SanctuaryThemeRegistry.storybook;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  SanctuaryHeroHeader(
                    def: def,
                    isNight: false,
                    appTitle: 'Dear Diary',
                    onSearch: () {},
                    onLock: () {},
                  ),
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: SanctuaryGreetingCard(
                      def: def,
                      isNight: false,
                      dateLabel: 'Friday, December 18, 2026',
                      greeting: 'Good morning, Awab',
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: SanctuaryMoodSelector(
                      def: def,
                      isNight: false,
                      selectedMoodKey: 'calm',
                      onSelectMood: (_) {},
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: SanctuaryChapterCard(
                      def: def,
                      isNight: false,
                      entryId: 'chapter-1',
                      date: DateTime(2026, 12, 17),
                      title: 'A Peaceful Evening',
                      preview: 'Finally got some time for myself today.',
                      moodName: 'Calm',
                      isFavorite: true,
                      onToggleFavorite: () {},
                      onTap: () {},
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: SanctuaryWriteButton(
                      def: def,
                      isNight: false,
                      onTap: () {},
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: SanctuaryQuotePanel(def: def, isNight: false),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Dear Diary'), findsOneWidget);
      expect(find.text('Good morning, Awab.'), findsOneWidget);
      expect(find.text('How are you feeling today?'), findsOneWidget);
      expect(find.text('A Peaceful Evening'), findsOneWidget);
      expect(find.text('Write a new page'), findsOneWidget);
    });

    testWidgets('MyWorldStudioScreen renders live preview and customization controls', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(430, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(home: MyWorldStudioScreen()),
        ),
      );
      await tester.pump(const Duration(milliseconds: 150));

      expect(find.text('My World Studio'), findsOneWidget);
      expect(find.text('Background & Atmosphere'), findsOneWidget);
      expect(find.text('Colors & Accents'), findsOneWidget);
    });

    testWidgets('GratitudeJarPainter renders scrolls, fireflies & shake kinematics', (
      tester,
    ) async {
      final notes = [
        GratitudeNote(
          id: 'n1',
          userId: 'u-1',
          jarId: 'jar_1',
          note: 'Morning sunlight',
          createdAt: DateTime(2026, 12, 18),
          colorCode: 0xFFE5A93C,
          relativeX: 0.3,
          relativeY: 0.5,
          rotation: 0.1,
        ),
        GratitudeNote(
          id: 'n2',
          userId: 'u-1',
          jarId: 'jar_1',
          note: 'Peaceful coffee',
          createdAt: DateTime(2026, 12, 18),
          colorCode: 0xFF609B8D,
          relativeX: 0.7,
          relativeY: 0.6,
          rotation: -0.1,
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: CustomPaint(
                size: const Size(256, 356),
                painter: GratitudeJarPainter(
                  notes: notes,
                  isDark: false,
                  lidOpenProgress: 0.5,
                  ambientPhase: 0.35,
                  shakeProgress: 0.5,
                  shakeSeed: 2,
                  jarTitle: 'Blessings',
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(CustomPaint), findsWidgets);
    });
  });
}
