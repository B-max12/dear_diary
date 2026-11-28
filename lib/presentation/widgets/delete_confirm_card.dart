import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/chat_message.dart';
import '../../domain/entities/proposed_delete.dart';
import '../providers/chat_providers.dart';
import '../providers/diary_providers.dart';

/// Card rendered in chat when the AI proposes an entry for deletion (spec §50).
/// The AI NEVER auto-deletes — the user must explicitly confirm [Move to Trash].
class DeleteConfirmCard extends ConsumerWidget {
  const DeleteConfirmCard({super.key, required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final delete = message.proposedDelete;
    if (delete == null) return const SizedBox.shrink();

    final status = message.deleteStatus ?? DeleteStatus.pending;

    return Card(
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: status == DeleteStatus.pending
              ? theme.colorScheme.error.withValues(alpha: 0.5)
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
                  Icons.delete_outline,
                  size: 18,
                  color: theme.colorScheme.error,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Move to Trash',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.error,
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
                color: theme.colorScheme.errorContainer.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                '${delete.entryDate}${delete.entryTitle != null && delete.entryTitle!.isNotEmpty ? ' — ${delete.entryTitle}' : ''}',
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(height: 10),

            // Content preview
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                delete.contentPreview,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontStyle: FontStyle.italic,
                ),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(height: 8),

            Text(
              'Soft-deleted entries can be restored anytime from Settings → Recently Deleted.',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontSize: 10,
              ),
            ),

            // Action buttons (only when pending)
            if (status == DeleteStatus.pending) ...[
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => _keep(context, ref, delete),
                    child: const Text('Keep It'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: theme.colorScheme.error,
                      foregroundColor: theme.colorScheme.onError,
                    ),
                    onPressed: () => _moveToTrash(context, ref, delete),
                    icon: const Icon(Icons.delete_sweep_outlined, size: 16),
                    label: const Text('Move to Trash'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildStatusBadge(DeleteStatus status, ThemeData theme) {
    return switch (status) {
      DeleteStatus.pending => Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: theme.colorScheme.error.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            'Pending',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.error,
            ),
          ),
        ),
      DeleteStatus.trashed => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.delete_sweep_outlined, size: 14, color: theme.colorScheme.error),
            const SizedBox(width: 4),
            Text(
              'Trashed',
              style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.error),
            ),
          ],
        ),
      DeleteStatus.cancelled => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.check_circle_outline, size: 14, color: Colors.green),
            const SizedBox(width: 4),
            Text(
              'Kept',
              style: theme.textTheme.labelSmall?.copyWith(color: Colors.green),
            ),
          ],
        ),
    };
  }

  Future<void> _moveToTrash(
      BuildContext context, WidgetRef ref, ProposedDelete delete) async {
    try {
      await ref.read(diaryRepositoryProvider).delete(delete.entryId);

      final chatRepo = ref.read(chatRepositoryProvider);
      await chatRepo.updateMessageMetadata(message.id, {
        'proposedDelete': delete.toJson(),
        'deleteStatus': 'trashed',
      });
      await chatRepo.addMessage(
        conversationId: message.conversationId,
        role: 'assistant',
        content: 'Entry moved to trash. You can restore it from Settings → Recently Deleted.',
      );
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not move entry to trash.')),
        );
      }
    }
  }

  Future<void> _keep(
      BuildContext context, WidgetRef ref, ProposedDelete delete) async {
    final chatRepo = ref.read(chatRepositoryProvider);
    await chatRepo.updateMessageMetadata(message.id, {
      'proposedDelete': delete.toJson(),
      'deleteStatus': 'cancelled',
    });
    await chatRepo.addMessage(
      conversationId: message.conversationId,
      role: 'assistant',
      content: 'Entry kept. Nothing was deleted.',
    );
  }
}
