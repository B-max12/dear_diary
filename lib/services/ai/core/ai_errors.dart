import 'ai_types.dart';

/// Normalized error hierarchy for all AI operations.
/// Sealed so pattern matching can be exhaustive.
sealed class AIError implements Exception {
  const AIError(this.message, {this.provider});

  final String message;
  final String? provider;

  @override
  String toString() => '$runtimeType: $message${provider != null ? ' (provider: $provider)' : ''}';
}

/// Thrown when no AI provider is configured or no API key is available.
final class AINotConfiguredError extends AIError {
  const AINotConfiguredError([
    super.message = 'AI provider is not configured or missing API key',
    String? provider,
  ]) : super(provider: provider);
}

/// Thrown when authentication fails (HTTP 401, 403, invalid API key).
final class AIAuthenticationError extends AIError {
  const AIAuthenticationError(
    super.message, {
    super.provider,
    this.statusCode = 401,
  });

  final int statusCode;
}

/// Thrown when rate limits are exceeded (HTTP 429).
final class AIRateLimitError extends AIError {
  const AIRateLimitError(
    super.message, {
    super.provider,
    this.retryAfter,
  });

  /// Suggested duration to wait before retrying, if provided by the API.
  final Duration? retryAfter;
}

/// Thrown when an AI operation times out.
final class AITimeoutError extends AIError {
  const AITimeoutError(
    super.message, {
    super.provider,
    this.duration,
  });

  final Duration? duration;
}

/// Thrown when the provider returns a 5xx error or malformed response.
final class AIProviderError extends AIError {
  const AIProviderError(
    super.message, {
    super.provider,
    this.statusCode,
    this.rawResponse,
  });

  final int? statusCode;
  final String? rawResponse;
}

/// Thrown when the provider does not support a requested capability.
final class AIUnsupportedError extends AIError {
  const AIUnsupportedError(
    super.message, {
    super.provider,
    this.capability,
  });

  final AICapability? capability;
}

/// Thrown when structured JSON output fails schema or format validation.
final class AIValidationError extends AIError {
  const AIValidationError(
    super.message, {
    super.provider,
    this.schema,
    this.rawJson,
  });

  final String? schema;
  final dynamic rawJson;
}

/// Thrown when safety or content filters block the request or response.
final class AIContentFilterError extends AIError {
  const AIContentFilterError(
    super.message, {
    super.provider,
    this.reason,
  });

  final String? reason;
}
