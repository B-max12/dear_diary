import 'package:dear_diary/domain/entities/companion_profile.dart';
import 'package:dear_diary/presentation/providers/calendar_providers.dart';
import 'package:dear_diary/presentation/providers/chat_providers.dart';
import 'package:dear_diary/presentation/providers/diary_providers.dart';
import 'package:dear_diary/presentation/screens/calendar/calendar_screen.dart';
import 'package:dear_diary/services/ai/chat/chatbot_service.dart';
import 'package:dear_diary/services/ai/chat/safina_date_query_parser.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/app_overrides.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Section 05 — Safina November 8 Lookup & Memory Modes', () {
    test('Parses November 8 in Urdu script, Roman Urdu, and English', () {
      final urdu =
          SafinaDateQueryParser.parse('میں نے آٹھ نومبر کو کیا لکھا تھا؟');
      expect(urdu, isNotNull);
      expect(urdu!.month, 11);
      expect(urdu.day, 8);
      expect(urdu.language, SafinaLanguage.urdu);

      final roman =
          SafinaDateQueryParser.parse('Maine 8 November ko kya likha tha?');
      expect(roman, isNotNull);
      expect(roman!.month, 11);
      expect(roman.day, 8);
      expect(roman.language, SafinaLanguage.romanUrdu);

      final eng = SafinaDateQueryParser.parse('What did I write on November 8?');
      expect(eng, isNotNull);
      expect(eng!.month, 11);
      expect(eng.day, 8);
      expect(eng.language, SafinaLanguage.english);
    });

    test(
      'ChatbotService resolves Nov 8 entries in Urdu/Roman Urdu/English & enforces Memory Modes',
      () async {
        final o = AppTestOverrides();
        addTearDown(o.dispose);
        final container = ProviderContainer(overrides: o.overrides);
        addTearDown(container.dispose);

        final diaryRepo = container.read(diaryRepositoryProvider);
        final nov8Allowed = await diaryRepo.create(
          entryDate: DateTime(2026, 11, 8),
          title: 'November Tea',
          categoryId: 'cat-journal',
          content: 'Quiet tea under autumn trees on November 8.',
        );
        final nov8Restricted = await diaryRepo.create(
          entryDate: DateTime(2025, 11, 8),
          title: 'Private Work Log',
          categoryId: 'cat-work',
          content: 'Confidential work note from last year.',
        );

        final chatbot = await container.read(chatbotServiceProvider.future);
        final convId = await chatbot.createConversation(title: 'Nov 8 Check');

        // 1. Default Selected Diaries (all approved): finds BOTH Nov 8 entries across years
        for (final q in const [
          'میں نے آٹھ نومبر کو کیا لکھا تھا؟',
          'Maine 8 November ko kya likha tha?',
          'What did I write on November 8?',
        ]) {
          final res = await chatbot.sendMessage(
            conversationId: convId,
            userMessage: q,
            mode: ChatMode.diarySearch,
          );
          expect(
            res.entryRefs.map((r) => r.entryId),
            containsAll([nov8Allowed.id, nov8Restricted.id]),
            reason: 'Query "$q" must retrieve both Nov 8 entries',
          );
          expect(res.text, contains('2026-11-08'));
          expect(res.text, contains('November Tea'));
        }

        // 2. Selected Diaries restricted to cat-journal -> excludes cat-work BEFORE retrieval
        await const CompanionProfile(
          memoryMode: SafinaMemoryMode.selectedDiaries,
          allowedCategoryIds: ['cat-journal'],
        ).saveToPrefs();

        final filtered = await chatbot.sendMessage(
          conversationId: convId,
          userMessage: 'What did I write on November 8?',
          mode: ChatMode.diarySearch,
        );
        expect(filtered.entryRefs.map((r) => r.entryId), [nov8Allowed.id]);
        expect(filtered.text, isNot(contains('Confidential work note')));

        // 3. Memory Mode OFF -> returns zero diary entries and zero excerpts
        await const CompanionProfile(
          memoryMode: SafinaMemoryMode.off,
        ).saveToPrefs();

        final disabled = await chatbot.sendMessage(
          conversationId: convId,
          userMessage: 'میں نے آٹھ نومبر کو کیا لکھا تھا؟',
          mode: ChatMode.diarySearch,
        );
        expect(disabled.entryRefs, isEmpty);
        expect(disabled.text, contains('ڈائری میموری بند'));
      },
    );
  });

  group('Section 05 — Calendar Inline Stories Below Month Grid', () {
    testWidgets(
      'Shows Stories inline below month grid for selected local date, updates on tap, no auto-draft',
      (tester) async {
        final o = AppTestOverrides();
        addTearDown(o.dispose);
        final container = ProviderContainer(overrides: o.overrides);
        addTearDown(container.dispose);

        final repo = container.read(diaryRepositoryProvider);
        final nov8 = await repo.create(
          entryDate: DateTime(2026, 11, 8),
          title: 'November 8 Walk',
          content: 'Crisp air and fallen leaves.',
        );

        container
            .read(calendarMonthProvider.notifier)
            .setMonth(DateTime(2026, 11));
        container
            .read(calendarSelectedDateProvider.notifier)
            .select(DateTime(2026, 11, 8));

        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(home: CalendarScreen()),
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));

        // Inline card visible directly below the month grid (no bottom sheet!)
        expect(
          find.byKey(ValueKey('calendar_story_${nov8.id}')),
          findsOneWidget,
        );
        expect(find.text('November 8 Walk'), findsOneWidget);

        // Tap an empty day (Nov 9) -> shows empty state without creating any draft
        await tester.tap(find.byKey(const ValueKey('dd-cal-2026-11-09')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('calendar_stories_empty')), findsOneWidget);
        expect(
          (await repo.getAll()).length,
          1,
          reason: 'Selecting an empty day must never auto-create a draft',
        );
      },
    );
  });
}
