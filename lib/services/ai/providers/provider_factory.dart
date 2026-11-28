import 'package:http/http.dart' as http;
import '../core/ai_errors.dart';
import '../core/ai_provider.dart';
import '../core/ai_settings_store.dart';
import '../core/ai_types.dart';
import 'claude_provider.dart';
import 'gemini_provider.dart';
import 'mock_provider.dart';
import 'openai_compatible_provider.dart';
import 'openai_provider.dart';

/// Factory for instantiating and inspecting AI provider adapters.
abstract final class AIProviderFactory {
  /// All known chat / general text generation providers.
  static const List<String> chatProviders = [
    'nvidia',
    'openai',
    'gemini',
    'claude',
    'groq',
    'openrouter',
    'mock',
  ];

  /// Providers that natively support vector embedding generation.
  static const List<String> embeddingProviders = [
    'nvidia',
    'openai',
    'gemini',
    'mock',
  ];

  /// Human-friendly display names for providers.
  static const Map<String, String> providerDisplayNames = {
    'nvidia': 'NVIDIA NIM (Free Llama 3.3)',
    'openai': 'OpenAI (GPT-4o / mini)',
    'gemini': 'Google Gemini (Flash / Pro)',
    'claude': 'Anthropic Claude (Sonnet / Haiku)',
    'groq': 'Groq (Ultra-fast Llama 3)',
    'openrouter': 'OpenRouter (Multi-model)',
    'mock': 'Offline Mock (Local Testing)',
  };

  /// Returns user-facing display name for a provider identifier.
  static String displayNameFor(String providerId) {
    return providerDisplayNames[providerId] ?? providerId;
  }

  /// Instantiates an [AIProvider] by [name], reading stored credentials from [store].
  static Future<AIProvider> create(
    String name,
    AISettingsStore store, {
    http.Client? httpClient,
  }) async {
    final key = await store.getApiKey(name);
    final baseUrl = await store.getBaseUrl(name);
    final model = await store.getModel(name);

    switch (name.toLowerCase()) {
      case 'mock':
        return MockProvider();

      case 'openai':
        if (key == null || key.isEmpty) {
          return _UnconfiguredProvider(name: 'openai', displayName: 'OpenAI');
        }
        return OpenAIProvider(
          apiKey: key,
          modelOverride: model,
          baseUrlOverride: baseUrl,
          httpClient: httpClient,
        );

      case 'gemini':
        if (key == null || key.isEmpty) {
          return _UnconfiguredProvider(name: 'gemini', displayName: 'Google Gemini');
        }
        return GeminiProvider(
          apiKey: key,
          modelOverride: model,
          baseUrlOverride: baseUrl,
          httpClient: httpClient,
        );

      case 'claude':
        if (key == null || key.isEmpty) {
          return _UnconfiguredProvider(name: 'claude', displayName: 'Anthropic Claude');
        }
        return ClaudeProvider(
          apiKey: key,
          modelOverride: model,
          baseUrlOverride: baseUrl,
          httpClient: httpClient,
        );

      case 'groq':
        if (key == null || key.isEmpty) {
          return _UnconfiguredProvider(name: 'groq', displayName: 'Groq');
        }
        return OpenAICompatibleProvider.groq(
          apiKey: key,
          baseUrl: baseUrl,
          model: model,
          client: httpClient,
        );

      case 'nvidia':
        if (key == null || key.isEmpty) {
          return _UnconfiguredProvider(name: 'nvidia', displayName: 'NVIDIA NIM');
        }
        return OpenAICompatibleProvider.nvidia(
          apiKey: key,
          baseUrl: baseUrl,
          model: model,
          client: httpClient,
        );

      case 'openrouter':
        if (key == null || key.isEmpty) {
          return _UnconfiguredProvider(name: 'openrouter', displayName: 'OpenRouter');
        }
        return OpenAICompatibleProvider.openRouter(
          apiKey: key,
          baseUrl: baseUrl,
          model: model,
          client: httpClient,
        );

      default:
        // Generic OpenAI-compatible custom endpoint
        if (key == null || key.isEmpty) {
          return _UnconfiguredProvider(name: name, displayName: name);
        }
        return OpenAICompatibleProvider(
          apiKey: key,
          providerId: name,
          providerDisplayName: displayNameFor(name),
          defaultBaseUrl: baseUrl ?? 'https://api.openai.com/v1',
          supportedModels: model != null ? [model] : const ['default'],
          supportsEmbeddings: false,
          modelOverride: model,
          baseUrlOverride: baseUrl,
          httpClient: httpClient,
        );
    }
  }

  /// Automatically resolves the active provider: checks saved active provider first;
  /// if not configured, searches registered providers for one with an existing key,
  /// otherwise defaults to 'mock'.
  static Future<String> resolveActiveProviderName(AISettingsStore store) async {
    final active = await store.getActiveProvider();
    if (active == 'mock') return 'mock';

    if (await store.hasApiKey(active)) {
      return active;
    }

    // Search for first provider with a configured key
    for (final candidate in chatProviders) {
      if (candidate == 'mock') continue;
      if (await store.hasApiKey(candidate)) {
        await store.setActiveProvider(candidate);
        return candidate;
      }
    }

    return 'mock';
  }
}

/// Placeholder provider returned when requested provider is missing credentials.
class _UnconfiguredProvider implements AIProvider {
  const _UnconfiguredProvider({
    required this.name,
    required this.displayName,
  });

  @override
  final String name;

  @override
  final String displayName;

  @override
  bool get isConfigured => false;

  @override
  Set<AICapability> get capabilities => const {};

  @override
  List<String> get availableModels => const [];

  @override
  Future<AIGenerateResponse> generateText(AIGenerateRequest request) {
    throw AINotConfiguredError('Provider $displayName has no API key configured', name);
  }

  @override
  Future<Map<String, dynamic>> generateJSON(AIJsonRequest request) {
    throw AINotConfiguredError('Provider $displayName has no API key configured', name);
  }

  @override
  Future<AIEmbedResponse> embed(AIEmbedRequest request) {
    throw AINotConfiguredError('Provider $displayName has no API key configured', name);
  }

  @override
  Future<AIError?> testConnection() async {
    return AINotConfiguredError('Provider $displayName has no API key configured', name);
  }

  @override
  void dispose() {}
}
