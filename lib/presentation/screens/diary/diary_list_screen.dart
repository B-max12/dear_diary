import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/route_names.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/utils/date_iso.dart';
import '../../../domain/entities/category.dart';
import '../../../domain/entities/diary_entry.dart';
import '../../../domain/entities/mood.dart';
import '../../providers/diary_providers.dart';
import '../../providers/diary_screen_providers.dart';
import '../../providers/lookup_providers.dart';
import '../../widgets/app_error.dart';
import '../../widgets/app_loading.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/entry_card.dart';

/// The full diary, grouped by date (spec §11: multiple entries per day).
class DiaryListScreen extends ConsumerStatefulWidget {
  const DiaryListScreen({super.key});

  @override
  ConsumerState<DiaryListScreen> createState() => _DiaryListScreenState();
}

class _DiaryListScreenState extends ConsumerState<DiaryListScreen> {
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(lookupSeedingProvider);

    final theme = Theme.of(context);
    final entries = ref.watch(allEntriesProvider);
    // Including soft-deleted items — resolution only (Task 07).
    final categories =
        ref.watch(displayCategoriesProvider).value ?? const <Category>[];
    final moods =
        ref.watch(displayMoodsProvider).value ?? const <Mood>[];

    final list = entries.value;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Diary'),
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            tooltip: 'Search diary',
            onPressed: () => context.push(RouteNames.search),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push(RouteNames.diaryNew),
        icon: const Icon(Icons.edit_outlined),
        label: const Text('Write'),
      ),
      body: SafeArea(
        child: () {
          if (list == null && entries.isLoading) {
            return const AppLoading();
          }
          if (list == null && entries.hasError) {
            return AppError(
              message: "Couldn't load your diary.",
              onRetry: () => ref.invalidate(allEntriesProvider),
            );
          }
          final safeList = list ?? const <DiaryEntry>[];
          if (safeList.isEmpty) {
            return EmptyState(
              icon: Icons.menu_book_outlined,
              message:
                  'Your diary is empty.\nEvery great story starts with one page.',
              actionLabel: 'Write Your First Entry',
              onAction: () => context.push(RouteNames.diaryNew),
            );
          }
          final items = _buildItems(safeList);
          return ListView.builder(
            key: const PageStorageKey<String>('diary_list_scroll'),
            controller: _scrollController,
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
            itemCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];
              if (item is _DateHeader) {
                return Padding(
                  padding: const EdgeInsets.only(top: 20, bottom: 8),
                  child: Text(
                    DiaryDateFormat.longDate(item.date),
                    style: theme.textTheme.titleSmall,
                  ),
                );
              }
              final entry = item as DiaryEntry;
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: EntryCard(
                  key: ValueKey(entry.id),
                  entry: entry,
                  category: _categoryOf(categories, entry.categoryId),
                  mood: _moodOf(moods, entry.moodId),
                  onTap: () =>
                      context.push(RouteNames.diaryEntryPath(entry.id)),
                  onLongPress: () => _confirmDelete(context, ref, entry),
                ),
              );
            },
          );
        }(),
      ),
    );
  }

  /// Flattens entries into [header, entry, entry, header, …].
  /// Entries arrive sorted date desc / created desc from the repository.
  List<Object> _buildItems(List<DiaryEntry> entries) {
    final items = <Object>[];
    var lastKey = '';
    for (final entry in entries) {
      final key = DateIso.format(entry.entryDate);
      if (key != lastKey) {
        items.add(_DateHeader(entry.entryDate));
        lastKey = key;
      }
      items.add(entry);
    }
    return items;
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    DiaryEntry entry,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete this entry?'),
        content: const Text('This entry will be removed from your diary.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(diaryRepositoryProvider).delete(entry.id);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not delete the entry.')),
        );
      }
    }
  }
}

class _DateHeader {
  const _DateHeader(this.date);

  final DateTime date;
}

Category? _categoryOf(List<Category> categories, String? id) {
  if (id == null) return null;
  for (final category in categories) {
    if (category.id == id) return category;
  }
  return null;
}

Mood? _moodOf(List<Mood> moods, String? id) {
  if (id == null) return null;
  for (final mood in moods) {
    if (mood.id == id) return mood;
  }
  return null;
}
