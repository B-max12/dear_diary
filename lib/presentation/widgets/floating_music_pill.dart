import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/relax_sounds_provider.dart';
import 'relax_sounds_sheet.dart';

/// Compact floating pill shown when ambient sounds are active.
/// Tapping opens the Relaxing Sounds mixer; tapping the play/pause icon toggles playback.
class FloatingMusicPill extends ConsumerWidget {
  const FloatingMusicPill({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(relaxSoundsProvider);
    if (!state.hasActiveTracks) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final count = state.activeVolumes.length;

    return Material(
      elevation: 3,
      borderRadius: BorderRadius.circular(24),
      color: theme.colorScheme.primaryContainer,
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: () => showRelaxSoundsSheet(context),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                state.isPlaying ? Icons.graphic_eq_rounded : Icons.music_note_rounded,
                size: 18,
                color: theme.colorScheme.onPrimaryContainer,
              ),
              const SizedBox(width: 6),
              Text(
                count == 1 ? '1 Sound' : '$count Sounds',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onPrimaryContainer,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 4),
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => ref.read(relaxSoundsProvider.notifier).togglePlayPause(),
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: Icon(
                    state.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    size: 18,
                    color: theme.colorScheme.onPrimaryContainer,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

