import 'dart:async';
import 'ai_config.dart';
import 'ai_errors.dart';
import 'ai_provider.dart';
import 'ai_types.dart';

/// Orchestrator for AI requests with automatic retry, jittered backoff, and provider fallback.
class AIService {
  AIService({
    required AIProvider primary,
    AIProvider? fallback,
    RetryPolicy retryPolicy = AIConfig.defaultRetry,
  })  : _primary = primary,
        _fallback = fallback,
        _retryPolicy = retryPolicy;

  final AIProvider _primary;
  final AIProvider? _fallback;
  final RetryPolicy _retryPolicy;

  AIProvider get primaryProvider => _primary;
  AIProvider? get fallbackProvider => _fallback;
  RetryPolicy get retryPolicy => _retryPolicy;

  /// Whether any provider (primary or fallback) is configured and ready.
  bool get isConfigured => _primary.isConfigured || (_fallback != null && _fallback.isConfigured);

  /// Generates plain text using primary provider, falling back if configured.
  Future<AIGenerateResponse> generateText(AIGenerateRequest request) {
    return _executeWithFallback(
      operationName: 'generateText',
      task: request.task,
      primaryOp: (p) => p.generateText(request),
      fallbackOp: (f) => f.generateText(request),
    );
  }

  /// Generates structured JSON using primary provider, falling back if configured.
  Future<Map<String, dynamic>> generateJSON(AIJsonRequest request) {
    return _executeWithFallback(
      operationName: 'generateJSON',
      task: request.task,
      primaryOp: (p) => p.generateJSON(request),
      fallbackOp: (f) => f.generateJSON(request),
    );
  }

  /// Computes text embedding using primary provider, falling back if configured.
  Future<AIEmbedResponse> embed(AIEmbedRequest request) {
    return _executeWithFallback(
      operationName: 'embed',
      task: AITask.embedding,
      primaryOp: (p) => p.embed(request),
      fallbackOp: (f) => f.embed(request),
    );
  }

  /// Tests connectivity of the active provider.
  Future<AIError?> testConnection() async {
    if (!_primary.isConfigured) {
      return AINotConfiguredError(
        'Primary provider ${_primary.displayName} is not configured',
        _primary.name,
      );
    }
    return _primary.testConnection();
  }

  /// Executes [primaryOp] with retries; if it fails with a non-auth error and a fallback exists,
  /// runs [fallbackOp] with retries.
  Future<T> _executeWithFallback<T>({
    required String operationName,
    required AITask task,
    required Future<T> Function(AIProvider provider) primaryOp,
    required Future<T> Function(AIProvider provider) fallbackOp,
  }) async {
    if (!_primary.isConfigured) {
      if (_fallback != null && _fallback.isConfigured) {
        return _withRetry(
          () => fallbackOp(_fallback),
          task: task,
          providerName: _fallback.name,
        );
      }
      throw AINotConfiguredError(
        'AI provider ${_primary.displayName} is not configured',
        _primary.name,
      );
    }

    try {
      return await _withRetry(
        () => primaryOp(_primary),
        task: task,
        providerName: _primary.name,
      );
    } on AIError catch (error) {
      // Do not fallback on auth failure (user needs to fix key), or if no fallback exists
      if (error is AIAuthenticationError || _fallback == null || !_fallback.isConfigured) {
        rethrow;
      }

      // Try fallback for rate limits, server errors, timeouts, or unsupported operations
      return _withRetry(
        () => fallbackOp(_fallback),
        task: task,
        providerName: _fallback.name,
      );
    }
  }

  /// Executes [operation] with exponential backoff and jittered retry.
  Future<T> _withRetry<T>(
    Future<T> Function() operation, {
    required AITask task,
    required String providerName,
  }) async {
    int attempt = 0;
    final timeout = AIConfig.timeoutFor(task);

    while (true) {
      try {
        return await operation().timeout(
          timeout,
          onTimeout: () => throw AITimeoutError(
            'Request to $providerName timed out after ${timeout.inSeconds}s',
            provider: providerName,
            duration: timeout,
          ),
        );
      } on AIError catch (e) {
        if (!_isTransient(e) || attempt >= _retryPolicy.maxRetries) {
          rethrow;
        }

        final serverDelay = e is AIRateLimitError ? e.retryAfter : null;
        final delay = _retryPolicy.calculateDelay(attempt, serverDelay);
        attempt++;
        await Future<void>.delayed(delay);
      } on TimeoutException {
        if (attempt >= _retryPolicy.maxRetries) {
          throw AITimeoutError(
            'Request to $providerName timed out after ${timeout.inSeconds}s',
            provider: providerName,
            duration: timeout,
          );
        }
        final delay = _retryPolicy.calculateDelay(attempt);
        attempt++;
        await Future<void>.delayed(delay);
      } catch (other) {
        // Wrap any unexpected low-level network errors as transient provider errors
        if (attempt >= _retryPolicy.maxRetries) {
          throw AIProviderError(
            'Operation failed on $providerName: $other',
            provider: providerName,
          );
        }
        final delay = _retryPolicy.calculateDelay(attempt);
        attempt++;
        await Future<void>.delayed(delay);
      }
    }
  }

  /// Determines if an AI error is transient and safe to retry.
  bool _isTransient(AIError error) {
    return switch (error) {
      AIRateLimitError() => true,
      AITimeoutError() => true,
      AIProviderError(:final statusCode) => statusCode == null ||
          statusCode == 408 ||
          statusCode == 429 ||
          (statusCode >= 500 && statusCode < 600),
      AINotConfiguredError() => false,
      AIAuthenticationError() => false,
      AIUnsupportedError() => false,
      AIValidationError() => false,
      AIContentFilterError() => false,
    };
  }

  /// Disposes providers managed by this service.
  void dispose() {
    _primary.dispose();
    _fallback?.dispose();
  }
}
