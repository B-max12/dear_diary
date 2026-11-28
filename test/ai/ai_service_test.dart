import 'package:flutter_test/flutter_test.dart';
import 'package:dear_diary/services/ai/core/ai_config.dart';
import 'package:dear_diary/services/ai/core/ai_errors.dart';
import 'package:dear_diary/services/ai/core/ai_provider.dart';
import 'package:dear_diary/services/ai/core/ai_service.dart';
import 'package:dear_diary/services/ai/core/ai_types.dart';
import 'package:dear_diary/services/ai/providers/mock_provider.dart';

class FailingProvider implements AIProvider {
  FailingProvider({required this.errorToThrow});

  final AIError errorToThrow;
  int callCount = 0;

  @override
  String get name => 'failing';
  @override
  String get displayName => 'Failing Provider';
  @override
  bool get isConfigured => true;
  @override
  Set<AICapability> get capabilities => {AICapability.textGeneration};
  @override
  List<String> get availableModels => ['fail-1'];

  @override
  Future<AIGenerateResponse> generateText(AIGenerateRequest request) async {
    callCount++;
    throw errorToThrow;
  }

  @override
  Future<Map<String, dynamic>> generateJSON(AIJsonRequest request) async {
    callCount++;
    throw errorToThrow;
  }

  @override
  Future<AIEmbedResponse> embed(AIEmbedRequest request) async {
    callCount++;
    throw errorToThrow;
  }

  @override
  Future<AIError?> testConnection() async => errorToThrow;

  @override
  void dispose() {}
}

void main() {
  group('AIService Orchestrator Tests', () {
    test('successful execution with primary provider', () async {
      final mock = MockProvider();
      final service = AIService(primary: mock);

      final res = await service.generateText(const AIGenerateRequest(
        prompt: 'Hello AI',
        task: AITask.reasoning,
      ));

      expect(res.text, isNotEmpty);
      expect(mock.recordedGenerateRequests.length, equals(1));
    });

    test('falls back to fallback provider on transient error', () async {
      final failing = FailingProvider(
        errorToThrow: const AIRateLimitError('Rate limit exceeded', provider: 'failing'),
      );
      final fallback = MockProvider();

      final service = AIService(
        primary: failing,
        fallback: fallback,
        retryPolicy: const RetryPolicy(maxRetries: 1, baseDelay: Duration(milliseconds: 10)),
      );

      final res = await service.generateText(const AIGenerateRequest(
        prompt: 'Try fallback',
        task: AITask.reasoning,
      ));

      expect(res.text, isNotEmpty);
      expect(fallback.recordedGenerateRequests.length, equals(1));
    });

    test('does NOT fall back on fatal authentication error', () async {
      final failing = FailingProvider(
        errorToThrow: const AIAuthenticationError('Invalid API key', provider: 'failing'),
      );
      final fallback = MockProvider();

      final service = AIService(
        primary: failing,
        fallback: fallback,
        retryPolicy: const RetryPolicy(maxRetries: 1, baseDelay: Duration(milliseconds: 10)),
      );

      expect(
        () => service.generateText(const AIGenerateRequest(
          prompt: 'Auth fail',
          task: AITask.reasoning,
        )),
        throwsA(isA<AIAuthenticationError>()),
      );

      expect(fallback.recordedGenerateRequests.isEmpty, isTrue);
    });

    test('retry backoff calculation includes jitter', () {
      const policy = RetryPolicy(
        maxRetries: 3,
        baseDelay: Duration(seconds: 1),
        maxDelay: Duration(seconds: 10),
        jitterFactor: 0.25,
      );

      final delay0 = policy.calculateDelay(0);
      final delay1 = policy.calculateDelay(1);

      expect(delay0.inMilliseconds, greaterThanOrEqualTo(750));
      expect(delay0.inMilliseconds, lessThanOrEqualTo(1250));
      expect(delay1.inMilliseconds, greaterThan(delay0.inMilliseconds ~/ 2));
    });
  });
}
