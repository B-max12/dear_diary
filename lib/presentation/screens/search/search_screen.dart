import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/route_names.dart';
import '../../../core/utils/date_format.dart';
import '../../../domain/entities/category.dart';
import '../../../domain/entities/mood.dart';
import '../../../domain/entities/semantic_search.dart';
import '../../providers/diary_screen_providers.dart';
import '../../providers/embedding_providers.dart';
import '../../providers/lookup_providers.dart';
import '../../providers/search_providers.dart';
import '../../widgets/app_error.dart';
import '../../widgets/app_loading.dart';
import '../../widgets/calendar_day_cell.dart' show moodById;
import '../../widgets/empty_state.dart';
import '../../widgets/search_filter_sheet.dart';
import '../../widgets/search_result_tile.dart';

/// Diary search (spec §65, §66): keyword + filters, relevant previews,
/// tap-to-open. Fully offline — everything runs on the local database.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  late final TextEditingController _textController;

  @override
  void initState() {
    super.initState();
    // The last search is remembered for the session (assumption 7).
    _textController =
        TextEditingController(text: ref.read(searchQueryProvider).term);
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  void _openFilters() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => const SearchFilterSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Ensures default categories/moods exist for the filter dropdowns.
    ref.watch(lookupSeedingProvider);

    final theme = Theme.of(context);
    final query = ref.watch(searchQueryProvider);
    final results = ref.watch(searchResultsProvider);

    // Including soft-deleted items — resolution only (Task 07).
    final displayCategories =
        ref.watch(displayCategoriesProvider).value ?? const <Category>[];
    final displayMoods =
        ref.watch(displayMoodsProvider).value ?? const <Mood>[];

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: const Text('Search'),
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
              child: TextField(
                controller: _textController,
                autofocus: true,
                textInputAction: TextInputAction.search,
                onChanged: (value) =>
                    ref.read(searchQueryProvider.notifier).setTerm(value),
                decoration: InputDecoration(
                  hintText: 'Search diary…',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: query.hasTerm
                      ? IconButton(
                          icon: const Icon(Icons.close),
                          tooltip: 'Clear search',
                          onPressed: () {
                            _textController.clear();
                            ref
                                .read(searchQueryProvider.notifier)
                                .clearTerm();
                          },
                        )
                      : null,
                ),
              ),
            ),
            _FiltersBar(onOpenFilters: _openFilters),
            const Divider(height: 1),
            Expanded(
              child: results.when(
                loading: () => const AppLoading(),
                error: (_, __) => AppError(
                  message: "Couldn't search your diary.",
                  onRetry: () => ref.invalidate(searchResultsProvider),
                ),
                data: (list) {
                  final semanticAsync = ref.watch(semanticResultsProvider);
                  final semanticResults =
                      semanticAsync.value ?? const <SemanticSearchResult>[];
                  final keywordIds = list.map((e) => e.id).toSet();
                  final semanticOnly = semanticResults
                      .where((s) => !keywordIds.contains(s.entryId))
                      .toList();

                  if (query.isEmpty) {
                    return const EmptyState(
                      icon: Icons.search,
                      message:
                          'Search your memories.\nFind any word, mood, or moment.',
                    );
                  }
                  if (list.isEmpty && semanticOnly.isEmpty) {
                    // Spec §98 — exact copy.
                    return const EmptyState(
                      icon: Icons.manage_search_outlined,
                      message:
                          'No memories found.\nTry another word, date or category.',
                    );
                  }
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                    children: [
                      for (final entry in list)
                        SearchResultTile(
                          entry: entry,
                          term: query.term,
                          category:
                              _categoryOf(displayCategories, entry.categoryId),
                          mood: moodById(displayMoods, entry.moodId),
                          onTap: () =>
                              context.push(RouteNames.diaryEntryPath(entry.id)),
                        ),
                      if (semanticOnly.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Icon(Icons.auto_awesome_outlined,
                                size: 16, color: theme.colorScheme.primary),
                            const SizedBox(width: 8),
                            Text('Semantic Matches',
                                style: theme.textTheme.titleSmall),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text('Found by meaning, not keywords',
                            style: theme.textTheme.labelSmall),
                        const SizedBox(height: 8),
                        for (final result in semanticOnly)
                          _SemanticResultTile(
                            result: result,
                            onTap: () => context.push(
                                RouteNames.diaryEntryPath(result.entryId)),
                          ),
                      ],
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Horizontal bar: Filters button (with badge) + removable chips for
/// every active filter.
class _FiltersBar extends ConsumerWidget {
  const _FiltersBar({required this.onOpenFilters});

  final VoidCallback onOpenFilters;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final query = ref.watch(searchQueryProvider);
    final notifier = ref.read(searchQueryProvider.notifier);
    final activeCount = ref.watch(activeFilterCountProvider);
    final categories = ref
            .watch(displayCategoriesProvider)
            .value ??
        const <Category>[];
    final moods =
        ref.watch(displayMoodsProvider).value ?? const <Mood>[];

    final chips = <Widget>[
      ActionChip(
        avatar: Icon(Icons.tune, size: 16, color: theme.colorScheme.primary),
        label: Text(activeCount > 0 ? 'Filters · $activeCount' : 'Filters'),
        onPressed: onOpenFilters,
      ),
      const SizedBox(width: 8),
    ];

    final embeddingServiceAsync = ref.watch(embeddingServiceProvider);
    final aiReady = embeddingServiceAsync.value?.isReady ?? false;
    if (aiReady) {
      final semanticEnabled = ref.watch(semanticSearchEnabledProvider);
      chips.add(FilterChip(
        avatar: Icon(
          Icons.auto_awesome_outlined,
          size: 14,
          color: theme.colorScheme.primary,
        ),
        label: const Text('Semantic'),
        selected: semanticEnabled,
        onSelected: (value) =>
            ref.read(semanticSearchEnabledProvider.notifier).setEnabled(value),
      ));
      chips.add(const SizedBox(width: 8));
    }

    void addChip(String label, VoidCallback onDeleted) {
      chips.add(InputChip(label: Text(label), onDeleted: onDeleted));
      chips.add(const SizedBox(width: 8));
    }

    if (query.categoryId != null) {
      addChip(
        _categoryName(categories, query.categoryId!),
        () => notifier.setCategory(null),
      );
    }
    if (query.moodId != null) {
      final mood = moodById(moods, query.moodId);
      addChip(
        mood == null ? 'Mood' : '${mood.icon} ${mood.name}',
        () => notifier.setMood(null),
      );
    }
    if (query.dateFrom != null) {
      addChip('From ${DiaryDateFormat.shortDate(query.dateFrom!)}',
          () => notifier.setDateFrom(null));
    }
    if (query.dateTo != null) {
      addChip('To ${DiaryDateFormat.shortDate(query.dateTo!)}',
          () => notifier.setDateTo(null));
    }
    if (query.hasPhoto != null) {
      addChip(query.hasPhoto! ? 'Has Photo' : 'No Photo',
          () => notifier.setHasPhoto(null));
    }
    if (query.hasAudio != null) {
      addChip(query.hasAudio! ? 'Has Audio' : 'No Audio',
          () => notifier.setHasAudio(null));
    }

    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
        children: chips,
      ),
    );
  }
}

String _categoryName(List<Category> categories, String id) {
  for (final category in categories) {
    if (category.id == id) return category.name;
  }
  return 'Category';
}

Category? _categoryOf(List<Category> categories, String? id) {
  if (id == null) return null;
  for (final category in categories) {
    if (category.id == id) return category;
  }
  return null;
}

/// A semantic search result tile: matched chunk preview + relevance %.
class _SemanticResultTile extends StatelessWidget {
  const _SemanticResultTile({required this.result, this.onTap});

  final SemanticSearchResult result;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final score = (result.score * 100).round();

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 8),
      color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: theme.dividerColor),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(Icons.auto_awesome_outlined,
                  size: 16, color: theme.colorScheme.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  result.matchedChunk,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(fontStyle: FontStyle.italic),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Text('$score%', style: theme.textTheme.labelSmall),
            ],
          ),
        ),
      ),
    );
  }
}
