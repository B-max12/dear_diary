import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/local/datasources/embedding_local_data_source.dart';
import '../../services/ai/search/embedding_service.dart';
import '../../services/ai/search/hybrid_search.dart';
import 'ai_providers.dart';
import 'app_providers.dart';
import 'diary_providers.dart';

/// The embedding service — semantic search engine.
final FutureProvider<EmbeddingService> embeddingServiceProvider =
    FutureProvider<EmbeddingService>((ref) async {
  final sessionReader = ref.watch(sessionReaderProvider);
  final aiService = await ref.watch(aiServiceProvider.future);

  return EmbeddingService(
    aiService: aiService,
    local: EmbeddingLocalDataSource(ref.watch(appDatabaseProvider)),
    currentUserId: () => sessionReader.currentUserId,
  );
});

/// Hybrid search engine combining keyword and semantic search.
final FutureProvider<HybridSearch> hybridSearchProvider =
    FutureProvider<HybridSearch>((ref) async {
  final diaryRepo = ref.watch(diaryRepositoryProvider);
  final embeddingService = await ref.watch(embeddingServiceProvider.future);

  return HybridSearch(
    diaryRepository: diaryRepo,
    embeddingService: embeddingService,
  );
});