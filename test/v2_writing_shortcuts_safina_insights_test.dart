import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:dear_diary/core/theme_engine/sanctuary_theme_id.dart';
import 'package:dear_diary/core/theme_engine/sanctuary_theme_provider.dart';
import 'package:dear_diary/domain/entities/app_customizations.dart';
import 'package:dear_diary/domain/entities/companion_profile.dart';
import 'package:dear_diary/presentation/providers/ai_providers.dart';
import 'package:dear_diary/presentation/providers/chat_providers.dart';
import 'package:dear_diary/presentation/providers/customization_providers.dart';
import 'package:dear_diary/presentation/screens/chat/chat_screen.dart';
import 'package:dear_diary/presentation/screens/diary/sanctuary_entry_editor_screen.dart';
import 'package:dear_diary/presentation/screens/settings/customizations_screen.dart';
import 'package:dear_diary/presentation/screens/settings/settings_screen.dart';
import 'package:dear_diary/presentation/widgets/sanctuary_insights_overview.dart';
import 'package:dear_diary/services/ai/chat/chatbot_service.dart';
import 'package:dear_diary/services/ai/chat/safina_draft_store.dart';
import 'package:dear_diary/services/ai/core/ai_service.dart';
import 'package:dear_diary/services/ai/providers/mock_provider.dart';

import 'helpers/app_overrides.dart';
import 'helpers/static_decorative_gif_bundle.dart';

Future<void> _pumpFrames(WidgetTester tester, [int count = 5]) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 60));
  }
}

