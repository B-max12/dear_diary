import 'dart:convert';
import 'package:http/http.dart' as http;
import '../core/ai_errors.dart';
import '../core/ai_provider.dart';
import '../core/ai_sanitizer.dart';

/// Base helper for HTTP-based AI providers.
/// Enforces HTTPS, unifies error mapping, and handles client lifecycle.
abstract class BaseHttpProvider implements AIProvider {
  BaseHttpProvider({
    required this.apiKey,
    this.baseUrlOverride,
    http.Client? httpClient,
  }) : _client = httpClient ?? http.Client();

  final String apiKey;
  final String? baseUrlOverride;
  final http.Client _client;

  http.Client get client => _client;

  @override
  bool get isConfigured => apiKey.trim().isNotEmpty;

  @override
  void dispose() {
    _client.close();
  }

  /// Ensures URL uses HTTPS unless connecting to local development server.
  void validateEndpoint(Uri uri) {
    final isLocal = uri.host == 'localhost' || uri.host == '127.0.0.1' || uri.host == '::1';
    if (!isLocal && uri.scheme != 'https') {
      throw AIProviderError(
        'Insecure HTTP connection rejected for $name. HTTPS is strictly required for remote AI endpoints.',
        provider: name,
      );
    }
  }

  /// Maps HTTP error status codes and error payloads to normalized [AIError] instances.
  AIError mapHttpError(http.Response response) {
    final status = response.statusCode;
    final body = response.body;

    String detail = body;
    try {
      final parsed = jsonDecode(body);
      if (parsed is Map) {
        if (parsed['error'] is Map && parsed['error']['message'] != null) {
          detail = parsed['error']['message'].toString();
        } else if (parsed['message'] != null) {
          detail = parsed['message'].toString();
        }
      }
    } catch (_) {
      // Use raw body string
    }

    if (status == 401 || status == 403) {
      return AIAuthenticationError(
        'Authentication failed for $displayName ($status): $detail',
        provider: name,
        statusCode: status,
      );
    }

    if (status == 429) {
      Duration? retryAfter;
      final header = response.headers['retry-after'];
      if (header != null) {
        final seconds = int.tryParse(header);
        if (seconds != null) {
          retryAfter = Duration(seconds: seconds);
        }
      }
      return AIRateLimitError(
        'Rate limit exceeded for $displayName: $detail',
        provider: name,
        retryAfter: retryAfter,
      );
    }

    final lower = detail.toLowerCase();
    if (lower.contains('safety') ||
        lower.contains('content filter') ||
        lower.contains('blocked') ||
        lower.contains('violates')) {
      return AIContentFilterError(
        'Request was flagged by $displayName safety filter: $detail',
        provider: name,
        reason: detail,
      );
    }

    return AIProviderError(
      '$displayName returned HTTP $status: $detail',
      provider: name,
      statusCode: status,
      rawResponse: body,
    );
  }

  /// Parses JSON response body and strips Markdown code fences if needed.
  Map<String, dynamic> extractJsonObject(String raw) {
    final cleaned = AISanitizer.cleanJsonResponse(raw);
    try {
      final decoded = jsonDecode(cleaned);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
      if (decoded is Map) {
        return decoded.map((k, v) => MapEntry(k.toString(), v));
      }
      throw AIProviderError('Expected JSON object from $name but received ${decoded.runtimeType}', provider: name);
    } catch (e) {
      if (e is AIError) rethrow;
      throw AIProviderError('Failed to parse JSON from $name: $e\nRaw: $raw', provider: name);
    }
  }
}
