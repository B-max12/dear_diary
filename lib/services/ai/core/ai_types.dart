/// Supported AI task categories for model routing and timeout selection.
enum AITask {
  /// Fast intent detection, classification — uses cheapest model.
  classification,

  /// Daily/weekly summaries — uses mid-tier model.
  summarization,

  /// RAG reasoning, chatbot answers — uses strong model.
  reasoning,

  /// Monthly analysis, large context windows — uses long-context model.
  longContext,

  /// Vector embedding generation — uses embedding model.
  embedding,
}

/// Capability flags that a provider can declare.
enum AICapability {
  textGeneration,
  jsonGeneration,
  embedding,
  streaming,
}

// ── Requests ─────────────────────────────────────────────────────

class AIGenerateRequest {
  const AIGenerateRequest({
    required this.prompt,
    required this.task,
    this.systemPrompt,
    this.temperature,
    this.maxTokens,
    this.model,
    this.enableWebSearch = false,
  });

  final String prompt;
  final AITask task;
  final String? systemPrompt;
  final double? temperature;
  final int? maxTokens;
  final String? model;
  final bool enableWebSearch;
}

class AIJsonRequest {
  const AIJsonRequest({
    required this.prompt,
    this.task = AITask.classification,
    this.systemPrompt,
    this.schemaHint,
    this.temperature,
    this.model,
  });

  final String prompt;
  final AITask task;
  final String? systemPrompt;

  /// JSON schema hint string sent to the model.
  final String? schemaHint;
  final double? temperature;
  final String? model;
}

class AIEmbedRequest {
  const AIEmbedRequest({required this.text, this.model});
  final String text;
  final String? model;
}

// ── Responses ────────────────────────────────────────────────────

class AIGenerateResponse {
  const AIGenerateResponse({
    required this.text,
    required this.model,
    required this.provider,
    this.usage,
  });

  final String text;
  final String model;
  final String provider;
  final AIUsageStats? usage;
}

class AIEmbedResponse {
  const AIEmbedResponse({
    required this.embedding,
    required this.model,
    required this.provider,
    this.dimensions,
  });

  final List<double> embedding;
  final String model;
  final String provider;
  final int? dimensions;
}

/// Token usage statistics returned by most providers.
class AIUsageStats {
  const AIUsageStats({
    this.promptTokens,
    this.completionTokens,
    this.totalTokens,
  });

  final int? promptTokens;
  final int? completionTokens;
  final int? totalTokens;

  factory AIUsageStats.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const AIUsageStats();
    return AIUsageStats(
      promptTokens: json['prompt_tokens'] as int?,
      completionTokens: json['completion_tokens'] as int?,
      totalTokens: json['total_tokens'] as int?,
    );
  }
}
