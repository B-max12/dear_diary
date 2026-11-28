import 'dart:convert';
import '../core/ai_config.dart';
import '../core/ai_errors.dart';
import '../core/ai_types.dart';
import 'base_http_provider.dart';

/// Adapter for Anthropic Claude API (Claude 3.5 Sonnet, Haiku).
class ClaudeProvider extends BaseHttpProvider {
  ClaudeProvider({
    required super.apiKey,
    this.modelOverride,
    super.baseUrlOverride,
    super.httpClient,
  });

  final String? modelOverride;

  @override
  String get name => 'claude';

  @override
  String get displayName => 'Anthropic Claude';

  @override
  Set<AICapability> get capabilities => const {
        AICapability.textGeneration,
        AICapability.jsonGeneration,
        AICapability.streaming,
      };

  @override
  List<String> get availableModels => const [
        'claude-3-5-sonnet-20241022',
        'claude-3-5-haiku-20241022',
        'claude-3-opus-20240229',
      ];

  String get _baseUrl => baseUrlOverride ?? 'https://api.anthropic.com/v1';

  Map<String, String> get _headers => {
        'x-api-key': apiKey,
        'anthropic-version': '2023-06-01',
        'content-type': 'application/json',
      };

  @override
  Future<AIGenerateResponse> generateText(AIGenerateRequest request) async {
    final endpoint = Uri.parse('$_baseUrl/messages');
    validateEndpoint(endpoint);

    final model = request.model ?? modelOverride ?? AIConfig.defaultModelFor(name, request.task);
    final payload = <String, dynamic>{
      'model': model,
      'max_tokens': request.maxTokens ?? 2048,
      'messages': [
        {'role': 'user', 'content': request.prompt}
      ],
      if (request.systemPrompt != null && request.systemPrompt!.isNotEmpty)
        'system': request.systemPrompt!,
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
    final contentList = data['content'] as List?;
    final firstBlock = contentList?.firstOrNull as Map<String, dynamic>?;
    final text = firstBlock?['text']?.toString() ?? '';

    return AIGenerateResponse(
      text: text,
      model: model,
      provider: name,
      usage: _extractUsage(data),
    );
  }

  @override
  Future<Map<String, dynamic>> generateJSON(AIJsonRequest request) async {
    final effectiveSystem = [
      if (request.systemPrompt != null) request.systemPrompt!,
      'Output ONLY a valid JSON object. No explanation, notes, or markdown fences.',
      if (request.schemaHint != null) 'Required JSON schema:\n${request.schemaHint}',
    ].join('\n\n');

    final textResponse = await generateText(AIGenerateRequest(
      prompt: request.prompt,
      task: request.task,
      model: request.model,
      systemPrompt: effectiveSystem,
      temperature: request.temperature,
    ));

    return extractJsonObject(textResponse.text);
  }

  @override
  Future<AIEmbedResponse> embed(AIEmbedRequest request) async {
    throw AIUnsupportedError(
      'Anthropic Claude does not support native vector embeddings. Configure OpenAI, Gemini, or NVIDIA as embedding provider.',
      provider: name,
      capability: AICapability.embedding,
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
      return AIProviderError('Claude connection test failed: $e', provider: name);
    }
  }

  AIUsageStats? _extractUsage(Map<String, dynamic> data) {
    final usage = data['usage'] as Map<String, dynamic>?;
    if (usage == null) return null;
    return AIUsageStats(
      promptTokens: usage['input_tokens'] as int?,
      completionTokens: usage['output_tokens'] as int?,
      totalTokens: ((usage['input_tokens'] as int? ?? 0) +
          (usage['output_tokens'] as int? ?? 0)),
    );
  }
}
