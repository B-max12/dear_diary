import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/routing/route_names.dart';
import '../../data/sync/sync_engine.dart';
import '../providers/sync_providers.dart';

/// Maps a [SyncState] to UI copy + icon (spec Task 04 indicators).
class SyncVisual {
  const SyncVisual(this.label, this.icon);
  final String label;
  final IconData icon;
}

SyncVisual syncVisualFor(SyncState state) => switch (state) {
      SyncState.offline =>
        const SyncVisual('Offline', Icons.cloud_off_outlined),
      SyncState.pending =>
        const SyncVisual('Saved locally', Icons.cloud_upload_outlined),
      SyncState.syncing => const SyncVisual('Syncing…', Icons.sync),
      SyncState.synced =>
        const SyncVisual('Synced', Icons.cloud_done_outlined),
      SyncState.error => const SyncVisual(
          'Sync failed — tap to retry', Icons.sync_problem_outlined),
      SyncState.conflict => const SyncVisual(
          'Conflicts found — tap to resolve', Icons.warning_amber_outlined),
    };

/// Inline status chip (desktop sidebar / Settings page).
class SyncStatusChip extends ConsumerWidget {
  const SyncStatusChip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final syncState = ref.watch(syncStateProvider);
    return syncState.maybeWhen(
      data: (state) => _SyncTapTarget(state: state, compact: true),
      orElse: () => const SizedBox.shrink(),
    );
  }
}

/// Thin always-visible strip (mobile, above the bottom navigation).
class SyncBanner extends ConsumerWidget {
  const SyncBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final syncState = ref.watch(syncStateProvider);
    return syncState.maybeWhen(
      data: (state) => _SyncTapTarget(state: state, compact: false),
      orElse: () => const SizedBox.shrink(),
    );
  }
}

class _SyncTapTarget extends ConsumerWidget {
  const _SyncTapTarget({required this.state, required this.compact});

  final SyncState state;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final visual = syncVisualFor(state);

    final Color background;
    final Color foreground;
    switch (state) {
      case SyncState.offline:
      case SyncState.error:
        background = theme.colorScheme.errorContainer;
        foreground = theme.colorScheme.onErrorContainer;
      case SyncState.pending:
      case SyncState.syncing:
        background = theme.colorScheme.primaryContainer;
        foreground = theme.colorScheme.onPrimaryContainer;
      case SyncState.conflict:
        background = theme.colorScheme.errorContainer.withValues(alpha: 0.5);
        foreground = theme.colorScheme.error;
      case SyncState.synced:
        background = theme.dividerColor.withValues(alpha: 0.4);
        foreground =
            theme.textTheme.bodySmall?.color ?? theme.colorScheme.onSurface;
    }

    final content = Row(
      mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
      children: [
        if (state == SyncState.syncing)
          SizedBox(
            width: 12,
            height: 12,
            child: CircularProgressIndicator(
                strokeWidth: 2, color: foreground),
          )
        else
          Icon(visual.icon, size: 14, color: foreground),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            visual.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(color: foreground),
          ),
        ),
      ],
    );

    // Offline and error states retry sync; conflict state navigates to resolution.
    final interactive = state == SyncState.error ||
        state == SyncState.offline ||
        state == SyncState.conflict;
    final VoidCallback? onTap = interactive
        ? () {
            if (state == SyncState.conflict) {
              context.push(RouteNames.conflicts);
            } else if (state == SyncState.error) {
              final engine = ref.read(syncEngineProvider);
              final err = engine.lastErrorMessage;
              if (err != null && err.isNotEmpty) {
                final displayMsg =
                    err.length > 75 ? '${err.substring(0, 75)}…' : err;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Sync error: $displayMsg'),
                    action: SnackBarAction(
                      label: 'Retry',
                      onPressed: () => engine.syncNow(),
                    ),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
              engine.syncNow();
            } else {
              ref.read(syncEngineProvider).syncNow();
            }
          }
        : null;

    if (compact) {
      return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(20),
          ),
          child: content,
        ),
      );
    }

    return Material(
      color: background,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 30,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Align(alignment: Alignment.centerLeft, child: content),
          ),
        ),
      ),
    );
  }
}
