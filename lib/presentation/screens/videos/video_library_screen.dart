import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/navigation_extensions.dart';
import '../../../core/routing/route_names.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/utils/duration_format.dart';
import '../../../core/utils/video_launcher.dart';
import '../../../domain/entities/diary_media.dart';
import '../../../services/security/app_lock_service.dart';
import '../../providers/media_providers.dart';
import '../../widgets/app_error.dart';
import '../../widgets/app_loading.dart';
import '../../widgets/empty_state.dart';

/// Video Library Screen: Browse all uploaded diary videos in one place.
/// Displays responsive grid cards with duration, size, date, play action,
/// inline biometric/PIN unlock for locked videos, and entry navigation.
class VideoLibraryScreen extends ConsumerStatefulWidget {
  const VideoLibraryScreen({super.key});

  @override
  ConsumerState<VideoLibraryScreen> createState() => _VideoLibraryScreenState();
}

class _VideoLibraryScreenState extends ConsumerState<VideoLibraryScreen> {
  final Set<String> _sessionUnlocked = <String>{};
  String _searchQuery = '';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final videosAsync = ref.watch(videosProvider);

    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: const Text('Videos'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh Videos',
            onPressed: () {
              ref.invalidate(videosProvider);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Videos refreshed'),
                  duration: Duration(milliseconds: 900),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: videosAsync.when(
          loading: () => const AppLoading(),
          error: (_, __) => AppError(
            message: "Couldn't load your videos.",
            onRetry: () => ref.invalidate(videosProvider),
          ),
          data: (list) {
            if (list.isEmpty) {
              return const EmptyState(
                icon: Icons.videocam_outlined,
                message:
                    'No videos uploaded yet.\nVideos you add to diary entries appear here.',
              );
            }

            final filtered = _searchQuery.trim().isEmpty
                ? list
                : list.where((m) {
                    final q = _searchQuery.toLowerCase();
                    final caption = (m.caption ?? '').toLowerCase();
                    final date = DiaryDateFormat.longDate(m.createdAt).toLowerCase();
                    return caption.contains(q) || date.contains(q);
                  }).toList();

            return Column(
              children: [
                if (list.length > 2)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                    child: TextField(
                      decoration: InputDecoration(
                        hintText: 'Search videos by title or date…',
                        prefixIcon: const Icon(Icons.search, size: 20),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear, size: 18),
                                onPressed: () => setState(() => _searchQuery = ''),
                              )
                            : null,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        isDense: true,
                        filled: true,
                        fillColor: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      onChanged: (val) => setState(() => _searchQuery = val),
                    ),
                  ),
                Expanded(
                  child: filtered.isEmpty
                      ? const Center(
                          child: Text(
                            'No matching videos found.',
                            style: TextStyle(color: Colors.grey),
                          ),
                        )
                      : LayoutBuilder(
                          builder: (context, constraints) {
                            final width = constraints.maxWidth;
                            final columns = width >= 1100
                                ? 4
                                : width >= 750
                                    ? 3
                                    : width >= 480
                                        ? 2
                                        : 1;

                            return GridView.builder(
                              padding: const EdgeInsets.all(16),
                              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: columns,
                                crossAxisSpacing: 14,
                                mainAxisSpacing: 14,
                                childAspectRatio: columns == 1 ? 2.2 : 0.82,
                              ),
                              itemCount: filtered.length,
                              itemBuilder: (context, index) {
                                final media = filtered[index];
                                final isLocked =
                                    (media.caption?.contains('[LOCKED]') ?? false) &&
                                        !_sessionUnlocked.contains(media.id);

                                return _VideoGridCard(
                                  media: media,
                                  isLocked: isLocked,
                                  onUnlocked: () {
                                    setState(() {
                                      _sessionUnlocked.add(media.id);
                                    });
                                  },
                                  onRelock: () {
                                    setState(() {
                                      _sessionUnlocked.remove(media.id);
                                    });
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('Video re-locked.'),
                                        duration: Duration(seconds: 1),
                                      ),
                                    );
                                  },
                                  onDelete: () => _deleteVideo(media),
                                );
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

  Future<void> _deleteVideo(DiaryMedia media) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this video?'),
        content: const Text(
          'It will be removed from your entry and video library.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      try {
        await ref.read(mediaRepositoryProvider).delete(media.id);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Video deleted successfully.')),
          );
        }
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Could not delete video.')),
          );
        }
      }
    }
  }
}

