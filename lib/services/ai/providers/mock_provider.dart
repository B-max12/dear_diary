import 'dart:math';
import '../core/ai_errors.dart';
import '../core/ai_provider.dart';
import '../core/ai_types.dart';

/// Fully functional, deterministic, offline mock provider for automated tests and dev mode.
/// Simulates realistic text, structured JSON, and dimensionally consistent 128-d vector embeddings.
class MockProvider implements AIProvider {
  MockProvider({
    this.simulatedError,
    this.simulatedLatency = Duration.zero,
    this.textResponseGenerator,
    this.jsonResponseGenerator,
  });

  /// When set, methods will throw this error instead of returning data.
  AIError? simulatedError;

  /// Artificial latency to simulate network calls.
  Duration simulatedLatency;

  /// Optional custom text generator override.
  String Function(AIGenerateRequest request)? textResponseGenerator;

  /// Optional custom JSON generator override.
  Map<String, dynamic> Function(AIJsonRequest request)? jsonResponseGenerator;

  // ── Call Recording (for test assertions) ─────────────────────────
  final List<AIGenerateRequest> recordedGenerateRequests = [];
  final List<AIJsonRequest> recordedJsonRequests = [];
  final List<AIEmbedRequest> recordedEmbedRequests = [];
  int testConnectionCallCount = 0;

  @override
  String get name => 'mock';

  @override
  String get displayName => 'Mock Provider (Offline)';

  @override
  bool get isConfigured => true;

  @override
  Set<AICapability> get capabilities => const {
        AICapability.textGeneration,
        AICapability.jsonGeneration,
        AICapability.embedding,
        AICapability.streaming,
      };

  @override
  List<String> get availableModels => const ['mock-v1', 'mock-fast'];

  @override
  Future<AIGenerateResponse> generateText(AIGenerateRequest request) async {
    recordedGenerateRequests.add(request);
    await _simulateDelay();
    _checkError();

    if (textResponseGenerator != null) {
      return AIGenerateResponse(
        text: textResponseGenerator!(request),
        model: 'mock-v1',
        provider: name,
        usage: const AIUsageStats(promptTokens: 10, completionTokens: 25, totalTokens: 35),
      );
    }

    final promptLower = request.prompt.toLowerCase();
    String text;
    if (promptLower.contains('summary') || promptLower.contains('summarize')) {
      text = 'Mock summary: The user had a reflective and productive period with notable focus on personal growth.';
    } else if (promptLower.contains('classify') || promptLower.contains('intent')) {
      text = 'search';
    } else {
      text = 'Mock response: Processed query successfully without external network dependencies.';
    }

    return AIGenerateResponse(
      text: text,
      model: 'mock-v1',
      provider: name,
      usage: const AIUsageStats(promptTokens: 15, completionTokens: 30, totalTokens: 45),
    );
  }

  @override
  Future<Map<String, dynamic>> generateJSON(AIJsonRequest request) async {
    recordedJsonRequests.add(request);
    await _simulateDelay();
    _checkError();

    if (jsonResponseGenerator != null) {
      return jsonResponseGenerator!(request);
    }

    final promptLower = request.prompt.toLowerCase();

    // Return realistic analysis JSON if prompted for analysis
    if (promptLower.contains('analysis') ||
        promptLower.contains('analy') ||
        promptLower.contains('period') ||
        promptLower.contains('recurring')) {
      return {
        'summary': 'A consistent, thoughtful period marked by steady emotional stability and clear self-reflection.',
        'importantMemories': ['A memorable family walk in the park', 'Completed major project milestone'],
        'recurringTopics': ['Work', 'Health', 'Coding', 'Mindfulness'],
        'goalsMentioned': ['Read 1 book per week', 'Exercise regularly'],
        'writingPatterns': 'Frequent evening reflections with consistent introspective language.',
        'moodObservations': 'Predominantly calm with occasional spikes of gratitude and creative excitement.',
        'highlights': ['Great feeling of achievement on Tuesday', 'Quiet peaceful morning Sunday'],
        'unfinishedThoughts': ['Need to reconsider project structure'],
        'questionsToThinkAbout': ['How can I sustain this level of energy next week?'],
      };
    }

    // Return realistic intent JSON if prompted for intent
    if (promptLower.contains('intent') ||
        promptLower.contains('classify') ||
        request.task == AITask.classification) {
      String intent = 'search';
      if (promptLower.contains('delete') || promptLower.contains('trash')) {
        intent = 'delete';
      } else if (promptLower.contains('edit') ||
          promptLower.contains('change') ||
          promptLower.contains('update') ||
          promptLower.contains('title')) {
        intent = 'update';
      } else if (promptLower.contains('stat') ||
          promptLower.contains('count') ||
          promptLower.contains('streak')) {
        intent = 'statistics';
      } else if (promptLower.contains('summar')) {
        intent = 'summarize';
      }

      return {
        'intent': intent,
        'confidence': 0.95,
        'topic': null,
        'date': null,
      };
    }

    // Default mock JSON
    return {
      'status': 'success',
      'mock': true,
      'message': 'Processed JSON request successfully',
    };
  }

  @override
  Future<AIEmbedResponse> embed(AIEmbedRequest request) async {
    recordedEmbedRequests.add(request);
    await _simulateDelay();
    _checkError();

    final vector = generateDeterministicEmbedding(request.text, dimensions: 128);

    return AIEmbedResponse(
      embedding: vector,
      model: 'mock-embed-128',
      provider: name,
      dimensions: 128,
    );
  }

  @override
  Future<AIError?> testConnection() async {
    testConnectionCallCount++;
    await _simulateDelay();
    return simulatedError;
  }

  @override
  void dispose() {
    // No-op for mock
  }

  /// Clears call history for test setup.
  void resetHistory() {
    recordedGenerateRequests.clear();
    recordedJsonRequests.clear();
    recordedEmbedRequests.clear();
    testConnectionCallCount = 0;
    simulatedError = null;
  }

  void _checkError() {
    if (simulatedError != null) {
      throw simulatedError!;
    }
  }

  Future<void> _simulateDelay() async {
    if (simulatedLatency > Duration.zero) {
      await Future<void>.delayed(simulatedLatency);
    }
  }

  /// Produces a deterministic, normalized 128-dimensional vector for [text].
  /// Texts with similar words will produce higher cosine similarity than unrelated texts.
  static List<double> generateDeterministicEmbedding(String text, {int dimensions = 128}) {
    final words = text.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    final vector = List<double>.filled(dimensions, 0.0);

    if (words.isEmpty) {
      vector[0] = 1.0;
      return vector;
    }

    for (int i = 0; i < words.length; i++) {
      final word = words[i];
      int seed = 0;
      for (int c = 0; c < word.length; c++) {
        seed = (seed * 31 + word.codeUnitAt(c)) & 0x7FFFFFFF;
      }

      for (int d = 0; d < dimensions; d++) {
        // Pseudo-random basis value per word + dimension
        final angle = ((seed ^ (d * 7919)) % 10000) / 10000.0 * 2 * pi;
        vector[d] += sin(angle);
      }
    }

    // Normalize vector to unit length (L2 norm)
    double sumSq = 0.0;
    for (int d = 0; d < dimensions; d++) {
      sumSq += vector[d] * vector[d];
    }
    final norm = sqrt(sumSq);
    if (norm > 0.0) {
      for (int d = 0; d < dimensions; d++) {
        vector[d] /= norm;
      }
    }

    return vector;
  }
}
