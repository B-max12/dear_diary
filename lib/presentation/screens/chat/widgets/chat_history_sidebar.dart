import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/date_format.dart';
import '../../../../domain/entities/chat_message.dart';
import '../../../../services/security/app_lock_service.dart';
import '../../../providers/chat_providers.dart';

/// Sidebar / Drawer displaying conversation history with:
/// - Star / Pin
/// - Lock (PIN protection)
/// - Rename
/// - Delete
class ChatHistorySidebar extends ConsumerStatefulWidget {
  const ChatHistorySidebar({
    super.key,
    this.onClose,
    this.onNewChat,
  });

  final VoidCallback? onClose;
  final VoidCallback? onNewChat;

  @override
  ConsumerState<ChatHistorySidebar> createState() => _ChatHistorySidebarState();
}

class _ChatHistorySidebarState extends ConsumerState<ChatHistorySidebar> {
  bool _onlyStarred = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final conversationsAsync = ref.watch(chatConversationsProvider);
    final activeId = ref.watch(activeConversationIdProvider);
    final starredIds = ref.watch(starredChatIdsProvider);
    final lockedIds = ref.watch(lockedChatIdsProvider);

    return Container(
      width: 280,
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(
          right: BorderSide(
            color: theme.dividerColor.withValues(alpha: 0.5),
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Header ─────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
            child: Row(
              children: [
                Icon(
                  Icons.forum_outlined,
                  size: 20,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'History',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                if (widget.onClose != null)
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 18),
                    tooltip: 'Close sidebar',
                    onPressed: widget.onClose,
                  ),
              ],
            ),
          ),

          // ── Action Row: New Chat & Filter ───────────────────────
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Row(
              children: [
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: () {
                      widget.onNewChat?.call();
                    },
                    icon: const Icon(Icons.add_comment_rounded, size: 18),
                    label: const Text('New Chat'),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                IconButton.outlined(
                  isSelected: _onlyStarred,
                  tooltip: _onlyStarred ? 'Show all chats' : 'Show starred only',
                  icon: Icon(
                    _onlyStarred ? Icons.star_rounded : Icons.star_border_rounded,
                    color: _onlyStarred ? Colors.amber : theme.iconTheme.color,
                    size: 20,
                  ),
                  onPressed: () {
                    setState(() {
                      _onlyStarred = !_onlyStarred;
                    });
                  },
                ),
              ],
            ),
          ),

          const Divider(height: 16),

