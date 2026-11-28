import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/video_launcher.dart';
import '../../domain/entities/diary_media.dart';
import '../../services/security/app_lock_service.dart';
import '../providers/media_providers.dart';

/// Document embed: inline `dear-video`.
class DearVideoEmbed extends Embeddable {
  const DearVideoEmbed(this.mediaId, {this.isLocked = false})
      : super('dear-video', mediaId);

  final String mediaId;
  final bool isLocked;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DearVideoEmbed &&
          runtimeType == other.runtimeType &&
          mediaId == other.mediaId &&
          isLocked == other.isLocked;

  @override
  int get hashCode => Object.hash(mediaId, isLocked);

  @override
  String toString() => 'DearVideoEmbed($mediaId, locked: $isLocked)';
}

/// EmbedBuilder for `dear-video`.
class DearVideoEmbedBuilder extends EmbedBuilder {
  DearVideoEmbedBuilder({this.gap = 20});

  final double gap;

  @override
  String get key => 'dear-video';

  @override
  Widget build(BuildContext context, EmbedContext embedContext) {
    final value = embedContext.node.value;
    final mediaId = value is DearVideoEmbed
        ? value.mediaId
        : (value.data as String? ?? '');
    return _CompactVideoBlock(mediaId: mediaId, gap: gap);
  }
}

/// Clears in-memory unlocked videos for the current session.
void clearVideoSession() => _CompactVideoBlock.clearSession();

/// Compact inline [🎥 VIDEO] block with lock/unlock, height controls, and playback.
class _CompactVideoBlock extends ConsumerStatefulWidget {
  const _CompactVideoBlock({required this.mediaId, required this.gap});

  final String mediaId;
  final double gap;

  static final Map<String, bool> sessionUnlockedVideos = <String, bool>{};

  static void clearSession() {
    sessionUnlockedVideos.clear();
  }

  @override
  ConsumerState<_CompactVideoBlock> createState() => _CompactVideoBlockState();
}

class _CompactVideoBlockState extends ConsumerState<_CompactVideoBlock> {
  bool get _isSessionUnlocked =>
      _CompactVideoBlock.sessionUnlockedVideos[widget.mediaId] == true;

  Future<void> _handleUnlock(DiaryMedia media) async {
    final canBio = await AppLockService.canCheckBiometrics();
    if (!mounted) return;
    final passController = TextEditingController();
    var errorText = '';

    final success = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.lock_outline, size: 22, color: Colors.amber),
              SizedBox(width: 5),
              Text('Unlock Private Video'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('This video is protected. Enter your PIN or use Fingerprint:'),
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

    if (success == true && mounted) {
      setState(() {
        _CompactVideoBlock.sessionUnlockedVideos[widget.mediaId] = true;
      });
      _openVideoViewer(media);
    }
  }

  void _relock() {
    setState(() {
      _CompactVideoBlock.sessionUnlockedVideos.remove(widget.mediaId);
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Video re-locked.'), duration: Duration(seconds: 1)),
    );
  }

  Future<void> _openVideoViewer(DiaryMedia media) async {
    final file = await ref.read(mediaVideoFileProvider(media.id).future);
    if (file == null || !mounted) return;

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.videocam_rounded, color: Colors.deepOrange),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                media.caption ?? 'Private Video',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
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
              height: 180,
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.black87,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  const Icon(Icons.play_circle_fill, size: 64, color: Colors.white70),
                  Positioned(
                    bottom: 8,
                    right: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        _formatDuration(media.durationSeconds ?? 0),
                        style: const TextStyle(color: Colors.white, fontSize: 11),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text('File: ${file.path.split('/').last}',
                style: Theme.of(ctx).textTheme.bodySmall),
            if (media.sizeBytes != null)
              Text('Size: ${(media.sizeBytes! / (1024 * 1024)).toStringAsFixed(2)} MB',
                  style: Theme.of(ctx).textTheme.bodySmall),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
          OutlinedButton.icon(
            onPressed: () {
              Navigator.of(ctx).pop();
              _relock();
            },
            icon: const Icon(Icons.lock_outline, size: 16),
            label: const Text('Re-lock'),
          ),
          FilledButton.icon(
            onPressed: () => VideoLauncher.play(file.path),
            icon: const Icon(Icons.play_arrow, size: 18),
            label: const Text('Play Video'),
          ),
        ],
      ),
    );
  }

  String _formatDuration(int seconds) {
    if (seconds <= 0) return '00:00';
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final media = ref.watch(mediaByIdProvider(widget.mediaId)).value;
    final chipHeight = widget.gap + 1;

    final isLocked = (media?.caption?.contains('[LOCKED]') ?? false) && !_isSessionUnlocked;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: InkWell(
        onTap: media == null
            ? null
            : () {
                if (isLocked) {
                  _handleUnlock(media);
                } else {
                  _openVideoViewer(media);
                }
              },
        borderRadius: BorderRadius.circular(4),
        child: Container(
          height: chipHeight,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(4),
            border: Border.all(
              color: isLocked ? Colors.amber.shade700 : theme.dividerColor,
              width: isLocked ? 1.5 : 1.0,
            ),
            color: isLocked
                ? Colors.amber.withValues(alpha: 0.12)
                : theme.colorScheme.surface,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isLocked ? Icons.lock_outline : Icons.videocam_rounded,
                size: 16,
                color: isLocked ? Colors.amber.shade800 : Colors.deepOrange,
              ),
              const SizedBox(width: 6),
              Text(
                media == null
                    ? '🎥 VIDEO — REMOVED'
                    : isLocked
                        ? '🔒 LOCKED VIDEO'
                        : '🎥 VIDEO (${_formatDuration(media.durationSeconds ?? 0)})',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                  fontSize: 10,
                  color: isLocked ? Colors.amber.shade900 : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
