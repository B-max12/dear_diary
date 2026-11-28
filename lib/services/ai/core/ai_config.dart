import 'dart:math';
import 'ai_types.dart';

/// Configuration for exponential retry backoff with randomized jitter.
class RetryPolicy {
  const RetryPolicy({
    this.maxRetries = 3,
    this.baseDelay = const Duration(seconds: 1),
    this.maxDelay = const Duration(seconds: 30),
    this.jitterFactor = 0.25,
  });

  final int maxRetries;
  final Duration baseDelay;
  final Duration maxDelay;

  /// Fraction of computed delay (0.0 to 1.0) to add/subtract as random jitter.
  final double jitterFactor;

  /// Calculates backoff delay for an [attempt] (0-indexed).
  /// If [serverSuggested] is non-null (e.g. from a 429 Retry-After header), it takes precedence.
  Duration calculateDelay(int attempt, [Duration? serverSuggested]) {
    if (serverSuggested != null) {
      return serverSuggested;
    }

    final exponentialSeconds = baseDelay.inMilliseconds * pow(2, attempt) / 1000.0;
    final cappedSeconds = min(exponentialSeconds, maxDelay.inMilliseconds / 1000.0);

    // Add uniform jitter in range [-jitterFactor, +jitterFactor]
    final random = Random();
    final jitterMultiplier = 1.0 + (random.nextDouble() * 2.0 - 1.0) * jitterFactor;
    final finalMillis = (cappedSeconds * 1000 * jitterMultiplier).clamp(
      baseDelay.inMilliseconds.toDouble(),
      maxDelay.inMilliseconds.toDouble(),
    );

    return Duration(milliseconds: finalMillis.round());
  }
}

/// Global AI configuration constants, task timeouts, and default model mappings.
abstract final class AIConfig {
  /// Default retry policy for transient errors.
  static const RetryPolicy defaultRetry = RetryPolicy(
    maxRetries: 3,
    baseDelay: Duration(seconds: 1),
    maxDelay: Duration(seconds: 30),
    jitterFactor: 0.25,
  );

  /// Default timeout mapped by task category.
  static const Map<AITask, Duration> defaultTimeouts = {
    AITask.classification: Duration(seconds: 10),
    AITask.summarization: Duration(seconds: 30),
    AITask.reasoning: Duration(seconds: 45),
    AITask.longContext: Duration(seconds: 60),
    AITask.embedding: Duration(seconds: 15),
  };

  /// Returns timeout for a task with an optional fallback.
  static Duration timeoutFor(AITask task) {
    return defaultTimeouts[task] ?? const Duration(seconds: 30);
  }

  /// Default models by provider and task.
  static const Map<String, Map<AITask, String>> defaultModels = {
    'openai': {
      AITask.classification: 'gpt-4o-mini',
      AITask.summarization: 'gpt-4o-mini',
      AITask.reasoning: 'gpt-4o',
      AITask.longContext: 'gpt-4o',
      AITask.embedding: 'text-embedding-3-small',
    },
    'gemini': {
      AITask.classification: 'gemini-2.0-flash',
      AITask.summarization: 'gemini-2.0-flash',
      AITask.reasoning: 'gemini-2.0-flash',
      AITask.longContext: 'gemini-2.0-flash',
      AITask.embedding: 'text-embedding-004',
    },
    'claude': {
      AITask.classification: 'claude-3-5-haiku-20241022',
      AITask.summarization: 'claude-3-5-haiku-20241022',
      AITask.reasoning: 'claude-3-5-sonnet-20241022',
      AITask.longContext: 'claude-3-5-sonnet-20241022',
    },
    'groq': {
      AITask.classification: 'openai/gpt-oss-20b',
      AITask.summarization: 'openai/gpt-oss-20b',
      AITask.reasoning: 'openai/gpt-oss-120b',
      AITask.longContext: 'openai/gpt-oss-120b',
    },
    'nvidia': {
      AITask.classification: 'meta/llama-3.2-11b-vision-instruct',
      AITask.summarization: 'meta/llama-3.2-11b-vision-instruct',
      AITask.reasoning: 'meta/llama-3.2-11b-vision-instruct',
      AITask.longContext: 'meta/llama-3.2-11b-vision-instruct',
      AITask.embedding: 'nvidia/nv-embedqa-mistral-7b-v2',
    },
  };

  /// Resolves the default model for a given provider and task.
  static String defaultModelFor(String provider, AITask task) {
    return defaultModels[provider]?[task] ?? 'default';
  }
}
