@Tags(['network'])
@Timeout(Duration(minutes: 2))
library;

import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:dear_diary/services/ai/core/ai_service.dart';
import 'package:dear_diary/services/ai/core/ai_settings_store.dart';
import 'package:dear_diary/services/ai/core/ai_types.dart';
import 'package:dear_diary/services/ai/providers/provider_factory.dart';

void main() {
  HttpOverrides.global = null;
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  late AISettingsStore store;

  setUp(() {
    HttpOverrides.global = null;
    store = AISettingsStore();
    store.setMemoryOnly(true);
  });

  group('Live AI API & Model Selection Verification', () {
    test('1. Groq - API connection, Model selection, Text and JSON', () async {
      final key = await store.getApiKey('groq');
      if (key == null || key.isEmpty) {
        print('SKIPPING Groq test: No key found in .env');
        return;
      }

      print('\n═══════════════════════════════════════════════════');
      print('>>> [TEST] Groq Live API & Model Selection');
      print('═══════════════════════════════════════════════════');

      final groqProvider = await AIProviderFactory.create('groq', store);
      final aiService = AIService(primary: groqProvider);

      // Test 1: Task-based default model (classification -> openai/gpt-oss-20b)
      print('1. Testing task-based default model (classification -> openai/gpt-oss-20b)...');
      final res1 = await aiService.generateText(
        const AIGenerateRequest(
          prompt: 'Say "Groq is working!" and nothing else.',
          task: AITask.classification,
        ),
      );
      print('   Response: "${res1.text.trim()}"');
      print('   Model reported: ${res1.model}');
      expect(res1.text.trim(), isNotEmpty);
      expect(res1.model, contains('openai/gpt-oss-20b'));

      // Test 1b: Task-based default model for reasoning (reasoning -> openai/gpt-oss-120b)
      print('1b. Testing task-based default model (reasoning -> openai/gpt-oss-120b)...');
      final res1b = await aiService.generateText(
        const AIGenerateRequest(
          prompt: 'State 1 vintage adjective for ink.',
          task: AITask.reasoning,
        ),
      );
      print('   Response: "${res1b.text.trim()}"');
      print('   Model reported: ${res1b.model}');
      expect(res1b.text.trim(), isNotEmpty);
      expect(res1b.model, contains('openai/gpt-oss-120b'));

      // Test 2: Model Selection Override (qwen/qwen3.8-27b)
      print('2. Testing model selection override to qwen/qwen3.8-27b...');
      final res2 = await aiService.generateText(
        const AIGenerateRequest(
          prompt: 'Say "Qwen model online" in 3 words.',
          model: 'qwen/qwen3.8-27b',
          task: AITask.classification,
        ),
      );
      print('   Response: "${res2.text.trim()}"');
      print('   Model reported: ${res2.model}');
      expect(res2.text.trim(), isNotEmpty);
      expect(res2.model, contains('qwen/qwen3.8-27b'));

      // Test 3: Structured JSON generation
      print('3. Testing JSON generation...');
      final jsonRes = await aiService.generateJSON(
        const AIJsonRequest(
          prompt: 'Extract mood and rating (1-5) for: "I had a wonderful and peaceful day reading in the garden."',
          schemaHint: '{"mood": "peaceful", "rating": 5}',
        ),
      );
      print('   Parsed JSON: $jsonRes');
      expect(jsonRes, isA<Map<String, dynamic>>());
      expect(jsonRes.isNotEmpty, isTrue);
      print('   ✓ Groq tests PASSED!\n');
    });

    test('2. NVIDIA NIM - API connection, Model selection', () async {
      final key = await store.getApiKey('nvidia');
      if (key == null || key.isEmpty) {
        print('SKIPPING NVIDIA test: No key found in .env');
        return;
      }

      print('\n═══════════════════════════════════════════════════');
      print('>>> [TEST] NVIDIA NIM Live API & Model Selection');
      print('═══════════════════════════════════════════════════');

      final nvidiaProvider = await AIProviderFactory.create('nvidia', store);
      final aiService = AIService(primary: nvidiaProvider);

      // Test 1: Default text generation (deepseek-ai/deepseek-v4-flash-0731)
      print('1. Testing NVIDIA NIM default model...');
      final res1 = await aiService.generateText(
        const AIGenerateRequest(
          prompt: 'Say "NVIDIA NIM online" and nothing else.',
          task: AITask.classification,
        ),
      );
      print('   Response: "${res1.text.trim()}"');
      print('   Model reported: ${res1.model}');
      expect(res1.text.trim(), isNotEmpty);
      expect(res1.model, contains('meta/llama-3.2-11b-vision-instruct'));

      // Test 2: Model Selection Override (meta/llama-3.2-11b-vision-instruct)
      print('2. Testing NVIDIA model selection override (meta/llama-3.2-11b-vision-instruct)...');
      final res2 = await aiService.generateText(
        const AIGenerateRequest(
          prompt: 'What is one vintage synonym for journal? Answer in 1 word.',
          model: 'meta/llama-3.2-11b-vision-instruct',
          task: AITask.reasoning,
        ),
      );
      print('   Response: "${res2.text.trim()}"');
      print('   Model reported: ${res2.model}');
      expect(res2.text.trim(), isNotEmpty);
      expect(res2.model, equals('meta/llama-3.2-11b-vision-instruct'));
      print('   ✓ NVIDIA NIM tests PASSED!\n');
    });

    test('3. OpenRouter - API connection & Model Selection', () async {
      final key = await store.getApiKey('openrouter');
      if (key == null || key.isEmpty) {
        print('SKIPPING OpenRouter test: No key found in .env');
        return;
      }

      print('\n═══════════════════════════════════════════════════');
      print('>>> [TEST] OpenRouter Live API & Model Selection');
      print('═══════════════════════════════════════════════════');

      final openrouterProvider = await AIProviderFactory.create('openrouter', store);
      final aiService = AIService(primary: openrouterProvider);

      // Test 1: Generate text with meta-llama/llama-3.3-70b-instruct (with retry for parallel test contention)
      print('1. Testing OpenRouter generation...');
      AIGenerateResponse? res1;
      for (int attempt = 1; attempt <= 3; attempt++) {
        try {
          res1 = await aiService.generateText(
            const AIGenerateRequest(
              prompt: 'Say "OpenRouter ready" in 2 words.',
              model: 'meta-llama/llama-3.3-70b-instruct',
              task: AITask.reasoning,
            ),
          );
          break;
        } catch (e) {
          if (attempt == 3) rethrow;
          print('   OpenRouter attempt $attempt failed ($e), retrying in 2s...');
          await Future.delayed(const Duration(seconds: 2));
        }
      }

      print('   Response: "${res1?.text.trim()}"');
      print('   Model reported: ${res1?.model}');
      expect(res1, isNotNull);
      expect(res1!.text.trim(), isNotEmpty);
      expect(res1.model, equals('meta-llama/llama-3.3-70b-instruct'));
      print('   ✓ OpenRouter tests PASSED!\n');
    }, timeout: const Timeout(Duration(minutes: 2)));
  });
}
