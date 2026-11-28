import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/diary_entry.dart';
import '../../domain/entities/diary_search_query.dart';
import '../../domain/entities/semantic_search.dart';
import 'diary_providers.dart';
import 'diary_screen_providers.dart';
import 'embedding_providers.dart';

/// The current diary search query (term + filters). Kept alive for the
/// app session — the last search is remembered between visits.
final searchQueryProvider =
    NotifierProvider<SearchQueryController, DiarySearchQuery>(
        SearchQueryController.new);

class SearchQueryController extends Notifier<DiarySearchQuery> {
  @override
  DiarySearchQuery build() => const DiarySearchQuery();

  void setTerm(String term) => state = state.withValues(term: term);

  void clearTerm() => state = state.withValues(term: '');

  void setCategory(String? categoryId) =>
      state = state.withValues(categoryId: categoryId);

  void setMood(String? moodId) => state = state.withValues(moodId: moodId);

  void setDateFrom(DateTime? date) =>
      state = state.withValues(dateFrom: date);

  void setDateTo(DateTime? date) => state = state.withValues(dateTo: date);

  void setHasPhoto(bool? value) => state = state.withValues(hasPhoto: value);

  void setHasAudio(bool? value) => state = state.withValues(hasAudio: value);

  /// Clears every filter, keeps the search term.
  void clearFilters() => state = DiarySearchQuery(term: state.term);
}

/// Number of active filters (the "Filters · n" badge).
final Provider<int> activeFilterCountProvider = Provider<int>((ref) {
  final q = ref.watch(searchQueryProvider);
  var count = 0;
  if (q.categoryId != null) count++;
  if (q.moodId != null) count++;
  if (q.dateFrom != null) count++;
  if (q.dateTo != null) count++;
  if (q.hasPhoto != null) count++;
  if (q.hasAudio != null) count++;
  return count;
});

/// Search results, debounced ~250 ms so queries run when typing pauses
/// instead of on every keystroke (spec §103 performance).
final searchResultsProvider =
    FutureProvider.autoDispose<List<DiaryEntry>>((ref) async {
  final query = ref.watch(searchQueryProvider);
  final repository = ref.watch(diaryRepositoryProvider);

  // Diary-change signal: when entries are created/edited/deleted while
  // the search is open, results re-run (the stream's data is unused).
  ref.watch(allEntriesProvider);

  if (query.isEmpty) return const [];

  // Debounce window: each keystroke rebuilds this provider BEFORE the
  // delay elapses, discarding the pending search.
  await Future<void>.delayed(const Duration(milliseconds: 250));
  return repository.search(query);
});

/// Whether semantic (AI-powered) search is enabled in the UI.
final semanticSearchEnabledProvider =
    NotifierProvider.autoDispose<SemanticSearchEnabledController, bool>(
        SemanticSearchEnabledController.new);

class SemanticSearchEnabledController extends Notifier<bool> {
  @override
  bool build() => false;

  void setEnabled(bool value) => state = value;
}

/// Semantic search results (parallel to keyword results).
final semanticResultsProvider =
    FutureProvider.autoDispose<List<SemanticSearchResult>>((ref) async {
  if (!ref.watch(semanticSearchEnabledProvider)) return const [];

  final query = ref.watch(searchQueryProvider);
  if (!query.hasTerm) return const [];

  final embeddingServiceAsync = ref.watch(embeddingServiceProvider);
  final embeddingService = embeddingServiceAsync.value;
  if (embeddingService == null || !embeddingService.isReady) return const [];

  return embeddingService.semanticSearch(query.term);
});
