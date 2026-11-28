import 'package:dear_diary/services/ai/core/ai_service.dart';
import 'package:dear_diary/services/ai/core/ai_settings_store.dart';
import 'package:dear_diary/services/ai/core/ai_types.dart';
import 'package:dear_diary/services/ai/providers/provider_factory.dart';

Future<void> main(List<String> args) async {
  print('====================================================');
  print('   Dear Diary — Live AI Service Terminal Runner');
  print('====================================================\n');

  final store = AISettingsStore();
  store.setMemoryOnly(true);

  // Check configured keys
  print('Checking configured provider keys:');
  for (final provider in ['groq', 'nvidia', 'openrouter', 'openai', 'gemini', 'claude']) {
    final key = await store.getApiKey(provider);
    final status = (key != null && key.isNotEmpty)
        ? 'CONFIGURED (${AISettingsStore.maskKey(key)})'
        : 'NOT CONFIGURED';
    print('  • $provider: $status');
  }
  print('');

  // 1. GROQ TEST
  final groqKey = await store.getApiKey('groq');
  if (groqKey != null && groqKey.isNotEmpty) {
    print('────────────────────────────────────────────────────');
    print('▶ Testing Groq Provider');
    print('────────────────────────────────────────────────────');

    try {
      final groqProvider = await AIProviderFactory.create('groq', store);
      final aiService = AIService(primary: groqProvider);

      print('[Query 1] Fast classification model (openai/gpt-oss-20b)...');
      final t1 = DateTime.now();
      final res1 = await aiService.generateText(
        const AIGenerateRequest(
          prompt: 'Say: "Groq ultra-fast response confirmed." in one sentence.',
          task: AITask.classification,
        ),
      );
      final d1 = DateTime.now().difference(t1).inMilliseconds;
      print('  Response (${d1}ms): "${res1.text.trim()}"');
      print('  Model Used: ${res1.model}');
      print('  Tokens: prompt=${res1.usage?.promptTokens}, completion=${res1.usage?.completionTokens}\n');

      print('[Query 2] Model Selection (Switching to qwen/qwen3.8-27b)...');
      final t2 = DateTime.now();
      final res2 = await aiService.generateText(
        const AIGenerateRequest(
          prompt: 'State 1 vintage adjective for ink.',
          model: 'qwen/qwen3.8-27b',
          task: AITask.reasoning,
        ),
      );
      final d2 = DateTime.now().difference(t2).inMilliseconds;
      print('  Response (${d2}ms): "${res2.text.trim()}"');
      print('  Model Used: ${res2.model}');
      print('  Tokens: prompt=${res2.usage?.promptTokens}, completion=${res2.usage?.completionTokens}\n');

      print('[Query 3] Structured JSON Extraction...');
      final t3 = DateTime.now();
      final jsonRes = await aiService.generateJSON(
        const AIJsonRequest(
          prompt: 'Extract mood and rating (1-5) for: "I feel grateful for a peaceful rainy morning with hot tea."',
          schemaHint: '{"mood": "peaceful", "rating": 5}',
        ),
      );
      final d3 = DateTime.now().difference(t3).inMilliseconds;
      print('  Parsed JSON (${d3}ms): $jsonRes\n');
    } catch (e, st) {
      print('  ❌ Groq error: $e\n$st\n');
    }
  }

  // 2. NVIDIA NIM TEST
  final nvidiaKey = await store.getApiKey('nvidia');
  if (nvidiaKey != null && nvidiaKey.isNotEmpty) {
    print('────────────────────────────────────────────────────');
    print('▶ Testing NVIDIA NIM Provider');
    print('────────────────────────────────────────────────────');

    try {
      final nvidiaProvider = await AIProviderFactory.create('nvidia', store);
      final aiService = AIService(primary: nvidiaProvider);

      print('[Query 1] Text generation (Default: deepseek-ai/deepseek-v4-flash-0731)...');
      final t1 = DateTime.now();
      final res1 = await aiService.generateText(
        const AIGenerateRequest(
          prompt: 'State why journaling preserves personal clarity in 1 sentence.',
          task: AITask.classification,
        ),
      );
      final d1 = DateTime.now().difference(t1).inMilliseconds;
      print('  Response (${d1}ms): "${res1.text.trim()}"');
      print('  Model Used: ${res1.model}\n');

      print('[Query 2] Model Selection Override (meta/llama-3.2-11b-vision-instruct)...');
      final t2 = DateTime.now();
      final res2 = await aiService.generateText(
        const AIGenerateRequest(
          prompt: 'What color is dried vintage parchment? Answer in 1 word.',
          model: 'meta/llama-3.2-11b-vision-instruct',
          task: AITask.reasoning,
        ),
      );
      final d2 = DateTime.now().difference(t2).inMilliseconds;
      print('  Response (${d2}ms): "${res2.text.trim()}"');
      print('  Model Used: ${res2.model}\n');
    } catch (e, st) {
      print('  ❌ NVIDIA NIM error: $e\n$st\n');
    }
  }

  // 3. OPENROUTER TEST
  final openrouterKey = await store.getApiKey('openrouter');
  if (openrouterKey != null && openrouterKey.isNotEmpty) {
    print('────────────────────────────────────────────────────');
    print('▶ Testing OpenRouter Provider (meta-llama/llama-3.3-70b-instruct)');
    print('────────────────────────────────────────────────────');

    try {
      final openrouterProvider = await AIProviderFactory.create('openrouter', store);
      final aiService = AIService(primary: openrouterProvider);

      print('[Query 1] Text generation...');
      final t1 = DateTime.now();
      final res1 = await aiService.generateText(
        const AIGenerateRequest(
          prompt: 'Say: "OpenRouter connection established." in one short sentence.',
          model: 'meta-llama/llama-3.3-70b-instruct',
          task: AITask.reasoning,
        ),
      );
      final d1 = DateTime.now().difference(t1).inMilliseconds;
      print('  Response (${d1}ms): "${res1.text.trim()}"');
      print('  Model Used: ${res1.model}\n');
    } catch (e, st) {
      print('  ❌ OpenRouter error: $e\n$st\n');
    }
  }

  // 4. CUSTOM QUERY IF PASSED VIA ARGS
  if (args.isNotEmpty) {
    final customPrompt = args.join(' ');
    print('────────────────────────────────────────────────────');
    print('▶ Custom Terminal Query: "$customPrompt"');
    print('────────────────────────────────────────────────────');
    try {
      // Use active provider or first configured
      final activeName = await AIProviderFactory.resolveActiveProviderName(store);
      final p = await AIProviderFactory.create(activeName, store);
      final svc = AIService(primary: p);
      final res = await svc.generateText(
        AIGenerateRequest(
          prompt: customPrompt,
          task: AITask.reasoning,
        ),
      );
      print('Response (${res.provider} / ${res.model}):');
      print(res.text.trim());
    } catch (e) {
      print('Error during custom query: $e');
    }
  }

  print('====================================================');
  print('   AI Service Terminal Execution Complete!');
  print('====================================================');
}
