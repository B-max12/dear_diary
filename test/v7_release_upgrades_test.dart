import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:dear_diary/core/constants/app_constants.dart';
import 'package:dear_diary/core/routing/route_names.dart';
import 'package:dear_diary/domain/entities/app_customizations.dart';
import 'package:dear_diary/presentation/providers/ai_providers.dart';
import 'package:dear_diary/presentation/providers/chat_providers.dart';
import 'package:dear_diary/presentation/providers/customization_providers.dart';
import 'package:dear_diary/presentation/screens/chat/chat_screen.dart';
import 'package:dear_diary/presentation/screens/home/more_screen.dart';
import 'package:dear_diary/presentation/screens/home/nav_items.dart';
import 'package:dear_diary/presentation/screens/settings/customizations_screen.dart';
import 'package:dear_diary/services/ai/chat/chatbot_service.dart';
import 'package:dear_diary/services/ai/core/ai_errors.dart';
import 'package:dear_diary/services/ai/core/ai_provider.dart';
import 'package:dear_diary/services/ai/core/ai_service.dart';
import 'package:dear_diary/services/ai/core/ai_types.dart';

import 'ai/chatbot_service_test.dart'
    show FakeChatRepository, FakeEmbeddingService, FakeStatisticsRepository;
import 'ai/fake_diary_repository.dart';
import 'helpers/app_overrides.dart';

class _CountingProvider implements AIProvider {
  int generateTextCalls = 0;
  int generateJsonCalls = 0;

  @override
  String get name => 'counting_test';

  @override
  String get displayName => 'Counting Test';

  @override
  bool get isConfigured => true;

  @override
  Set<AICapability> get capabilities => const {
        AICapability.textGeneration,
        AICapability.jsonGeneration,
      };

  @override
  List<String> get availableModels => const ['fast-test'];

  @override
  Future<AIGenerateResponse> generateText(AIGenerateRequest request) async {
    generateTextCalls++;
    return const AIGenerateResponse(
      text: 'Warm reflection reply.',
      model: 'fast-test',
      provider: 'counting_test',
    );
  }

  @override
  Future<Map<String, dynamic>> generateJSON(AIJsonRequest request) async {
    generateJsonCalls++;
    return {'intent': 'general', 'confidence': 0.9};
  }

  @override
  Future<AIEmbedResponse> embed(AIEmbedRequest request) async {
    throw const AIUnsupportedError('not supported');
  }

  @override
  Future<AIError?> testConnection() async => null;

