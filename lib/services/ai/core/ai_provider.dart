import 'ai_errors.dart';
import 'ai_types.dart';

/// Abstract contract for all interchangeable AI model providers.
abstract interface class AIProvider {
  /// Machine identifier (e.g. 'openai', 'gemini', 'claude', 'groq', 'mock').
  String get name;

  /// Human-readable name for UI display.
  String get displayName;

  /// Whether the provider has required credentials / configuration.
  bool get isConfigured;

  /// Declared feature capabilities.
  Set<AICapability> get capabilities;

  /// Available model names for this provider.
  List<String> get availableModels;

  /// Generates plain text completion or conversation turn.
  Future<AIGenerateResponse> generateText(AIGenerateRequest request);

  /// Generates structured JSON adhering to prompt schema hints.
  Future<Map<String, dynamic>> generateJSON(AIJsonRequest request);

  /// Computes a vector embedding for text.
  Future<AIEmbedResponse> embed(AIEmbedRequest request);

  /// Tests connectivity and authentication. Returns null on success, or an AIError on failure.
  Future<AIError?> testConnection();

  /// Clean up network clients and persistent resources.
  void dispose();
}