Future<void> _cleanUnmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('v2 — Writing Surface, Rich Text, Full Moods & Motion', () {
    testWidgets('Storybook New Entry has transparent continuous paper, rich text bar, full mood sheet, and feather quill', (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final env = AppTestOverrides();
      addTearDown(env.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: env.overrides,
          child: const MaterialApp(
            home: SanctuaryEntryEditorScreen(),
          ),
        ),
      );
      await _pumpFrames(tester);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(SanctuaryEntryEditorScreen)),
      );
      await container
          .read(appCustomizationsProvider.notifier)
          .setUiStyle(SanctuaryThemeId.storybook.uiStyle);
      await _pumpFrames(tester);

      // Continuous paper: Title & Body TextFields have filled == false (no gray boxes!)
      final textFields = tester.widgetList<TextField>(find.byType(TextField)).toList();
      expect(textFields.length, greaterThanOrEqualTo(2));
      for (final tf in textFields) {
        expect(tf.decoration?.filled, isFalse,
            reason: 'Editor text fields must sit seamlessly on paper with no filled box');
      }

      // Rich-text toggle expands Classic rich-text formatting controls cleanly
      expect(find.byKey(const Key('editor_rich_text_toggle')), findsOneWidget);
      await tester.tap(find.byKey(const Key('editor_rich_text_toggle')));
      await _pumpFrames(tester);
      expect(find.byKey(const Key('editor_rich_text_bar')), findsOneWidget);

      // Full mood collection button opens all moods alongside 5 quick moods
      expect(find.byKey(const Key('editor_more_moods_button')), findsOneWidget);
      await tester.tap(find.byKey(const Key('editor_more_moods_button')));
      await _pumpFrames(tester);
      expect(find.text('All Moods'), findsOneWidget);
      Navigator.of(tester.element(find.text('All Moods'))).pop();
      await _pumpFrames(tester);

      await _cleanUnmount(tester);
    });

    testWidgets('Typewriter renders genuine CarriageRailAssembly & Jade Serenity renders grapheme pen without error on Urdu/English', (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final env = AppTestOverrides();
      addTearDown(env.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: env.overrides,
          child: const MaterialApp(home: SanctuaryEntryEditorScreen()),
        ),
      );
      await _pumpFrames(tester);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(SanctuaryEntryEditorScreen)),
      );

      // Typewriter carriage rail present
      await container
          .read(appCustomizationsProvider.notifier)
          .setUiStyle(SanctuaryThemeId.typewriter.uiStyle);
      await _pumpFrames(tester);
      expect(find.byKey(const Key('typewriter_carriage_rail')), findsOneWidget);

      // Jade Serenity editing mixed English + Urdu joined script with combining marks
      await container
          .read(appCustomizationsProvider.notifier)
          .setUiStyle(SanctuaryThemeId.jadeSerenity.uiStyle);
      await _pumpFrames(tester);
      final bodyField = find.byType(TextField).last;
      await tester.tap(bodyField);
      await tester.enterText(bodyField, 'Peaceful evening — آج کا دن خوبصورت تھا');
      await _pumpFrames(tester);
      expect(tester.takeException(), isNull);

      await _cleanUnmount(tester);
    });
  });

  group('v2 — 4 Home Left Shortcuts & Consolidated Theme Mode', () {
    test('Home shortcuts cap at 4 active items and support deterministic reordering', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(appCustomizationsProvider.notifier);
      expect(
        container.read(appCustomizationsProvider).homeShortcuts,
        contains(HomeQuickShortcut.studyBuddy.id),
      );
      // Toggling a 5th item while 4 are active replaces the last slot and stays capped at 4
      await notifier.toggleHomeShortcut(HomeQuickShortcut.waxSeal.id);
      final afterAdd = container.read(appCustomizationsProvider).homeShortcuts;
      expect(afterAdd.length, 4);
      expect(afterAdd.contains(HomeQuickShortcut.waxSeal.id), isTrue);

      // Reorder waxSeal to index 0
      final idx = afterAdd.indexOf(HomeQuickShortcut.waxSeal.id);
      await notifier.reorderHomeShortcuts(idx, 0);
      expect(
        container.read(appCustomizationsProvider).homeShortcuts.first,
        HomeQuickShortcut.waxSeal.id,
      );

      // Move down by +1 -> moves to index 1
      await notifier.moveHomeShortcut(HomeQuickShortcut.waxSeal.id, 1);
      expect(
        container.read(appCustomizationsProvider).homeShortcuts[1],
        HomeQuickShortcut.waxSeal.id,
      );
    });

    testWidgets('Theme Mode is consolidated into Customizations (no duplicate Theme Mode in Settings)', (tester) async {
      final env = AppTestOverrides();
      addTearDown(env.dispose);

      // SettingsScreen no longer renders duplicate Theme Mode tile
      await tester.pumpWidget(
        ProviderScope(
          overrides: env.overrides,
          child: const MaterialApp(home: SettingsScreen()),
        ),
      );
      await _pumpFrames(tester);
      expect(find.text('Theme Mode'), findsNothing);

      // About -> Updates card is present inside Settings
      await tester.scrollUntilVisible(
        find.byKey(const Key('settings_about_updates_card')),
        300,
      );
      expect(find.byKey(const Key('settings_about_updates_card')), findsOneWidget);

      // CustomizationsScreen hosts the ONE consolidated Theme Mode control
      await tester.pumpWidget(
        ProviderScope(
          overrides: env.overrides,
          child: const MaterialApp(home: CustomizationsScreen()),
        ),
      );
      await _pumpFrames(tester);
      expect(find.byKey(const Key('consolidated_theme_mode_tile')), findsOneWidget);

      await _cleanUnmount(tester);
    });
  });

  group('v2 — Safina Landing Actions, Persistent Drafts & Insights Overview', () {
    test('SafinaDraftStore preserves per-conversation drafts and clears ONLY submitted text on confirmed send', () async {
      await SafinaDraftStore.instance.saveDraft('conv_a', 'Unsent thought A');
      await SafinaDraftStore.instance.saveDraft('conv_b', 'Unsent thought B');
      expect(await SafinaDraftStore.instance.loadDraft('conv_a'), 'Unsent thought A');
      expect(await SafinaDraftStore.instance.loadDraft('conv_b'), 'Unsent thought B');

      // Confirmed send when user typed extra text while request was in flight
      final remaining = await SafinaDraftStore.instance.clearSubmittedOnly(
        conversationId: 'conv_a',
        submittedText: 'Unsent thought A',
        currentComposerText: 'Unsent thought A and a follow-up question',
      );
      expect(remaining, 'and a follow-up question');
      expect(await SafinaDraftStore.instance.loadDraft('conv_a'), 'and a follow-up question');

      // Confirmed send when user did not type extra text -> cleared cleanly
      final cleared = await SafinaDraftStore.instance.clearSubmittedOnly(
        conversationId: 'conv_b',
        submittedText: 'Unsent thought B',
        currentComposerText: 'Unsent thought B',
      );
      expect(cleared, isEmpty);
      expect(await SafinaDraftStore.instance.loadDraft('conv_b'), isEmpty);
    });

    test('ChatbotService handles the 4 Safina landing actions locally offline', () {
      expect(ChatbotService.canHandleLocally('Reflect with me'), isTrue);
      expect(ChatbotService.canHandleLocally('Help me start writing'), isTrue);
      expect(ChatbotService.canHandleLocally('Summarize today'), isTrue);
      expect(ChatbotService.canHandleLocally('Understand my mood'), isTrue);
    });

    testWidgets('Safina empty landing renders exact 4 action cards and preserves unsent draft across rebuilds', (tester) async {
      // Keep the navigation/draft regression independent of animated image
      // scheduling by simulating the platform's reduced-motion setting.
      tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final env = AppTestOverrides();
      addTearDown(env.dispose);

      // Ensure Selected Diaries memory mode for local quick actions
      await const CompanionProfile(memoryMode: SafinaMemoryMode.selectedDiaries)
          .saveToPrefs();

      final staticAssets = StaticDecorativeGifBundle();
      final chatOverrides = [
        ...env.overrides,
        primaryAIProviderProvider.overrideWith((ref) async => MockProvider()),
        aiServiceProvider.overrideWith(
          (ref) async => AIService(primary: MockProvider()),
        ),
        chatMessagesProvider.overrideWith((ref) => Stream.value(const [])),
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: chatOverrides,
          child: MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(412, 915),
                disableAnimations: true,
              ),
              child: DefaultAssetBundle(
                bundle: staticAssets,
                child: const ChatScreen(),
              ),
            ),
          ),
        ),
      );
      await _pumpFrames(tester, 8);

      expect(find.text('How can I support you today?'), findsOneWidget);
      expect(find.byKey(const Key('safina_action_reflect')), findsOneWidget);
      expect(find.byKey(const Key('safina_action_start_writing')), findsOneWidget);
      expect(find.byKey(const Key('safina_action_summarize_today')), findsOneWidget);
      expect(find.byKey(const Key('safina_action_understand_mood')), findsOneWidget);

      // Type draft in composer -> unmount & remount screen -> draft survives!
      await tester.enterText(
        find.byKey(const Key('safina_composer_field')),
        'Keep this unsent draft safe',
      );
      await _pumpFrames(tester, 3);

      await _cleanUnmount(tester);
      await tester.pumpWidget(
        ProviderScope(
          overrides: chatOverrides,
          child: MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(412, 915),
                disableAnimations: true,
              ),
              child: DefaultAssetBundle(
                bundle: staticAssets,
                child: const ChatScreen(),
              ),
            ),
          ),
        ),
      );
      await _pumpFrames(tester, 8);

      final field = tester.widget<TextField>(find.byKey(const Key('safina_composer_field')));
      expect(field.controller?.text, 'Keep this unsent draft safe');

      await _cleanUnmount(tester);
    });

    testWidgets('SanctuaryInsightsOverview renders period pills, Mood Flow, summary cards, and highlights across themes', (tester) async {
      final env = AppTestOverrides();
      addTearDown(env.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: env.overrides,
          child: const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                padding: EdgeInsets.all(16),
                child: SanctuaryInsightsOverview(),
              ),
            ),
          ),
        ),
      );
      await _pumpFrames(tester, 6);

      expect(find.text('Your Mood Flow'), findsOneWidget);
      expect(find.text('This Week'), findsOneWidget);
      expect(find.text('This Month'), findsOneWidget);
      expect(find.text('All Time'), findsOneWidget);
      expect(find.text('Your Highlights'), findsOneWidget);

      await tester.tap(find.text('This Month'));
      await _pumpFrames(tester, 3);
      await tester.tap(find.text('All Time'));
      await _pumpFrames(tester, 3);
      expect(tester.takeException(), isNull);

      await _cleanUnmount(tester);
    });
  });
}