  @override
  void dispose() {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('v7.0.0 — Theme Mode Restricted Exclusively to Classic UI', () {
    testWidgets(
      'CustomizationsScreen shows Theme Mode ONLY in Classic and hides it in all 5 Sanctuary UIs',
      (tester) async {
        // Request platform reduced-motion before mounting screens with
        // decorative AnimatedGifIcons so no MultiFrameImageStreamCompleter
        // frame callbacks leak into subsequent tests in this isolate.
        tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);
        addTearDown(
          tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue,
        );
        SharedPreferences.setMockInitialValues({});
        final env = AppTestOverrides();
        addTearDown(env.dispose);

        final container = ProviderContainer(overrides: env.overrides);
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(home: CustomizationsScreen()),
          ),
        );
        await tester.pump(const Duration(milliseconds: 80));

        // Classic UI shows Theme Mode
        expect(
          find.byKey(const Key('consolidated_theme_mode_tile')),
          findsOneWidget,
        );

        // Every non-Classic Sanctuary UI hides Theme Mode
        for (final style in AppUiStyle.values
            .where((s) => s != AppUiStyle.classicDearDiary)) {
          await container
              .read(appCustomizationsProvider.notifier)
              .setUiStyle(style);
          await tester.pump(const Duration(milliseconds: 80));
          expect(
            find.byKey(const Key('consolidated_theme_mode_tile')),
            findsNothing,
            reason: 'Theme Mode must be removed on ${style.label}',
          );
        }

        // Switching back to Classic restores Theme Mode cleanly
        await container
            .read(appCustomizationsProvider.notifier)
            .setUiStyle(AppUiStyle.classicDearDiary);
        await tester.pump(const Duration(milliseconds: 80));
        expect(
          find.byKey(const Key('consolidated_theme_mode_tile')),
          findsOneWidget,
        );

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 50));
        PaintingBinding.instance.imageCache.clear();
        PaintingBinding.instance.imageCache.clearLiveImages();
        await tester.pump();
        expect(SchedulerBinding.instance.transientCallbackCount, 0);
      },
    );
  });

  group('v7.0.0 — BunBun Easy Access (More Screen + Default Home Shortcut)', () {
    test('BunBun Study Buddy is included in default HomeQuickShortcut.defaultIds', () {
      expect(HomeQuickShortcut.defaultIds.length, HomeQuickShortcut.maxActive);
      expect(
        HomeQuickShortcut.defaultIds,
        contains(HomeQuickShortcut.studyBuddy.id),
      );
      expect(
        allNavItems.any((i) => i.route == RouteNames.studyBuddy),
        isTrue,
      );
    });

    test('Legacy v6 untouched shortcut defaults migrate once to include BunBun', () async {
      SharedPreferences.setMockInitialValues({
        'dear_diary.customizations.v1': jsonEncode(
          const AppCustomizations(
            homeShortcuts: HomeQuickShortcut.legacyV6DefaultIds,
          ).toJson(),
        ),
      });

      final container = ProviderContainer();
      addTearDown(container.dispose);

      container.read(appCustomizationsProvider);
      await Future<void>.delayed(const Duration(milliseconds: 60));

      expect(
        container.read(appCustomizationsProvider).homeShortcuts,
        contains(HomeQuickShortcut.studyBuddy.id),
      );
    });

    test('Custom user shortcut selection is never overwritten by v7 migration', () async {
      SharedPreferences.setMockInitialValues({
        'dear_diary.customizations.v1': jsonEncode(
          const AppCustomizations(
            homeShortcuts: ['gratitude_jar', 'wax_seal'],
          ).toJson(),
        ),
      });

      final container = ProviderContainer();
      addTearDown(container.dispose);

      container.read(appCustomizationsProvider);
      await Future<void>.delayed(const Duration(milliseconds: 60));

      expect(
        container.read(appCustomizationsProvider).homeShortcuts,
        ['gratitude_jar', 'wax_seal'],
      );
    });

    testWidgets('MoreScreen exposes a top-level 1-tap BunBun Study Buddy card', (tester) async {
      tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      SharedPreferences.setMockInitialValues({});
      final env = AppTestOverrides();
      addTearDown(env.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: env.overrides,
          child: const MaterialApp(home: MoreScreen()),
        ),
      );
      await tester.pump(const Duration(milliseconds: 80));

      expect(find.byKey(const Key('more_bunbun_card')), findsOneWidget);
      expect(find.text('BunBun Study Buddy'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
      PaintingBinding.instance.imageCache.clear();
      PaintingBinding.instance.imageCache.clearLiveImages();
      await tester.pump();
      expect(SchedulerBinding.instance.transientCallbackCount, 0);
    });
  });

  group('v7.0.0 — Fast Instant Safina Loading & Single-Call Responses', () {
    test('chatMessagesProvider emits empty list immediately when no conversation is active', () async {
      SharedPreferences.setMockInitialValues({});
      final env = AppTestOverrides();
      addTearDown(env.dispose);
      final container = ProviderContainer(overrides: env.overrides);
      addTearDown(container.dispose);

      final sub = container.listen(chatMessagesProvider, (_, __) {});
      addTearDown(sub.close);

      final messages = await container.read(chatMessagesProvider.future);
      expect(messages, isEmpty);
    });

    testWidgets(
      'ChatScreen renders full landing UI on Frame 1 even while aiServiceProvider is still loading',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final env = AppTestOverrides();
        addTearDown(env.dispose);

        final pendingAi = Completer<AIService>();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              ...env.overrides,
              aiServiceProvider.overrideWith((ref) => pendingAi.future),
            ],
            child: const MaterialApp(home: ChatScreen()),
          ),
        );
        // Single frame — must ALREADY show Safina landing & composer, ZERO blocking spinner!
        await tester.pump();

        expect(find.byKey(const Key('safina_landing_view')), findsOneWidget);
        expect(find.byKey(const Key('safina_composer_field')), findsOneWidget);
        expect(find.byKey(const Key('safina_action_reflect')), findsOneWidget);
        expect(find.byType(CircularProgressIndicator), findsNothing);

        // Clean Drift stream teardown before ProviderScope disposes
        pendingAi.complete(AIService(primary: _CountingProvider()));
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 50));
      },
    );

    test(
      'ChatbotService skips extra LLM intent classification round-trip on normal conversations',
      () async {
        SharedPreferences.setMockInitialValues({});
        final provider = _CountingProvider();
        final aiService = AIService(primary: provider);
        final chatbot = ChatbotService(
          aiService: aiService,
          diaryRepository: FakeDiaryRepository(),
          embeddingService: FakeEmbeddingService(),
          chatRepository: FakeChatRepository(),
          statisticsRepository: FakeStatisticsRepository(),
        );

        final res = await chatbot.sendMessage(
          conversationId: 'conv_fast',
          userMessage: 'I had a calm evening walk by the trees today.',
        );

        expect(res.text, contains('Warm reflection reply'));
        expect(provider.generateTextCalls, 1);
        expect(
          provider.generateJsonCalls,
          0,
          reason: 'Normal conversation must not incur a second LLM round-trip',
        );
      },
    );
  });

  group('v8.0.0 — Version Parity', () {
    test('pubspec.yaml and AppConstants match v8.0.0+19', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      expect(pubspec, contains('version: 8.0.0+19'));
      expect(AppConstants.appVersionName, '8.0.0');
      expect(AppConstants.appVersionCode, 19);
    });
  });
}
