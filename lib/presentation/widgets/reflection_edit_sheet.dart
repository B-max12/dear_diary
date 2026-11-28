import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/date_format.dart';
import '../../domain/entities/resolved_reflection.dart';
import '../providers/reflection_providers.dart';

/// Edit a past reflection's response (spec: "Do not modify historical
/// source content" — content is shown READ-ONLY; only the response
/// is editable).
class ReflectionEditSheet extends ConsumerStatefulWidget {
  const ReflectionEditSheet({super.key, required this.item});

  final ResolvedReflection item;

  @override
  ConsumerState<ReflectionEditSheet> createState() =>
      _ReflectionEditSheetState();
}

class _ReflectionEditSheetState extends ConsumerState<ReflectionEditSheet> {
  late final TextEditingController _controller;
  Timer? _saveDebounce;
  bool _saved = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.item.response ?? '');
    _controller.addListener(_onChanged);
  }

  @override
  void dispose() {
    _saveDebounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged() {
    _saveDebounce?.cancel();
    _saveDebounce = Timer(const Duration(milliseconds: 1200), () {
      if (!mounted) return;
      _save();
    });
  }

  Future<void> _save() async {
    try {
      await ref.read(reflectionRepositoryProvider).saveResponse(
            date: widget.item.date,
            type: widget.item.type,
            contentId: widget.item.contentId,
            response: _controller.text,
          );
      if (mounted) {
        setState(() => _saved = true);
        Timer(const Duration(seconds: 2), () {
          if (mounted) setState(() => _saved = false);
        });
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save your reflection.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final item = widget.item;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      DiaryDateFormat.longDate(item.date),
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  if (_saved)
                    Text(
                      'Saved ✓',
                      style: theme.textTheme.labelSmall
                          ?.copyWith(color: theme.colorScheme.primary),
                    ),
                ],
              ),
              const SizedBox(height: 16),

              // ── Historical content (READ-ONLY — spec requirement) ─
              _buildReadOnlyContent(theme, item),
              const SizedBox(height: 16),
              const Divider(height: 1),
              const SizedBox(height: 16),

              // ── Editable response ──────────────────────────────────
              Text('Your reflection', style: theme.textTheme.labelLarge),
              const SizedBox(height: 8),
              TextField(
                controller: _controller,
                maxLines: 8,
                minLines: 4,
                decoration: const InputDecoration(
                  hintText: 'Write your thoughts…',
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _save,
                  child: const Text('Save'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildReadOnlyContent(ThemeData theme, ResolvedReflection item) {
    switch (item.type) {
      case 'philosopher':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.format_quote_outlined,
                size: 18, color: theme.colorScheme.primary),
            const SizedBox(height: 8),
            Text(
              '"${item.quote ?? '(content unavailable)'}"',
              style: theme.textTheme.bodyLarge
                  ?.copyWith(fontStyle: FontStyle.italic, height: 1.7),
            ),
            if (item.quoteAuthor != null) ...[
              const SizedBox(height: 4),
              Text('— ${item.quoteAuthor}',
                  style: theme.textTheme.labelMedium),
            ],
          ],
        );
      case 'puzzle':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.extension_outlined,
                size: 18, color: theme.colorScheme.primary),
            const SizedBox(height: 8),
            Text(item.puzzle ?? '(content unavailable)',
                style: theme.textTheme.bodyLarge),
          ],
        );
      case 'quran':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.auto_stories_outlined,
                size: 18, color: theme.colorScheme.primary),
            const SizedBox(height: 8),
            Text(
              item.verseTranslation ?? '(content unavailable)',
              style: theme.textTheme.bodyLarge
                  ?.copyWith(fontStyle: FontStyle.italic, height: 1.7),
            ),
            const SizedBox(height: 4),
            Text(item.verseReference ?? '',
                style: theme.textTheme.labelSmall),
          ],
        );
      default:
        return const SizedBox.shrink();
    }
  }
}
