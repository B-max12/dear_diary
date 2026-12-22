import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/mood_emojis.dart';
import '../../../core/errors/failures.dart';
import '../../../core/routing/navigation_extensions.dart';
import '../../../domain/entities/category.dart';
import '../../../domain/entities/mood.dart';
import '../../providers/diary_screen_providers.dart';
import '../../providers/lookup_providers.dart';
import '../../widgets/storypad_emoji_icon.dart';

/// Manage custom categories & moods (Task 07).
///
/// Defaults are listed for reference but are immutable — they are the
/// shared cross-device vocabulary (deterministic ids, Task 05). Custom
/// items support create / rename / delete (soft delete: old entries
/// keep resolving the name).
class CategoryManagerScreen extends ConsumerStatefulWidget {
  const CategoryManagerScreen({super.key});

  @override
  ConsumerState<CategoryManagerScreen> createState() =>
      _CategoryManagerScreenState();
}

class _CategoryManagerScreenState
    extends ConsumerState<CategoryManagerScreen> {
  int _tab = 0; // 0 = categories, 1 = moods

  @override
  Widget build(BuildContext context) {
    // Ensures default categories/moods are seeded (idempotent).
    ref.watch(lookupSeedingProvider);

    final theme = Theme.of(context);
    final categories = ref.watch(categoriesProvider);
    final moods = ref.watch(moodsProvider);

    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: const Text('Categories & Moods'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
            onPressed: () {
              ref.invalidate(categoriesProvider);
              ref.invalidate(moodsProvider);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Categories & moods refreshed'),
                  duration: Duration(milliseconds: 900),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _tab == 0 ? _createCategory : _createMood,
        icon: const Icon(Icons.add),
        label: Text(_tab == 0 ? 'New Category' : 'New Mood'),
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
              child: SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 0, label: Text('Categories')),
                  ButtonSegment(value: 1, label: Text('Moods')),
                ],
                selected: {_tab},
                onSelectionChanged: (selection) =>
                    setState(() => _tab = selection.first),
              ),
            ),
            Expanded(
              child: _tab == 0
                  ? categories.when(
                      loading: () => const Center(
                        child:
                            CircularProgressIndicator(strokeWidth: 2),
                      ),
                      error: (_, __) => const Center(
                        child: Text("Couldn't load categories."),
                      ),
                      data: (list) => ListView.builder(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
                        itemCount: list.length,
                        itemBuilder: (context, index) {
                          final category = list[index];
                          return ListTile(
                            leading: const Icon(Icons.label_outline),
                            title: Text(category.name),
                            subtitle: Text(
                              category.isDefault ? 'Default' : 'Custom',
                              style: theme.textTheme.labelSmall,
                            ),
                            trailing: category.isDefault
                                ? null
                                : Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        tooltip: 'Rename',
                                        icon: const Icon(
                                            Icons.edit_outlined,
                                            size: 20),
                                        onPressed: () =>
                                            _renameCategory(category),
                                      ),
                                      IconButton(
                                        tooltip: 'Delete',
                                        icon: const Icon(
                                            Icons.delete_outline,
                                            size: 20),
                                        onPressed: () =>
                                            _deleteCategory(category),
                                      ),
                                    ],
                                  ),
                          );
                        },
                      ),
                    )
                  : moods.when(
                      loading: () => const Center(
                        child:
                            CircularProgressIndicator(strokeWidth: 2),
                      ),
                      error: (_, __) => const Center(
                        child: Text("Couldn't load moods."),
                      ),
                      data: (list) => ListView.builder(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
                        itemCount: list.length,
                        itemBuilder: (context, index) {
                          final mood = list[index];
                          return ListTile(
                            leading: AnimatedStoryPadEmoji(
                              emoji: mood.icon,
                              size: 32,
                            ),
                            title: Text(mood.name),
                            subtitle: Text(
                              mood.isDefault ? 'Default' : 'Custom',
                              style: theme.textTheme.labelSmall,
                            ),
                            trailing: mood.isDefault
                                ? null
                                : Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        tooltip: 'Rename',
                                        icon: const Icon(
                                            Icons.edit_outlined,
                                            size: 20),
                                        onPressed: () => _renameMood(mood),
                                      ),
                                      IconButton(
                                        tooltip: 'Delete',
                                        icon: const Icon(
                                            Icons.delete_outline,
                                            size: 20),
                                        onPressed: () => _deleteMood(mood),
                                      ),
                                    ],
                                  ),
                          );
                        },
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Category actions ──────────────────────────────────────────

  Future<void> _createCategory() {
    return showDialog<void>(
      context: context,
      builder: (_) => _NameDialog(
        title: 'New Category',
        submitLabel: 'Create',
        onSubmit: (name) => _tryAction(
          () => ref
              .read(lookupRepositoryProvider)
              .createCategory(name: name),
        ),
      ),
    );
  }

  Future<void> _renameCategory(Category category) {
    return showDialog<void>(
      context: context,
      builder: (_) => _NameDialog(
        title: 'Rename Category',
        initialName: category.name,
        onSubmit: (name) => _tryAction(
          () => ref
              .read(lookupRepositoryProvider)
              .renameCategory(category.id, name),
        ),
      ),
    );
  }

  Future<void> _deleteCategory(Category category) =>
      _confirmDelete(
        name: category.name,
        count: ref
            .read(lookupRepositoryProvider)
            .entryCountForCategory(category.id),
        onConfirmed: () => ref
            .read(lookupRepositoryProvider)
            .deleteCategory(category.id),
      );

  // ── Mood actions ──────────────────────────────────────────────

  Future<void> _createMood() {
    return showDialog<void>(
      context: context,
      builder: (_) => _MoodDialog(
        title: 'New Mood',
        submitLabel: 'Create',
        onSubmit: (name, icon) => _tryAction(
          () => ref
              .read(lookupRepositoryProvider)
              .createMood(name: name, icon: icon),
        ),
      ),
    );
  }

  Future<void> _renameMood(Mood mood) {
    return showDialog<void>(
      context: context,
      builder: (_) => _MoodDialog(
        title: 'Rename Mood',
        initialName: mood.name,
        initialIcon: mood.icon,
        onSubmit: (name, icon) => _tryAction(
          () => ref
              .read(lookupRepositoryProvider)
              .renameMood(mood.id, name, icon),
        ),
      ),
    );
  }

  Future<void> _deleteMood(Mood mood) => _confirmDelete(
        name: mood.name,
        count: ref
            .read(lookupRepositoryProvider)
            .entryCountForMood(mood.id),
        onConfirmed: () =>
            ref.read(lookupRepositoryProvider).deleteMood(mood.id),
      );

  // ── Helpers ───────────────────────────────────────────────────

  /// Runs [action]; returns an error message for the dialog, or null
  /// on success (dialog closes only on success — input is preserved).
  Future<String?> _tryAction(Future<void> Function() action) async {
    try {
      await action();
      return null;
    } on Failure catch (failure) {
      return failure.message;
    } catch (_) {
      return 'Something went wrong. Please try again.';
    }
  }

  Future<void> _confirmDelete({
    required String name,
    required Future<int> count,
    required Future<void> Function() onConfirmed,
  }) async {
    final usedBy = await count;
    if (!mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Delete "$name"?'),
        content: Text(usedBy > 0
            ? '${usedBy == 1 ? '1 entry uses' : '$usedBy entries use'} this. '
                "Those entries keep showing it, but it will not be "
                'available for new ones.'
            : 'This will no longer be available for new entries.'),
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

    final error = await _tryAction(onConfirmed);
    if (error != null && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error)));
    }
  }
}