          // ── Conversations List ───────────────────────────────────
          Expanded(
            child: conversationsAsync.when(
              loading: () => const Center(
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
              error: (err, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'Error: $err',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ),
              data: (conversations) {
                if (conversations.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.chat_bubble_outline,
                            size: 36,
                            color: theme.hintColor.withValues(alpha: 0.5),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'No chat history yet',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.hintColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                // Filter & sort: starred first, then by updatedAt
                final filtered = _onlyStarred
                    ? conversations.where((c) => starredIds.contains(c.id)).toList()
                    : List<ChatConversation>.from(conversations);

                filtered.sort((a, b) {
                  final aStarred = starredIds.contains(a.id);
                  final bStarred = starredIds.contains(b.id);
                  if (aStarred && !bStarred) return -1;
                  if (!aStarred && bStarred) return 1;
                  return b.updatedAt.compareTo(a.updatedAt);
                });

                if (filtered.isEmpty && _onlyStarred) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'No starred chats',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.hintColor,
                        ),
                      ),
                    ),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  itemCount: filtered.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 2),
                  itemBuilder: (context, index) {
                    final conv = filtered[index];
                    final isSelected = conv.id == activeId;
                    final isStarred = starredIds.contains(conv.id);
                    final isLocked = lockedIds.contains(conv.id);

                    return _ConversationTile(
                      key: ValueKey(conv.id),
                      conversation: conv,
                      isSelected: isSelected,
                      isStarred: isStarred,
                      isLocked: isLocked,
                      onTap: () => _handleSelectConversation(conv, isLocked),
                      onRename: () => _handleRename(conv),
                      onToggleStar: () {
                        ref.read(starredChatIdsProvider.notifier).toggleStar(conv.id);
                      },
                      onToggleLock: () => _handleToggleLock(conv, isLocked),
                      onDelete: () => _handleDelete(conv),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _handleSelectConversation(ChatConversation conv, bool isLocked) async {
    if (isLocked) {
      final unlockedSet = ref.read(unlockedChatIdsProvider);
      if (!unlockedSet.contains(conv.id)) {
        final success = await _promptUnlockDialog(conv.title ?? 'Locked Chat');
        if (!success) return;
        ref.read(unlockedChatIdsProvider.notifier).unlock(conv.id);
      }
    }

    ref.read(activeConversationIdProvider.notifier).state = conv.id;
  }

  Future<bool> _promptUnlockDialog(String title) async {
    final enabled = await AppLockService.isEnabled();
    if (!enabled) {
      // No PIN set on app, prompt user to create one
      if (!mounted) return false;
      return await _showSetPinDialog();
    }

    if (!mounted) return false;
    final pinController = TextEditingController();
    var error = '';

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.lock_outline, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Unlock $title',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 18),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Enter your 4-digit PIN to access this chat:'),
              const SizedBox(height: 16),
              TextField(
                controller: pinController,
                obscureText: true,
                keyboardType: TextInputType.number,
                maxLength: 4,
                autofocus: true,
                decoration: InputDecoration(
                  hintText: 'PIN',
                  errorText: error.isNotEmpty ? error : null,
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final valid = await AppLockService.verifyPin(pinController.text.trim());
                if (valid) {
                  if (ctx.mounted) Navigator.of(ctx).pop(true);
                } else {
                  setDialogState(() {
                    error = 'Incorrect PIN';
                  });
                }
              },
              child: const Text('Unlock'),
            ),
          ],
        ),
      ),
    );

    return result ?? false;
  }

  Future<bool> _showSetPinDialog() async {
    final pinController = TextEditingController();
    var error = '';

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.shield_outlined, size: 22),
              SizedBox(width: 8),
              Text('Set Up Chat PIN'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'You have not set an App PIN yet. Create a 4-digit PIN to protect this chat:',
              ),
              const SizedBox(height: 16),
              TextField(
                controller: pinController,
                obscureText: true,
                keyboardType: TextInputType.number,
                maxLength: 4,
                autofocus: true,
                decoration: InputDecoration(
                  hintText: '4-digit PIN',
                  errorText: error.isNotEmpty ? error : null,
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final text = pinController.text.trim();
                if (text.length != 4 || int.tryParse(text) == null) {
                  setDialogState(() {
                    error = 'PIN must be exactly 4 digits';
                  });
                  return;
                }
                await AppLockService.setPin(text);
                if (ctx.mounted) Navigator.of(ctx).pop(true);
              },
              child: const Text('Set PIN'),
            ),
          ],
        ),
      ),
    );

    return result ?? false;
  }

  Future<void> _handleToggleLock(ChatConversation conv, bool isLocked) async {
    if (isLocked) {
      // Verify PIN before removing lock
      final verified = await _promptUnlockDialog(conv.title ?? 'Chat');
      if (verified) {
        await ref.read(lockedChatIdsProvider.notifier).toggleLock(conv.id);
        ref.read(unlockedChatIdsProvider.notifier).lock(conv.id);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Chat unlocked and security removed.')),
          );
        }
      }
    } else {
      // If no PIN enabled, ask to set one
      final enabled = await AppLockService.isEnabled();
      if (!enabled) {
        final setup = await _showSetPinDialog();
        if (!setup) return;
      }
      await ref.read(lockedChatIdsProvider.notifier).toggleLock(conv.id);
      // Auto-unlock for the creator in current session
      ref.read(unlockedChatIdsProvider.notifier).unlock(conv.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Chat locked with PIN.')),
        );
      }
    }
  }

  Future<void> _handleRename(ChatConversation conv) async {
    final controller = TextEditingController(text: conv.title ?? '');

    final newTitle = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename Conversation'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Enter new title',
            border: OutlineInputBorder(),
          ),
          onSubmitted: (val) => Navigator.of(ctx).pop(val.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(null),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (newTitle != null && newTitle.isNotEmpty) {
      await ref.read(chatRepositoryProvider).updateTitle(conv.id, newTitle);
    }
  }

  Future<void> _handleDelete(ChatConversation conv) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Conversation?'),
        content: Text(
          'Are you sure you want to delete "${conv.title ?? 'this conversation'}"? All messages in this chat will be removed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(chatRepositoryProvider).deleteConversation(conv.id);

      // If active conversation was deleted, clear or switch
      final activeId = ref.read(activeConversationIdProvider);
      if (activeId == conv.id) {
        final remaining = await ref.read(chatRepositoryProvider).getLatestConversation();
        ref.read(activeConversationIdProvider.notifier).state = remaining?.id;
      }
    }
  }
}

