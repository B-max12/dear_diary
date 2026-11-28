import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/ai/core/ai_errors.dart';
import '../../services/ai/core/ai_provider.dart';
import '../../services/ai/core/ai_service.dart';
import '../../services/ai/core/ai_settings_store.dart';
import '../../services/ai/core/ai_types.dart';
import '../../services/ai/providers/mock_provider.dart';
import '../../services/ai/providers/provider_factory.dart';

/// Secure storage for AI keys and configuration.
final Provider<AISettingsStore> aiSettingsStoreProvider =
    Provider<AISettingsStore>((ref) => AISettingsStore());

/// The active AI provider name selected by user ('mock', 'openai', 'gemini', 'nvidia', 'groq', 'claude', etc.).
final FutureProvider<String> activeAIProviderNameProvider =
    FutureProvider<String>((ref) async {
  final store = ref.watch(aiSettingsStoreProvider);
  return store.getActiveProvider();
});

/// Primary provider used for text generation, chat, and summarization.
final FutureProvider<AIProvider> primaryAIProviderProvider =
    FutureProvider<AIProvider>((ref) async {
  final store = ref.watch(aiSettingsStoreProvider);
  final providerName = await ref.watch(activeAIProviderNameProvider.future);

  if (providerName == 'none') {
    return const _UnconfiguredProvider();
  }

  return AIProviderFactory.create(providerName, store);
});

/// Dedicated provider used for vector embeddings.
/// If primary provider supports embeddings, it will be used;
/// otherwise searches for a configured embedding provider (NVIDIA, OpenAI, Gemini, or Mock).
final FutureProvider<AIProvider> embeddingAIProviderProvider =
    FutureProvider<AIProvider>((ref) async {
  final store = ref.watch(aiSettingsStoreProvider);
  final primary = await ref.watch(primaryAIProviderProvider.future);

  if (primary.isConfigured && primary.capabilities.contains(AICapability.embedding)) {
    return primary;
  }

  // Look for any configured embedding provider
  for (final candidate in AIProviderFactory.embeddingProviders) {
    if (candidate == 'mock') continue;
    if (await store.hasApiKey(candidate)) {
      final p = await AIProviderFactory.create(candidate, store);
      if (p.isConfigured) return p;
    }
  }

  // If mock or fallback is selected
  final activeName = await store.getActiveProvider();
  if (activeName == 'mock') {
    return MockProvider();
  }

  return const _UnconfiguredProvider();
});

/// The core AI orchestrator service combining primary provider, fallback, and retry policy.
final FutureProvider<AIService> aiServiceProvider =
    FutureProvider<AIService>((ref) async {
  final primary = await ref.watch(primaryAIProviderProvider.future);
  final embedding = await ref.watch(embeddingAIProviderProvider.future);

  final fallback = (embedding != primary && embedding.isConfigured) ? embedding : null;

  return AIService(
    primary: primary,
    fallback: fallback,
  );
});

/// Connection status enum for UI display.
enum AIConnectionStatus {
  notConfigured,
  testing,
  connected,
  error,
}

/// Helper function to test active AI connection.
Future<AIConnectionStatus> testAIConnection(AIService service) async {
  if (!service.primaryProvider.isConfigured) {
    return AIConnectionStatus.notConfigured;
  }
  final error = await service.testConnection();
  if (error == null) return AIConnectionStatus.connected;
  return AIConnectionStatus.error;
}

class _UnconfiguredProvider implements AIProvider {
  const _UnconfiguredProvider();

  @override
  String get name => 'none';

  @override
  String get displayName => 'None';

  @override
  bool get isConfigured => false;

  @override
  Set<AICapability> get capabilities => const {};

  @override
  List<String> get availableModels => const [];

  @override
  Future<AIGenerateResponse> generateText(AIGenerateRequest request) async {
    throw const AINotConfiguredError('No AI provider selected. Configure in Settings → AI.');
  }

  @override
  Future<Map<String, dynamic>> generateJSON(AIJsonRequest request) async {
    throw const AINotConfiguredError('No AI provider selected. Configure in Settings → AI.');
  }

  @override
  Future<AIEmbedResponse> embed(AIEmbedRequest request) async {
    throw const AINotConfiguredError('No AI provider selected. Configure in Settings → AI.');
  }

  @override
  Future<AIError?> testConnection() async {
    return const AINotConfiguredError('No AI provider selected. Configure in Settings → AI.');
  }

  @override
  void dispose() {}
}