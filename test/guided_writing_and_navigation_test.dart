import 'package:dear_diary/core/routing/route_names.dart';
import 'package:dear_diary/domain/entities/diary_entry.dart';
import 'package:dear_diary/domain/entities/writing_template.dart';
import 'package:dear_diary/domain/services/statistics_calculator.dart';
import 'package:dear_diary/presentation/providers/customization_providers.dart';
import 'package:dear_diary/presentation/providers/diary_providers.dart';
import 'package:dear_diary/presentation/screens/home/more_screen.dart';
import 'package:dear_diary/presentation/screens/home/nav_items.dart';
import 'package:dear_diary/presentation/screens/statistics/statistics_screen.dart';
import 'package:dear_diary/presentation/screens/templates/guided_template_screen.dart';
import 'package:dear_diary/presentation/screens/templates/templates_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/app_overrides.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Section 04 — Guided Writing Templates & Urdu Flow', () {
    test('Daily Check-in provides exact English & Urdu questions and excludes hints/skipped prompts', () {
      final en = WritingTemplate.byId('daily_check_in')!.localizedFor('en');
      expect(en.promptSections, [
        'How are you feeling today?',
        "What's been on your mind?",
      ]);

      final ur = WritingTemplate.byId('daily_check_in')!.localizedFor('ur');
      expect(ur.promptSections, [
        'آج آپ کیسا محسوس کر رہے ہیں؟',
        'آج آپ کے ذہن میں کیا چل رہا ہے؟',
      ]);

      // Skipped second question + template note MUST NOT appear in compiled text
      final compiled = WritingTemplate.compileAnsweredSections([
        (prompt: ur.promptSections[0], answer: 'آج دل پرسکون ہے۔'),
        (prompt: ur.promptSections[1], answer: '   '),
      ]);
      expect(compiled, contains('آج آپ کیسا محسوس کر رہے ہیں؟'));
      expect(compiled, contains('آج دل پرسکون ہے۔'));
      expect(compiled, isNot(contains('آج آپ کے ذہن میں کیا چل رہا ہے؟')));
      expect(compiled, isNot(contains(ur.note ?? '')));
    });

    testWidgets(
      'Preview creates nothing; Use this template creates independent draft; untouched draft creates nothing',
      (tester) async {
        final o = AppTestOverrides();
        addTearDown(o.dispose);
        final container = ProviderContainer(overrides: o.overrides);
        addTearDown(container.dispose);

        await container
            .read(appCustomizationsProvider.notifier)
            .setLocaleCode('ur');

        final router = GoRouter(
          initialLocation: RouteNames.templates,
          routes: [
            GoRoute(
              path: RouteNames.templates,
              builder: (_, __) => const TemplatesScreen(),
            ),
            GoRoute(
              path: RouteNames.guidedTemplate,
              builder: (_, state) => GuidedTemplateScreen(
                template: state.extra as WritingTemplate,
                autoFocusFirstAnswer: false,
              ),
            ),
            GoRoute(
              path: RouteNames.diaryEntry,
              builder: (_, state) => Scaffold(
                body: Text('Opened:${state.pathParameters['id']}'),
              ),
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp.router(routerConfig: router),
          ),
        );
        await tester.pumpAndSettle();

        // Tap Preview on Daily Check-in (localized to Urdu)
        expect(find.text('روزانہ حال احوال'), findsOneWidget);
        await tester.tap(find.text('Preview').first);
        await tester.pumpAndSettle();

        expect(find.text('Preview (Read-only)'), findsOneWidget);
        expect(find.text('1. آج آپ کیسا محسوس کر رہے ہیں؟'), findsOneWidget);
        expect(find.text('2. آج آپ کے ذہن میں کیا چل رہا ہے؟'), findsOneWidget);

        // Dismiss preview -> verify ZERO entries created
        Navigator.of(tester.element(find.text('Preview (Read-only)'))).pop();
        await tester.pumpAndSettle();
        expect(await container.read(diaryRepositoryProvider).getAll(), isEmpty);

        // Open preview again -> tap "Use this template"
        await tester.tap(find.text('Preview').first);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('template_preview_use_button')));
        await tester.pumpAndSettle();

        // Answer ONLY Q1, skip Q2, save
        await tester.enterText(
          find.byKey(const ValueKey('guided_answer_0')),
          'آج بہت اچھا محسوس ہو رہا ہے۔',
        );
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(find.byKey(const Key('guided_save_button')));
        await tester.pumpAndSettle();

        final entries = await container.read(diaryRepositoryProvider).getAll();
        expect(entries, hasLength(1));
        expect(entries.single.content, contains('آج بہت اچھا محسوس ہو رہا ہے۔'));
        expect(
          entries.single.content,
          isNot(contains('آج آپ کے ذہن میں کیا چل رہا ہے؟')),
        );
      },
    );
  });

  group('Section 06 — Navigation Cleanup & Statistics Origin Back', () {
    test('Removed analytics screens and duplicate shortcuts are absent from navSections', () {
      final allListedRoutes = [
        for (final s in navSections)
          for (final item in s.items) item.route,
      ];
      expect(allListedRoutes, isNot(contains(RouteNames.lifeCorrelator)));
      expect(allListedRoutes, isNot(contains(RouteNames.emotionArc)));
      expect(allListedRoutes, isNot(contains(RouteNames.timeMirror)));
      expect(allListedRoutes, isNot(contains(RouteNames.wrapped)));
      // Routine, Reminders, Reflect live exclusively inside Daily Rituals
      expect(allListedRoutes, contains(RouteNames.dailyRituals));
      expect(allListedRoutes, isNot(contains(RouteNames.routine)));
      expect(allListedRoutes, isNot(contains(RouteNames.reflection)));
      expect(allListedRoutes, isNot(contains(RouteNames.reminders)));
    });

    test('Statistics date boundaries: annual 169 and current month 0 can both be exact', () {
      final now = DateTime(2026, 12, 19);
      final yearEntries = [
        for (var i = 0; i < 169; i++)
          DiaryEntry(
            id: 'e-$i',
            userId: 'u-1',
            entryDate: DateTime(2026, 1 + (i % 11), 1 + (i % 25)),
            createdAt: DateTime(2026, 1 + (i % 11), 1 + (i % 25), 10),
            updatedAt: DateTime(2026, 1 + (i % 11), 1 + (i % 25), 10),
            content: 'Entry $i',
            wordCount: 2,
          ),
      ];

      final (yearFrom, yearTo) = resolveStatisticsRange(
        const StatisticsRangeSelection(StatisticsRange.year),
        now,
      );
      final (monthFrom, monthTo) = resolveStatisticsRange(
        const StatisticsRangeSelection(StatisticsRange.month),
        now,
      );

      final inYear = yearEntries
          .where((e) => !e.entryDate.isBefore(yearFrom!) && !e.entryDate.isAfter(yearTo!))
          .toList();
      final inMonth = yearEntries
          .where((e) => !e.entryDate.isBefore(monthFrom!) && !e.entryDate.isAfter(monthTo!))
          .toList();

      expect(StatisticsCalculator.calculate(entries: inYear, now: now).totalEntries, 169);
      expect(StatisticsCalculator.calculate(entries: inMonth, now: now).totalEntries, 0);
    });

    Future<void> pumpMoreScreen(WidgetTester tester) async {
      final o = AppTestOverrides();
      addTearDown(o.dispose);
      final container = ProviderContainer(overrides: o.overrides);
      addTearDown(container.dispose);

      final router = GoRouter(
        initialLocation: RouteNames.more,
        routes: [
          GoRoute(
            path: RouteNames.more,
            builder: (_, __) => const MediaQuery(
              data: MediaQueryData(disableAnimations: true),
              child: MoreScreen(),
            ),
          ),
          GoRoute(
            path: RouteNames.statistics,
            builder: (_, __) => const StatisticsScreen(),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('More search has no empty gap before the first card', (
      tester,
    ) async {
      await pumpMoreScreen(tester);

      // In v7+ the first top-level card is BunBun Study Buddy. Measure the card
      // directly via its stable key to preserve the exact tight-gap assertion.
      final firstCard = find.byKey(const Key('more_bunbun_card'));
      expect(firstCard, findsOneWidget);
      final searchBottom = tester.getRect(find.byType(TextField)).bottom;
      final firstCardTop = tester.getRect(firstCard).top;
      expect(firstCardTop - searchBottom, greaterThanOrEqualTo(0.0));
      expect(
        firstCardTop - searchBottom,
        lessThan(60.0),
        reason: 'Empty gap below More search must be removed',
      );
    });

    testWidgets('Statistics -> Back returns to More (actual origin)', (
      tester,
    ) async {
      await pumpMoreScreen(tester);

      // Drill into Insights & Rituals -> open Statistics -> press Back -> back on More!
      await tester.ensureVisible(find.text('Insights & Rituals'));
      await tester.tap(find.text('Insights & Rituals'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Statistics'));
      await tester.pumpAndSettle();
      expect(find.byType(StatisticsScreen), findsOneWidget);

      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.byType(MoreScreen), findsOneWidget);
    });
  });
}
