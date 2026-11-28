import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/navigation_extensions.dart';
import '../../../core/routing/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../domain/entities/person_dossier.dart';
import '../../providers/relationship_providers.dart';
import '../../widgets/app_loading.dart';

class RelationshipDirectoryScreen extends ConsumerStatefulWidget {
  const RelationshipDirectoryScreen({super.key});

  @override
  ConsumerState<RelationshipDirectoryScreen> createState() =>
      _RelationshipDirectoryScreenState();
}

class _RelationshipDirectoryScreenState
    extends ConsumerState<RelationshipDirectoryScreen> {
  String _selectedCategory = 'All';
  String _searchQuery = '';

  static const _categories = ['All', 'Inner Circle', 'Family', 'Friends', 'Work', 'Animals'];

  @override
  Widget build(BuildContext context) {
    final dossiersAsync = ref.watch(relationshipDossiersProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: const Text('Circle of Trust'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh Mentions',
            onPressed: () {
              ref.invalidate(relationshipDossiersProvider);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Mentions refreshed'),
                  duration: Duration(milliseconds: 900),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.info_outline),
            tooltip: 'How @Mentions work',
            onPressed: () => _showHelpDialog(context),
          ),
        ],
      ),
      body: dossiersAsync.when(
        data: (allDossiers) {
          final filtered = allDossiers.where((d) {
            final matchesCat =
                _selectedCategory == 'All' || d.category == _selectedCategory;
            final matchesQuery = _searchQuery.isEmpty ||
                d.name.toLowerCase().contains(_searchQuery.toLowerCase());
            return matchesCat && matchesQuery;
          }).toList();

          return CustomScrollView(
            slivers: [
              // Search & Filter Header
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Column(
                    children: [
                      TextField(
                        decoration: InputDecoration(
                          hintText: 'Search people in your journal...',
                          prefixIcon: const Icon(Icons.search, size: 20),
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 10),
                          filled: true,
                          fillColor: isDark
                              ? AppColors.darkSurface
                              : AppColors.surface,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(
                              color: isDark
                                  ? AppColors.darkBorder
                                  : AppColors.border,
                            ),
                          ),
                        ),
                        onChanged: (val) => setState(() => _searchQuery = val),
                      ),
                      const SizedBox(height: 12),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: _categories.map((cat) {
                            final isSel = _selectedCategory == cat;
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: Text(cat),
                                selected: isSel,
                                onSelected: (_) =>
                                    setState(() => _selectedCategory = cat),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              if (allDossiers.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _EmptyMentionsView(),
                )
              else if (filtered.isEmpty)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.all(40),
                    child: Center(
                      child: Text(
                        'No one matched your search or category filter.',
                        style: TextStyle(color: Colors.grey),
                      ),
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.all(16),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final person = filtered[index];
                        return _PersonDossierCard(
                          person: person,
                          onTap: () => _openPersonDetails(context, person),
                        );
                      },
                      childCount: filtered.length,
                    ),
                  ),
                ),
            ],
          );
        },
        loading: () => const Center(child: AppLoading()),
        error: (_, __) => const Center(child: Text('Could not load relationships.')),
      ),
    );
  }

  void _showHelpDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Text('👥 '),
            Text('How @Mentions Work'),
          ],
        ),
        content: const Text(
          'Simply type @Name anywhere in your diary entries (for example: @Sarah, @Mom, @David).\n\n'
          'Dear Diary will automatically detect them, measure relationship frequency, track emotional sentiment, '
          'and build a private circle of trust dossier for each person.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }

  void _openPersonDetails(BuildContext context, PersonDossier person) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _PersonDetailSheet(person: person),
    );
  }
}

class _PersonDossierCard extends StatelessWidget {
  const _PersonDossierCard({
    required this.person,
    required this.onTap,
  });

  final PersonDossier person;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.border,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ListTile(
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        onTap: onTap,
        leading: CircleAvatar(
          radius: 24,
          backgroundColor: person.category == 'Animals'
              ? Colors.amber.withValues(alpha: 0.2)
              : primary.withValues(alpha: 0.15),
          child: person.category == 'Animals'
              ? const Icon(Icons.pets, color: Colors.amber, size: 22)
              : Text(
                  person.name.isNotEmpty ? person.name[0].toUpperCase() : '?',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                    color: primary,
                  ),
                ),
        ),
        title: Row(
          children: [
            Text(
              '@${person.name}',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: person.category == 'Animals'
                    ? Colors.amber.withValues(alpha: 0.15)
                    : (isDark ? Colors.grey[800] : Colors.grey[200]),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (person.category == 'Animals') ...[
                    const Text('🐾 ', style: TextStyle(fontSize: 10)),
                  ],
                  Text(
                    person.category,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: person.category == 'Animals'
                          ? FontWeight.w600
                          : FontWeight.normal,
                      color: person.category == 'Animals'
                          ? (isDark ? Colors.amber[300] : Colors.amber[900])
                          : (isDark ? Colors.grey[300] : Colors.grey[700]),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(
            children: [
              Text(person.sentimentEmoji, style: const TextStyle(fontSize: 12)),
              const SizedBox(width: 4),
              Text(
                person.sentimentLabel,
                style: TextStyle(
                  fontSize: 12,
                  color: isDark ? Colors.grey[400] : Colors.grey[600],
                ),
              ),
              const Spacer(),
              Text(
                '${person.mentionCount} ${person.mentionCount == 1 ? 'mention' : 'mentions'}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: primary,
                ),
              ),
            ],
          ),
        ),
        trailing: const Icon(Icons.chevron_right, size: 20),
      ),
    );
  }
}

