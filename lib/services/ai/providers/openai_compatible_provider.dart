import 'dart:convert';
import 'package:http/http.dart' as http;
import '../core/ai_config.dart';
import '../core/ai_errors.dart';
import '../core/ai_types.dart';
import 'base_http_provider.dart';

/// Generic adapter for OpenAI-compatible REST APIs
/// (Groq, NVIDIA NIM, OpenRouter, Mistral, Ollama, LocalAI, etc.).
class OpenAICompatibleProvider extends BaseHttpProvider {
  OpenAICompatibleProvider({
    required super.apiKey,
    required this.providerId,
    required this.providerDisplayName,
    required this.defaultBaseUrl,
    required this.supportedModels,
    this.supportsEmbeddings = false,
    this.defaultEmbeddingModel,
    this.modelOverride,
    this.customHeaders = const {},
    super.baseUrlOverride,
    super.httpClient,
  });

  final String providerId;
  final String providerDisplayName;
  final String defaultBaseUrl;
  final List<String> supportedModels;
  final bool supportsEmbeddings;
  final String? defaultEmbeddingModel;
  final String? modelOverride;
  final Map<String, String> customHeaders;

  @override
  String get name => providerId;

  @override
  String get displayName => providerDisplayName;

  @override
  Set<AICapability> get capabilities => {
        AICapability.textGeneration,
        AICapability.jsonGeneration,
        AICapability.streaming,
        if (supportsEmbeddings) AICapability.embedding,
      };

  @override
  List<String> get availableModels => supportedModels;

  String get _baseUrl => (baseUrlOverride != null && baseUrlOverride!.isNotEmpty)
      ? baseUrlOverride!
      : defaultBaseUrl;

  Map<String, String> get _headers => {
        'Authorization': 'Bearer $apiKey',
        'Content-Type': 'application/json',
        ...customHeaders,
      };

  @override
  Future<AIGenerateResponse> generateText(AIGenerateRequest request) async {
    final endpoint = Uri.parse('$_baseUrl/chat/completions');
    validateEndpoint(endpoint);

    final configModel = AIConfig.defaultModelFor(name, request.task);
    final effectiveModel = request.model ??
        modelOverride ??
        (configModel != 'default' ? configModel : (supportedModels.firstOrNull ?? 'default'));

    final messages = <Map<String, String>>[];
    if (request.systemPrompt != null && request.systemPrompt!.isNotEmpty) {
      messages.add({'role': 'system', 'content': request.systemPrompt!});
    }
    messages.add({'role': 'user', 'content': request.prompt});

    final payload = {
      'model': effectiveModel,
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
      throw AIProviderError('No choices returned by $displayName', provider: name);
    }

    final message = choices.first['message'] as Map<String, dynamic>?;
    final text = message?['content']?.toString() ?? '';

    return AIGenerateResponse(
      text: text,
      model: effectiveModel,
      provider: name,
      usage: AIUsageStats.fromJson(data['usage'] as Map<String, dynamic>?),
    );
  }

  @override
  Future<Map<String, dynamic>> generateJSON(AIJsonRequest request) async {
    final effectiveSystem = [
      if (request.systemPrompt != null) request.systemPrompt!,
      'Output strictly a single valid JSON object. No explanation, notes, or markdown fences.',
      if (request.schemaHint != null) 'JSON Schema:\n${request.schemaHint}',
    ].join('\n\n');

    final res = await generateText(AIGenerateRequest(
      prompt: request.prompt,
      task: request.task,
      systemPrompt: effectiveSystem,
      temperature: request.temperature,
      model: request.model,
    ));

    return extractJsonObject(res.text);
  }

  @override
  Future<AIEmbedResponse> embed(AIEmbedRequest request) async {
    if (!supportsEmbeddings) {
      throw AIUnsupportedError(
        '$displayName does not support embedding generation',
        provider: name,
        capability: AICapability.embedding,
      );
    }

    final endpoint = Uri.parse('$_baseUrl/embeddings');
    validateEndpoint(endpoint);

    final model = request.model ??
        defaultEmbeddingModel ??
        AIConfig.defaultModelFor(name, AITask.embedding);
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
      throw AIProviderError('No embedding data returned from $displayName', provider: name);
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

  /// Preconfigured factory for Groq.
  factory OpenAICompatibleProvider.groq({
    required String apiKey,
    String? baseUrl,
    String? model,
    http.Client? client,
  }) {
    return OpenAICompatibleProvider(
      apiKey: apiKey,
      providerId: 'groq',
      providerDisplayName: 'Groq',
      defaultBaseUrl: 'https://api.groq.com/openai/v1',
      baseUrlOverride: baseUrl,
      modelOverride: model,
      supportedModels: const [
        'openai/gpt-oss-20b',
        'openai/gpt-oss-120b',
        'qwen/qwen3.8-27b',
        'groq/compound',
      ],
      supportsEmbeddings: false,
      httpClient: client,
    );
  }

  /// Preconfigured factory for NVIDIA NIM.
  factory OpenAICompatibleProvider.nvidia({
    required String apiKey,
    String? baseUrl,
    String? model,
    http.Client? client,
  }) {
    return OpenAICompatibleProvider(
      apiKey: apiKey,
      providerId: 'nvidia',
      providerDisplayName: 'NVIDIA NIM',
      defaultBaseUrl: 'https://integrate.api.nvidia.com/v1',
      baseUrlOverride: baseUrl,
      modelOverride: model,
      supportedModels: const [
        'deepseek-ai/deepseek-v4-flash-0731',
        'meta/llama-3.2-11b-vision-instruct',
        'openai/gpt-oss-20b',
      ],
      supportsEmbeddings: true,
      defaultEmbeddingModel: 'nvidia/nv-embedqa-mistral-7b-v2',
      httpClient: client,
    );
  }

  /// Preconfigured factory for OpenRouter.
  factory OpenAICompatibleProvider.openRouter({
    required String apiKey,
    String? baseUrl,
    String? model,
    http.Client? client,
  }) {
    return OpenAICompatibleProvider(
      apiKey: apiKey,
      providerId: 'openrouter',
      providerDisplayName: 'OpenRouter',
      defaultBaseUrl: 'https://openrouter.ai/api/v1',
      baseUrlOverride: baseUrl,
      modelOverride: model,
      supportedModels: const [
        'anthropic/claude-3.5-sonnet',
        'meta-llama/llama-3.3-70b-instruct',
        'google/gemini-2.0-flash-exp:free',
      ],
      supportsEmbeddings: false,
      customHeaders: const {
        'HTTP-Referer': 'https://deardiary.app',
        'X-Title': 'Dear Diary',
      },
      httpClient: client,
    );
  }
}
