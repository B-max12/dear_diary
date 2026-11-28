import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/route_names.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/utils/duration_format.dart';
import '../providers/audio_providers.dart';
import '../providers/media_providers.dart';
import '../controllers/voice_note_player_controller.dart';
import 'photo_viewer.dart';

/// Bottom sheet player for a voice note (spec §21):
/// Play/Pause, seek bar, time display, entry link, and delete action.
class VoiceNotePlayerSheet extends ConsumerStatefulWidget {
  const VoiceNotePlayerSheet({super.key, required this.mediaId});

  final String mediaId;

  @override
  ConsumerState<VoiceNotePlayerSheet> createState() =>
      _VoiceNotePlayerSheetState();
}

class _VoiceNotePlayerSheetState extends ConsumerState<VoiceNotePlayerSheet> {
  VoiceNotePlayerController? _controller;
  File? _file;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initPlayer();
    }
  }

  Future<void> _initPlayer() async {
    _initialized = true;
    final file =
        await ref.read(mediaAudioFileProvider(widget.mediaId).future);
    final media =
        await ref.read(mediaRepositoryProvider).getById(widget.mediaId);

    if (file != null && mounted) {
      final factory = ref.read(audioPlaybackServiceFactoryProvider);
      final service = factory();
      final controller = VoiceNotePlayerController(
        service: service,
        filePath: file.path,
        fallbackDuration: Duration(seconds: media?.durationSeconds ?? 0),
      );
      setState(() {
        _file = file;
        _controller = controller;
      });
    }
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete this voice note?'),
        content: const Text(
            'It will be removed from this entry and your library.'),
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

    try {
      await ref.read(mediaRepositoryProvider).delete(widget.mediaId);
      if (mounted && Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not delete the voice note.')),
        );
      }
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final media = ref.watch(mediaByIdProvider(widget.mediaId)).value;
    final entryId = media?.entryId;
    final entry =
        entryId == null ? null : ref.watch(photoEntryProvider(entryId)).value;

    final controller = _controller;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    media != null
                        ? DiaryDateFormat.longDate(media.createdAt)
                        : 'Voice Note',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.outline,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Delete voice note',
                  icon: const Icon(Icons.delete_outline, size: 20),
                  onPressed: _delete,
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (_file == null && controller == null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: Text(
                    'Audio file is loading or not available on this device.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              )
            else if (controller != null)
              AnimatedBuilder(
                animation: controller,
                builder: (context, _) {
                  final isPlaying =
                      controller.state == VoiceNotePlayerState.playing;
                  final currentSec = controller.position.inSeconds;
                  final totalSec = controller.duration.inSeconds;
                  final maxSlider =
                      totalSec > 0 ? totalSec.toDouble() : 1.0;
                  final valSlider =
                      currentSec.toDouble().clamp(0.0, maxSlider);

                  return Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton.filled(
                            iconSize: 32,
                            icon: Icon(isPlaying
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded),
                            onPressed: controller.toggle,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Slider(
                        value: valSlider,
                        max: maxSlider,
                        onChanged: (value) => controller
                            .seekTo(Duration(seconds: value.round())),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Row(
                          mainAxisAlignment:
                              MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              DurationFormat.mmss(currentSec),
                              style: theme.textTheme.labelSmall,
                            ),
                            Text(
                              DurationFormat.mmss(totalSec),
                              style: theme.textTheme.labelSmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            if (entry != null) ...[
              const SizedBox(height: 16),
              FilledButton.tonalIcon(
                onPressed: () {
                  context.push(
                    '${RouteNames.diaryEntryPath(entry.id)}'
                    '?focusMedia=${widget.mediaId}',
                  );
                  Navigator.of(context).pop();
                },
                icon: const Icon(Icons.menu_book_outlined, size: 18),
                label: Text(
                  'View in Diary ("${(entry.title ?? '').isEmpty ? 'Untitled' : entry.title}")',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
