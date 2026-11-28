import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/routing/navigation_extensions.dart';
import '../../../core/routing/route_names.dart';
import '../../../core/utils/date_format.dart';
import '../../../domain/entities/resolved_reflection.dart';
import '../../providers/reflection_history_providers.dart';
import '../../widgets/app_error.dart';
import '../../widgets/app_loading.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/reflection_edit_sheet.dart';

/// Reflection History (spec §39): timeline of past reflections,
/// grouped by date (newest first), searchable, tap-to-edit.
class ReflectionHistoryScreen extends ConsumerStatefulWidget {
  const ReflectionHistoryScreen({super.key});

  @override
  ConsumerState<ReflectionHistoryScreen> createState() =>
      _ReflectionHistoryScreenState();
}

class _ReflectionHistoryScreenState
    extends ConsumerState<ReflectionHistoryScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchTerm = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final history = ref.watch(reflectionHistoryProvider);

    final filtered = history.value ?? const <ResolvedReflection>[];
    final visible = _searchTerm.trim().isEmpty
        ? filtered
        : filtered
            .where((item) =>
                item.searchText.contains(_searchTerm.trim().toLowerCase()))
            .toList();

    // Group by date.
    final groups = <DateTime, List<ResolvedReflection>>{};
    for (final item in visible) {
      final day = DateTime(item.date.year, item.date.month, item.date.day);
      groups.putIfAbsent(day, () => []).add(item);
    }
    final dates = groups.keys.toList()..sort((a, b) => b.compareTo(a));

    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(fallbackRoute: RouteNames.reflection),
        title: const Text('Reflection History'),
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
              child: TextField(
                controller: _searchController,
                onChanged: (value) => setState(() => _searchTerm = value),
                decoration: InputDecoration(
                  hintText: 'Search reflections…',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _searchTerm.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _searchTerm = '');
                          },
                        )
                      : null,
                ),
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: history.when(
                loading: () => const AppLoading(),
                error: (_, __) => AppError(
                  message: "Couldn't load your reflections.",
                  onRetry: () => ref.invalidate(reflectionHistoryProvider),
                ),
                data: (_) {
                  if (visible.isEmpty) {
                    if (_searchTerm.trim().isNotEmpty) {
                      return const EmptyState(
                        icon: Icons.manage_search_outlined,
                        message: 'No reflections found.\nTry another word.',
                      );
                    }
                    return const EmptyState(
                      icon: Icons.history_edu_outlined,
                      message:
                          'No reflections yet.\nVisit the Reflection tab to begin.',
                    );
                  }
                  return ListView.builder(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                    itemCount: dates.length,
                    itemBuilder: (context, index) {
                      final date = dates[index];
                      final items = groups[date]!;
                      return _DateGroup(date: date, items: items);
                    },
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

// ── One date group: header + reflection cards ───────────────────

class _DateGroup extends StatelessWidget {
  const _DateGroup({required this.date, required this.items});

  final DateTime date;
  final List<ResolvedReflection> items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 8),
          child: Text(
            DiaryDateFormat.longDate(date),
            style: theme.textTheme.titleSmall,
          ),
        ),
        for (final item in items) _HistoryCard(item: item),
        const SizedBox(height: 8),
      ],
    );
  }
}

// ── One reflection card (content preview + response) ─────────────

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({required this.item});

  final ResolvedReflection item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final IconData icon;
    final String label;
    final String contentPreview;
    switch (item.type) {
      case 'philosopher':
        icon = Icons.format_quote_outlined;
        label = 'Quote';
        contentPreview = item.quote ?? '(content unavailable)';
      case 'puzzle':
        icon = Icons.extension_outlined;
        label = 'Puzzle';
        contentPreview = item.puzzle ?? '(content unavailable)';
      case 'quran':
        icon = Icons.auto_stories_outlined;
        label = item.verseReference ?? 'Quran';
        contentPreview = item.verseTranslation ?? '(content unavailable)';
      default:
        icon = Icons.notes_outlined;
        label = item.type;
        contentPreview = '';
    }

    final hasResponse = (item.response ?? '').trim().isNotEmpty;

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 8),
      color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: theme.dividerColor),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _openEdit(context),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 16, color: theme.colorScheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      label,
                      style: theme.textTheme.labelLarge,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const Icon(Icons.chevron_right, size: 18, color: Colors.grey),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                '"$contentPreview"',
                style: theme.textTheme.bodySmall
                    ?.copyWith(fontStyle: FontStyle.italic),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              if (hasResponse) ...[
                const SizedBox(height: 6),
                Text(
                  item.response!,
                  style: theme.textTheme.bodyMedium,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
              ] else
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    '(no response written)',
                    style: theme.textTheme.labelSmall
                        ?.copyWith(fontStyle: FontStyle.italic),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _openEdit(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => ReflectionEditSheet(item: item),
    );
  }
}
