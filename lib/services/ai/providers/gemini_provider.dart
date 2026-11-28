import 'dart:convert';
import '../core/ai_config.dart';
import '../core/ai_errors.dart';
import '../core/ai_types.dart';
import 'base_http_provider.dart';

/// Adapter for Google Gemini API (Gemini 2.0 Flash, text-embedding-004).
class GeminiProvider extends BaseHttpProvider {
  GeminiProvider({
    required super.apiKey,
    this.modelOverride,
    super.baseUrlOverride,
    super.httpClient,
  });

  final String? modelOverride;

  @override
  String get name => 'gemini';

  @override
  String get displayName => 'Google Gemini';

  @override
  Set<AICapability> get capabilities => const {
        AICapability.textGeneration,
        AICapability.jsonGeneration,
        AICapability.embedding,
        AICapability.streaming,
      };

  @override
  List<String> get availableModels => const [
        'gemini-2.0-flash',
        'gemini-1.5-flash',
        'gemini-1.5-pro',
      ];

  String get _baseUrl =>
      baseUrlOverride ?? 'https://generativelanguage.googleapis.com/v1beta';

  Map<String, String> get _headers => {
        'x-goog-api-key': apiKey,
        'Content-Type': 'application/json',
      };

  @override
  Future<AIGenerateResponse> generateText(AIGenerateRequest request) async {
    final model = request.model ?? modelOverride ?? AIConfig.defaultModelFor(name, request.task);
    final endpoint = Uri.parse('$_baseUrl/models/$model:generateContent');
    validateEndpoint(endpoint);

    final payload = <String, dynamic>{
      'contents': [
        {
          'role': 'user',
          'parts': [
            {'text': request.prompt}
          ],
        }
      ],
      if (request.systemPrompt != null && request.systemPrompt!.isNotEmpty)
        'systemInstruction': {
          'parts': [
            {'text': request.systemPrompt!}
          ],
        },
      if (request.enableWebSearch)
        'tools': [
          {'google_search': <String, dynamic>{}},
        ],
      'generationConfig': {
        if (request.temperature != null) 'temperature': request.temperature,
        if (request.maxTokens != null) 'maxOutputTokens': request.maxTokens,
      },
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
    final text = _extractCandidateText(data);
    final usage = _extractUsage(data);

    return AIGenerateResponse(
      text: text,
      model: model,
      provider: name,
      usage: usage,
    );
  }

  @override
  Future<Map<String, dynamic>> generateJSON(AIJsonRequest request) async {
    final model = request.model ?? modelOverride ?? AIConfig.defaultModelFor(name, request.task);
    final endpoint = Uri.parse('$_baseUrl/models/$model:generateContent');
    validateEndpoint(endpoint);

    final systemInstruction = [
      if (request.systemPrompt != null) request.systemPrompt!,
      'Return ONLY a valid JSON object. No other text or markdown fences.',
      if (request.schemaHint != null) 'Target Schema:\n${request.schemaHint}',
    ].join('\n\n');

    final payload = <String, dynamic>{
      'contents': [
        {
          'role': 'user',
          'parts': [
            {'text': request.prompt}
          ],
        }
      ],
      'systemInstruction': {
        'parts': [
          {'text': systemInstruction}
        ],
      },
      'generationConfig': {
        'responseMimeType': 'application/json',
        if (request.temperature != null) 'temperature': request.temperature,
      },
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
    final text = _extractCandidateText(data);

    return extractJsonObject(text);
  }

  @override
  Future<AIEmbedResponse> embed(AIEmbedRequest request) async {
    final model = request.model ?? AIConfig.defaultModelFor(name, AITask.embedding);
    final endpoint = Uri.parse('$_baseUrl/models/$model:embedContent');
    validateEndpoint(endpoint);

    final payload = {
      'model': 'models/$model',
      'content': {
        'parts': [
          {'text': request.text}
        ],
      },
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
    final embeddingMap = data['embedding'] as Map<String, dynamic>?;
    final values = embeddingMap?['values'] as List?;

    if (values == null || values.isEmpty) {
      throw AIProviderError('No embedding values returned from Gemini', provider: name);
    }

    final vector = values.cast<num>().map((n) => n.toDouble()).toList();

    return AIEmbedResponse(
      embedding: vector,
      model: model,
      provider: name,
      dimensions: vector.length,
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
      return AIProviderError('Gemini connection test failed: $e', provider: name);
    }
  }

  String _extractCandidateText(Map<String, dynamic> data) {
    final candidates = data['candidates'] as List?;
    if (candidates == null || candidates.isEmpty) {
      final promptFeedback = data['promptFeedback'];
      if (promptFeedback != null) {
        throw AIContentFilterError(
          'Gemini prompt blocked: $promptFeedback',
          provider: name,
          reason: promptFeedback.toString(),
        );
      }
      throw AIProviderError('Gemini returned no candidates', provider: name);
    }

    final candidate = candidates.first as Map<String, dynamic>;
    final finishReason = candidate['finishReason']?.toString();
    if (finishReason == 'SAFETY' || finishReason == 'BLOCKLIST') {
      throw AIContentFilterError(
        'Gemini blocked response due to safety filters ($finishReason)',
        provider: name,
        reason: finishReason,
      );
    }

    final content = candidate['content'] as Map<String, dynamic>?;
    final parts = content?['parts'] as List?;
    if (parts == null || parts.isEmpty) {
      return '';
    }

    final buffer = StringBuffer();
    for (final part in parts) {
      if (part is Map && part['text'] != null) {
        buffer.write(part['text']);
      }
    }
    return buffer.toString();
  }

  AIUsageStats? _extractUsage(Map<String, dynamic> data) {
    final meta = data['usageMetadata'] as Map<String, dynamic>?;
    if (meta == null) return null;
    return AIUsageStats(
      promptTokens: meta['promptTokenCount'] as int?,
      completionTokens: meta['candidatesTokenCount'] as int?,
      totalTokens: meta['totalTokenCount'] as int?,
    );
  }
}
