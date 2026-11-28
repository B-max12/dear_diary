import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/chat_message.dart';
import '../../domain/entities/proposed_edit.dart';
import '../providers/chat_providers.dart';

/// Card rendered in chat when the AI proposes an edit to a diary entry (spec §49).
/// The AI NEVER silently modifies an entry — the user must tap [Apply].
class ProposedEditCard extends ConsumerWidget {
  const ProposedEditCard({super.key, required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final edit = message.proposedEdit;
    if (edit == null) return const SizedBox.shrink();

    final status = message.editStatus ?? EditStatus.pending;

    return Card(
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: status == EditStatus.pending
              ? theme.colorScheme.primary.withValues(alpha: 0.4)
              : theme.dividerColor,
        ),
      ),
      color: theme.colorScheme.surface,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header: Action + status
            Row(
              children: [
                Icon(
                  _actionIcon(edit.action),
                  size: 18,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    edit.actionLabel,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                _buildStatusBadge(status, theme),
              ],
            ),
            const SizedBox(height: 8),

            // Target entry info
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                'Target: ${edit.entryDate}${edit.entryTitle != null && edit.entryTitle!.isNotEmpty ? ' — ${edit.entryTitle}' : ''}',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(height: 10),

            // Preview box
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: theme.colorScheme.primary.withValues(alpha: 0.15),
                ),
              ),
              child: Text(
                edit.newValue,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),

            if (edit.explanation != null && edit.explanation!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                edit.explanation!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],

            // Action buttons (only when pending)
            if (status == EditStatus.pending) ...[
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => _cancel(context, ref, edit),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: () => _apply(context, ref, edit),
                    icon: const Icon(Icons.check, size: 16),
                    label: const Text('Apply'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  IconData _actionIcon(EditAction action) => switch (action) {
        EditAction.append => Icons.edit_note,
        EditAction.changeTitle => Icons.title,
        EditAction.changeCategory => Icons.folder_outlined,
        EditAction.changeMood => Icons.mood,
      };

  Widget _buildStatusBadge(EditStatus status, ThemeData theme) {
    return switch (status) {
      EditStatus.pending => Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: theme.colorScheme.primary.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            'Pending',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
        ),
      EditStatus.applied => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.check_circle_outline, size: 14, color: Colors.green),
            const SizedBox(width: 4),
            Text(
              'Applied',
              style: theme.textTheme.labelSmall?.copyWith(color: Colors.green),
            ),
          ],
        ),
      EditStatus.cancelled => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cancel_outlined, size: 14, color: theme.colorScheme.error),
            const SizedBox(width: 4),
            Text(
              'Cancelled',
              style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.error),
            ),
          ],
        ),
    };
  }

  Future<void> _apply(
      BuildContext context, WidgetRef ref, ProposedEdit edit) async {
    final chatbot = await ref.read(chatbotServiceProvider.future);
    final success = await chatbot.applyProposedEdit(message);

    if (success) {
      final chatRepo = ref.read(chatRepositoryProvider);
      await chatRepo.updateMessageMetadata(message.id, {
        'proposedEdit': edit.toJson(),
        'editStatus': 'applied',
      });
      await chatRepo.addMessage(
        conversationId: message.conversationId,
        role: 'assistant',
        content: 'Edit applied successfully to ${edit.entryDate}.',
      );
    } else if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not apply edit.')),
      );
    }
  }

  Future<void> _cancel(
      BuildContext context, WidgetRef ref, ProposedEdit edit) async {
    final chatRepo = ref.read(chatRepositoryProvider);
    await chatRepo.updateMessageMetadata(message.id, {
      'proposedEdit': edit.toJson(),
      'editStatus': 'cancelled',
    });
    await chatRepo.addMessage(
      conversationId: message.conversationId,
      role: 'assistant',
      content: 'Edit proposal cancelled.',
    );
  }
}
