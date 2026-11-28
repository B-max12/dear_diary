import 'dart:convert';
import '../core/ai_config.dart';
import '../core/ai_errors.dart';
import '../core/ai_types.dart';
import 'base_http_provider.dart';

/// Adapter for OpenAI API (GPT-4o, GPT-4o-mini, text-embedding-3-small).
class OpenAIProvider extends BaseHttpProvider {
  OpenAIProvider({
    required super.apiKey,
    this.modelOverride,
    super.baseUrlOverride,
    super.httpClient,
  });

  final String? modelOverride;

  @override
  String get name => 'openai';

  @override
  String get displayName => 'OpenAI';

  @override
  Set<AICapability> get capabilities => const {
        AICapability.textGeneration,
        AICapability.jsonGeneration,
        AICapability.embedding,
        AICapability.streaming,
      };

  @override
  List<String> get availableModels => const [
        'gpt-4o-mini',
        'gpt-4o',
        'gpt-4-turbo',
      ];

  String get _baseUrl => baseUrlOverride ?? 'https://api.openai.com/v1';

  Map<String, String> get _headers => {
        'Authorization': 'Bearer $apiKey',
        'Content-Type': 'application/json',
      };

  @override
  Future<AIGenerateResponse> generateText(AIGenerateRequest request) async {
    final endpoint = Uri.parse('$_baseUrl/chat/completions');
    validateEndpoint(endpoint);

    final model = request.model ?? modelOverride ?? AIConfig.defaultModelFor(name, request.task);
    final messages = <Map<String, String>>[];
    if (request.systemPrompt != null && request.systemPrompt!.isNotEmpty) {
      messages.add({'role': 'system', 'content': request.systemPrompt!});
    }
    messages.add({'role': 'user', 'content': request.prompt});

    final payload = {
      'model': model,
      'messages': messages,
      if (request.temperature != null) 'temperature': request.temperature,
      if (request.maxTokens != null) 'max_tokens': request.maxTokens,
    };

    final response = await client.post(
      endpoint,
      headers: _headers,
      body: jsonEncode(payload),
    );

    if (response.statusCode != 200) {
      throw mapHttpError(response);
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final choices = data['choices'] as List?;
    if (choices == null || choices.isEmpty) {
      throw AIProviderError('No choices returned by OpenAI', provider: name);
    }

    final message = choices.first['message'] as Map<String, dynamic>?;
    final text = message?['content']?.toString() ?? '';

    return AIGenerateResponse(
      text: text,
      model: model,
      provider: name,
      usage: AIUsageStats.fromJson(data['usage'] as Map<String, dynamic>?),
    );
  }

  @override
  Future<Map<String, dynamic>> generateJSON(AIJsonRequest request) async {
    final endpoint = Uri.parse('$_baseUrl/chat/completions');
    validateEndpoint(endpoint);

    final model = request.model ?? modelOverride ?? AIConfig.defaultModelFor(name, request.task);
    final messages = <Map<String, String>>[];

    final effectiveSystem = [
      if (request.systemPrompt != null) request.systemPrompt!,
      'Respond ONLY with valid JSON. Do not include markdown formatting or conversational filler.',
      if (request.schemaHint != null) 'Required schema:\n${request.schemaHint}',
    ].join('\n\n');

    messages.add({'role': 'system', 'content': effectiveSystem});
    messages.add({'role': 'user', 'content': request.prompt});

    final payload = {
      'model': model,
      'messages': messages,
      'response_format': {'type': 'json_object'},
      if (request.temperature != null) 'temperature': request.temperature,
    };

    final response = await client.post(
      endpoint,
      headers: _headers,
      body: jsonEncode(payload),
    );

    if (response.statusCode != 200) {
      throw mapHttpError(response);
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final choices = data['choices'] as List?;
    final message = choices?.firstOrNull?['message'] as Map<String, dynamic>?;
    final content = message?['content']?.toString() ?? '{}';

    return extractJsonObject(content);
  }

  @override
  Future<AIEmbedResponse> embed(AIEmbedRequest request) async {
    final endpoint = Uri.parse('$_baseUrl/embeddings');
    validateEndpoint(endpoint);

    final model = request.model ?? AIConfig.defaultModelFor(name, AITask.embedding);
    final payload = {
      'model': model,
      'input': request.text,
    };

    final response = await client.post(
      endpoint,
      headers: _headers,
      body: jsonEncode(payload),
    );

    if (response.statusCode != 200) {
      throw mapHttpError(response);
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final items = data['data'] as List?;
    if (items == null || items.isEmpty) {
      throw AIProviderError('No embedding data returned from OpenAI', provider: name);
    }

    final embeddingList = (items.first['embedding'] as List).cast<num>().map((n) => n.toDouble()).toList();

    return AIEmbedResponse(
      embedding: embeddingList,
      model: model,
      provider: name,
      dimensions: embeddingList.length,
    );
  }

  @override
  Future<AIError?> testConnection() async {
    try {
      await generateText(const AIGenerateRequest(
        prompt: 'ping',
        task: AITask.classification,
        maxTokens: 1,
      ));
      return null;
    } on AIError catch (e) {
      return e;
    } catch (e) {
      return AIProviderError('Connection test failed: $e', provider: name);
    }
  }
}
