import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_format.dart';
import '../../../domain/entities/dream_entry.dart';
import '../../providers/dream_providers.dart';
import '../../widgets/app_loading.dart';
import '../../widgets/empty_state.dart';
import 'dream_editor_screen.dart';

/// Screen displaying the nocturnal Dream Journal feed and symbol patterns.
class DreamJournalScreen extends ConsumerStatefulWidget {
  const DreamJournalScreen({super.key});

  @override
  ConsumerState<DreamJournalScreen> createState() => _DreamJournalScreenState();
}

class _DreamJournalScreenState extends ConsumerState<DreamJournalScreen> {
  bool _onlyLucid = false;
  String? _selectedSymbol;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dreamsAsync = ref.watch(dreamEntriesProvider);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Dream Journal',
              style: TextStyle(fontFamily: 'serif', fontWeight: FontWeight.bold),
            ),
            Text(
              'Subconscious memories & symbolism',
              style: TextStyle(
                fontSize: 11,
                color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: const Color(0xFF6B5899),
        foregroundColor: Colors.white,
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const DreamEditorScreen()),
          );
        },
        icon: const Icon(Icons.nightlight_round),
        label: const Text('Capture Dream'),
      ),
      body: SafeArea(
        child: dreamsAsync.when(
          loading: () => const Center(child: AppLoading()),
          error: (_, __) => const Center(child: Text('Could not load dream journal.')),
          data: (allDreams) {
            // Apply filters
            var filtered = allDreams;
            if (_onlyLucid) {
              filtered = filtered.where((d) => d.isLucid).toList();
            }
            if (_selectedSymbol != null) {
              filtered =
                  filtered.where((d) => d.symbols.contains(_selectedSymbol)).toList();
            }

            return Column(
              children: [
                // Filter bar
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        FilterChip(
                          avatar: const Text('✨', style: TextStyle(fontSize: 12)),
                          label: const Text('Lucid Only'),
                          selected: _onlyLucid,
                          onSelected: (val) => setState(() => _onlyLucid = val),
                        ),
                        const SizedBox(width: 8),
                        if (_selectedSymbol != null)
                          InputChip(
                            label: Text(_selectedSymbol!),
                            onDeleted: () => setState(() => _selectedSymbol = null),
                          ),
                      ],
                    ),
                  ),
                ),
                const Divider(height: 1),

                Expanded(
                  child: filtered.isEmpty
                      ? const EmptyState(
                          icon: Icons.nightlight_outlined,
                          message:
                              'No dreams recorded yet.\nKeep your journal by your bed to catch dreams before they slip into the morning mist.',
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                          itemCount: filtered.length,
                          itemBuilder: (context, index) {
                            final dream = filtered[index];
                            return _DreamCard(
                              dream: dream,
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        DreamEditorScreen(existing: dream),
                                  ),
                                );
                              },
                              onDelete: () async {
                                await ref
                                    .read(dreamEntriesProvider.notifier)
                                    .deleteDream(dream.id);
                              },
                            );
                          },
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _DreamCard extends StatelessWidget {
  const _DreamCard({
    required this.dream,
    required this.onTap,
    required this.onDelete,
  });

  final DreamEntry dream;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF231E2B) : const Color(0xFFFAF7FF),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark
              ? const Color(0xFF3B3247)
              : const Color(0xFFE2D6F5),
          width: 1.2,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Text(
                        DateFormatters.entryHeader(dream.date),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: isDark ? Colors.grey[400] : Colors.grey[600],
                        ),
                      ),
                      if (dream.isLucid) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFF8B5CF6).withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            '✨ Lucid',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF8B5CF6),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline, size: 16),
                    visualDensity: VisualDensity.compact,
                    onPressed: () async {
                      final confirm = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('Delete Dream?'),
                          content: const Text(
                              'Are you sure you want to delete this dream entry?'),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, false),
                              child: const Text('Cancel'),
                            ),
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, true),
                              child: const Text('Delete',
                                  style: TextStyle(color: Colors.red)),
                            ),
                          ],
                        ),
                      );
                      if (confirm == true) onDelete();
                    },
                  ),
                ],
              ),
              const SizedBox(height: 6),

              Text(
                dream.title,
                style: TextStyle(
                  fontFamily: 'serif',
                  fontSize: 16.5,
                  fontWeight: FontWeight.bold,
                  color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),

              Text(
                dream.content.length > 140
                    ? '${dream.content.substring(0, 140)}...'
                    : dream.content,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: isDark
                      ? AppColors.darkTextPrimary.withValues(alpha: 0.85)
                      : AppColors.textPrimary.withValues(alpha: 0.85),
                ),
              ),

              if (dream.symbols.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  children: dream.symbols.take(4).map((sym) {
                    return Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFF8B5CF6).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        sym,
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xFF8B5CF6),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