class _PersonDetailSheet extends ConsumerStatefulWidget {
  const _PersonDetailSheet({required this.person});

  final PersonDossier person;

  @override
  ConsumerState<_PersonDetailSheet> createState() => _PersonDetailSheetState();
}

class _PersonDetailSheetState extends ConsumerState<_PersonDetailSheet> {
  late String _selectedCat;
  late TextEditingController _notesController;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _selectedCat = widget.person.category;
    _notesController = TextEditingController(text: widget.person.notes);
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _isSaving = true);
    await ref.read(relationshipServiceProvider).savePersonOverride(
          widget.person.name,
          category: _selectedCat,
          notes: _notesController.text.trim(),
        );
    ref.invalidate(relationshipDossiersProvider);
    if (mounted) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;

    return DraggableScrollableSheet(
      initialChildSize: 0.75,
      maxChildSize: 0.95,
      minChildSize: 0.4,
      builder: (_, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkSurface : AppColors.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: ListView(
            controller: scrollController,
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey[400],
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Person Header
              Row(
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: _selectedCat == 'Animals'
                        ? Colors.amber.withValues(alpha: 0.2)
                        : primary.withValues(alpha: 0.15),
                    child: _selectedCat == 'Animals'
                        ? const Icon(Icons.pets, color: Colors.amber, size: 28)
                        : Text(
                            widget.person.name.isNotEmpty
                                ? widget.person.name[0].toUpperCase()
                                : '?',
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: primary,
                            ),
                          ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '@${widget.person.name}',
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          '${widget.person.sentimentEmoji} ${widget.person.sentimentLabel} • ${widget.person.mentionCount} entries',
                          style: TextStyle(
                            fontSize: 13,
                            color: isDark ? Colors.grey[400] : Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Category Selector
              Text('Relationship Group',
                  style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  'Inner Circle',
                  'Family',
                  'Friends',
                  'Work',
                  'Animals',
                  'Acquaintance'
                ].map((cat) {
                  final isSel = _selectedCat == cat;
                  return ChoiceChip(
                    label: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (cat == 'Animals') ...[
                          const Text('🐾 ', style: TextStyle(fontSize: 12)),
                        ],
                        Text(cat),
                      ],
                    ),
                    selected: isSel,
                    onSelected: (_) => setState(() => _selectedCat = cat),
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),

              // Private Notes
              Text('Private Notes & Reminders',
                  style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 8),
              TextField(
                controller: _notesController,
                maxLines: 3,
                decoration: InputDecoration(
                  hintText: 'Add private context, birthday, or shared memories...',
                  filled: true,
                  fillColor: isDark ? Colors.black26 : Colors.grey[100],
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Recent Memory Quotes
              if (widget.person.keyQuotes.isNotEmpty) ...[
                Text('Journal Quotes & Context',
                    style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 8),
                ...widget.person.keyQuotes.map((quote) => Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isDark ? Colors.black12 : Colors.grey[50],
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isDark ? Colors.white12 : Colors.black12,
                        ),
                      ),
                      child: Text(
                        quote,
                        style: const TextStyle(
                          fontStyle: FontStyle.italic,
                          fontSize: 13,
                        ),
                      ),
                    )),
                const SizedBox(height: 20),
              ],

              // Save Button
              FilledButton(
                onPressed: _isSaving ? null : _save,
                child: _isSaving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Save Details'),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _EmptyMentionsView extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('👥', style: TextStyle(fontSize: 48)),
            const SizedBox(height: 16),
            const Text(
              'Your Circle is Quiet',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              'Start mentioning people using @Name (e.g. @Sarah, @Mom, @Alex) in your diary entries.\n\n'
              'Dear Diary will automatically detect them and track your interpersonal connection!',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey[600], fontSize: 13),
            ),
            const SizedBox(height: 24),
            FilledButton.tonalIcon(
              onPressed: () => context.push(RouteNames.diaryNew),
              icon: const Icon(Icons.edit_note),
              label: const Text('Write an Entry with @Mention'),
            ),
          ],
        ),
      ),
    );
  }
}