/// Text-input dialog that stays open when [onSubmit] returns an error
/// message (validation failures never destroy the user's input).
class _NameDialog extends StatefulWidget {
  const _NameDialog({
    required this.title,
    required this.onSubmit,
    this.initialName = '',
    this.submitLabel = 'Save',
  });

  final String title;
  final String initialName;
  final String submitLabel;
  final Future<String?> Function(String name) onSubmit;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final TextEditingController _controller;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await widget.onSubmit(_controller.text);
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop();
    } else {
      setState(() {
        _busy = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _submit(),
        decoration: InputDecoration(hintText: 'Name', errorText: _error),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: _busy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white),
                )
              : Text(widget.submitLabel),
        ),
      ],
    );
  }
}

/// Name + emoji dialog for moods.
class _MoodDialog extends StatefulWidget {
  const _MoodDialog({
    required this.title,
    required this.onSubmit,
    this.initialName = '',
    this.initialIcon,
    this.submitLabel = 'Save',
  });

  final String title;
  final String initialName;
  final String? initialIcon;
  final String submitLabel;

  /// Returns an error message, or null on success.
  final Future<String?> Function(String name, String icon) onSubmit;

  @override
  State<_MoodDialog> createState() => _MoodDialogState();
}

class _MoodDialogState extends State<_MoodDialog> {
  late final TextEditingController _controller;
  late String _icon;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName);
    _icon = widget.initialIcon ?? MoodEmojis.presets.first;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await widget.onSubmit(_controller.text, _icon);
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop();
    } else {
      setState(() {
        _busy = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _controller,
              autofocus: true,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              decoration:
                  InputDecoration(hintText: 'Name', errorText: _error),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final emoji in MoodEmojis.presets)
                  ChoiceChip(
                    label: AnimatedStoryPadEmoji(emoji: emoji, size: 24),
                    selected: _icon == emoji,
                    showCheckmark: false,
                    onSelected: (_) => setState(() => _icon = emoji),
                  ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: _busy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white),
                )
              : Text(widget.submitLabel),
        ),
      ],
    );
  }
}