class _ConversationTile extends StatelessWidget {
  const _ConversationTile({
    super.key,
    required this.conversation,
    required this.isSelected,
    required this.isStarred,
    required this.isLocked,
    required this.onTap,
    required this.onRename,
    required this.onToggleStar,
    required this.onToggleLock,
    required this.onDelete,
  });

  final ChatConversation conversation;
  final bool isSelected;
  final bool isStarred;
  final bool isLocked;
  final VoidCallback onTap;
  final VoidCallback onRename;
  final VoidCallback onToggleStar;
  final VoidCallback onToggleLock;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final title = (conversation.title?.isNotEmpty ?? false)
        ? conversation.title!
        : 'Chat • ${DiaryDateFormat.shortDate(conversation.updatedAt)}';

    return Material(
      color: isSelected
          ? theme.colorScheme.primaryContainer.withValues(alpha: 0.5)
          : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            children: [
              if (isLocked)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Icon(
                    Icons.lock_rounded,
                    size: 14,
                    color: theme.colorScheme.primary,
                  ),
                ),
              if (isStarred)
                const Padding(
                  padding: EdgeInsets.only(right: 6),
                  child: Icon(
                    Icons.star_rounded,
                    size: 15,
                    color: Colors.amber,
                  ),
                ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                        color: isSelected
                            ? theme.colorScheme.onPrimaryContainer
                            : theme.colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      DiaryDateFormat.shortDate(conversation.updatedAt),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.hintColor,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                icon: Icon(
                  Icons.more_vert_rounded,
                  size: 16,
                  color: theme.hintColor,
                ),
                padding: EdgeInsets.zero,
                tooltip: 'Options',
                onSelected: (action) {
                  switch (action) {
                    case 'rename':
                      onRename();
                      break;
                    case 'star':
                      onToggleStar();
                      break;
                    case 'lock':
                      onToggleLock();
                      break;
                    case 'delete':
                      onDelete();
                      break;
                  }
                },
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: 'rename',
                    child: const Row(
                      children: [
                        Icon(Icons.edit_outlined, size: 16),
                        SizedBox(width: 8),
                        Text('Rename'),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'star',
                    child: Row(
                      children: [
                        Icon(
                          isStarred ? Icons.star_border_rounded : Icons.star_rounded,
                          size: 16,
                          color: isStarred ? null : Colors.amber,
                        ),
                        const SizedBox(width: 8),
                        Text(isStarred ? 'Unstar' : 'Star'),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'lock',
                    child: Row(
                      children: [
                        Icon(
                          isLocked ? Icons.lock_open_rounded : Icons.lock_outline_rounded,
                          size: 16,
                        ),
                        const SizedBox(width: 8),
                        Text(isLocked ? 'Unlock (Remove PIN)' : 'Lock with PIN'),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: Row(
                      children: [
                        Icon(
                          Icons.delete_outline_rounded,
                          size: 16,
                          color: theme.colorScheme.error,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Delete',
                          style: TextStyle(color: theme.colorScheme.error),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