class _VideoGridCard extends ConsumerWidget {
  const _VideoGridCard({
    required this.media,
    required this.isLocked,
    required this.onUnlocked,
    required this.onRelock,
    required this.onDelete,
  });

  final DiaryMedia media;
  final bool isLocked;
  final VoidCallback onUnlocked;
  final VoidCallback onRelock;
  final VoidCallback onDelete;

  String _cleanCaption(String? raw) {
    if (raw == null || raw.trim().isEmpty) return 'Video Memory';
    final cleaned = raw.replaceAll('[LOCKED]', '').trim();
    return cleaned.isEmpty ? 'Video Memory' : cleaned;
  }

  Future<void> _handleTap(BuildContext context, WidgetRef ref) async {
    if (isLocked) {
      final passController = TextEditingController();
      final canBio = await AppLockService.canCheckBiometrics();
      if (!context.mounted) return;
      var errorText = '';

      final success = await showDialog<bool>(
        context: context,
        builder: (dialogCtx) => StatefulBuilder(
          builder: (ctx, setDialogState) => AlertDialog(
            title: const Row(
              children: [
                Icon(Icons.lock_outline, size: 22, color: Colors.amber),
                SizedBox(width: 8),
                Text('Unlock Video'),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('This video is protected. Enter PIN or use Fingerprint:'),
                const SizedBox(height: 12),
                TextField(
                  controller: passController,
                  obscureText: true,
                  autofocus: !canBio,
                  onSubmitted: (val) async {
                    final valid = await AppLockService.verifyInlinePassword(val.trim());
                    if (valid && ctx.mounted) {
                      Navigator.of(dialogCtx).pop(true);
                    } else {
                      setDialogState(() => errorText = 'Incorrect Password / PIN');
                    }
                  },
                  decoration: InputDecoration(
                    hintText: 'PIN or Password',
                    errorText: errorText.isNotEmpty ? errorText : null,
                  ),
                ),
                if (canBio) ...[
                  const SizedBox(height: 14),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final authenticated = await AppLockService.authenticateBiometric(
                        localizedReason: 'Authenticate to view private video',
                      );
                      if (authenticated && ctx.mounted) {
                        Navigator.of(dialogCtx).pop(true);
                      }
                    },
                    icon: const Icon(Icons.fingerprint, size: 20),
                    label: const Text('Unlock with Fingerprint'),
                  ),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogCtx).pop(false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () async {
                  final valid =
                      await AppLockService.verifyInlinePassword(passController.text.trim());
                  if (valid && ctx.mounted) {
                    Navigator.of(dialogCtx).pop(true);
                  } else {
                    setDialogState(() => errorText = 'Incorrect Password / PIN');
                  }
                },
                child: const Text('Unlock'),
              ),
            ],
          ),
        ),
      );

      if (success == true) {
        onUnlocked();
        if (context.mounted) {
          _openPlaybackDialog(context, ref);
        }
      }
    } else {
      _openPlaybackDialog(context, ref);
    }
  }

  Future<void> _openPlaybackDialog(BuildContext context, WidgetRef ref) async {
    final file = await ref.read(mediaVideoFileProvider(media.id).future);
    if (!context.mounted) return;

    if (file == null || !file.existsSync()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Video file not found locally.')),
      );
      return;
    }

    final durationStr = DurationFormat.mmss(media.durationSeconds ?? 0);
    final sizeStr = media.sizeBytes != null
        ? '${(media.sizeBytes! / (1024 * 1024)).toStringAsFixed(2)} MB'
        : null;

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.videocam_rounded, color: Colors.deepOrange),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _cleanCaption(media.caption),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 190,
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.black,
                borderRadius: BorderRadius.circular(10),
                boxShadow: const [
                  BoxShadow(color: Colors.black26, blurRadius: 8, offset: Offset(0, 4)),
                ],
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  const Icon(Icons.play_circle_fill_rounded, size: 68, color: Colors.white70),
                  Positioned(
                    bottom: 10,
                    right: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        durationStr,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Text('Date: ${DiaryDateFormat.longDate(media.createdAt)}',
                style: Theme.of(ctx).textTheme.bodySmall),
            Text('File: ${file.path.split('/').last}',
                style: Theme.of(ctx).textTheme.bodySmall),
            if (sizeStr != null)
              Text('Size: $sizeStr', style: Theme.of(ctx).textTheme.bodySmall),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
          if (media.entryId != null)
            OutlinedButton.icon(
              onPressed: () {
                Navigator.of(ctx).pop();
                context.push(RouteNames.diaryEntryPath(media.entryId!));
              },
              icon: const Icon(Icons.menu_book, size: 16),
              label: const Text('View in Diary'),
            ),
          FilledButton.icon(
            onPressed: () => VideoLauncher.play(file.path),
            icon: const Icon(Icons.play_arrow_rounded, size: 20),
            label: const Text('Play Video'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final durationStr = DurationFormat.mmss(media.durationSeconds ?? 0);
    final sizeStr = media.sizeBytes != null
        ? '${(media.sizeBytes! / (1024 * 1024)).toStringAsFixed(1)} MB'
        : null;

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _handleTap(context, ref),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Preview Thumbnail Header
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: isLocked
                            ? [
                                const Color(0xFF1E1E24),
                                const Color(0xFF2A1C1C),
                              ]
                            : [
                                const Color(0xFF1F2421),
                                const Color(0xFF212529),
                              ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: Center(
                      child: isLocked
                          ? Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: Colors.amber.withValues(alpha: 0.15),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(Icons.lock, size: 32, color: Colors.amber),
                                ),
                                const SizedBox(height: 6),
                                const Text(
                                  'Protected Video',
                                  style: TextStyle(
                                    color: Colors.amber,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            )
                          : Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.1),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.play_circle_filled_rounded,
                                size: 44,
                                color: Colors.white,
                              ),
                            ),
                    ),
                  ),
                  // Duration badge
                  Positioned(
                    bottom: 8,
                    right: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.75),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.access_time, size: 11, color: Colors.white70),
                          const SizedBox(width: 4),
                          Text(
                            durationStr,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  // Size badge
                  if (sizeStr != null)
                    Positioned(
                      bottom: 8,
                      left: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          sizeStr,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 10,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  // Top options menu
                  Positioned(
                    top: 4,
                    right: 4,
                    child: PopupMenuButton<String>(
                      icon: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.5),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.more_vert, size: 16, color: Colors.white),
                      ),
                      onSelected: (action) async {
                        switch (action) {
                          case 'play':
                            _handleTap(context, ref);
                            break;
                          case 'diary':
                            if (media.entryId != null) {
                              context.push(RouteNames.diaryEntryPath(media.entryId!));
                            }
                            break;
                          case 'relock':
                            onRelock();
                            break;
                          case 'delete':
                            onDelete();
                            break;
                        }
                      },
                      itemBuilder: (ctx) => [
                        const PopupMenuItem(
                          value: 'play',
                          child: Row(
                            children: [
                              Icon(Icons.play_arrow, size: 18),
                              SizedBox(width: 8),
                              Text('Play Video'),
                            ],
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'diary',
                          child: Row(
                            children: [
                              Icon(Icons.menu_book, size: 18),
                              SizedBox(width: 8),
                              Text('View in Diary'),
                            ],
                          ),
                        ),
                        if (!isLocked && (media.caption?.contains('[LOCKED]') ?? false))
                          const PopupMenuItem(
                            value: 'relock',
                            child: Row(
                              children: [
                                Icon(Icons.lock_outline, size: 18),
                                SizedBox(width: 8),
                                Text('Re-lock'),
                              ],
                            ),
                          ),
                        const PopupMenuDivider(),
                        PopupMenuItem(
                          value: 'delete',
                          child: Row(
                            children: [
                              Icon(Icons.delete_outline, size: 18, color: theme.colorScheme.error),
                              const SizedBox(width: 8),
                              Text('Delete', style: TextStyle(color: theme.colorScheme.error)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            // Bottom Info Bar
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _cleanCaption(media.caption),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Icon(
                        Icons.calendar_today,
                        size: 11,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        DiaryDateFormat.longDate(media.createdAt),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
