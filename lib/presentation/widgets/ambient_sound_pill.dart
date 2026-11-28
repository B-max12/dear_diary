import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/audio/multi_ambient_player_service.dart';
import '../providers/relax_sounds_provider.dart';
import 'relax_sounds_sheet.dart';

/// Compact toolbar pill for Relaxing Sounds inside the Diary Editor.
/// Opens the full StoryPad-inspired multi-track RelaxSoundsSheet on tap.
class AmbientSoundPill extends ConsumerWidget {
  const AmbientSoundPill({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final state = ref.watch(relaxSoundsProvider);
    final isPlaying = state.isPlaying;
    final activeIds = state.activeVolumes.keys.toList();
    final firstTrack =
        activeIds.isNotEmpty ? RelaxSoundTrack.fromId(activeIds.first) : null;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => showRelaxSoundsSheet(context),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          constraints: const BoxConstraints(maxWidth: 96),
          decoration: BoxDecoration(
            color: isPlaying
                ? (isDark ? const Color(0xFF382F24) : const Color(0xFFF3E9D7))
                : (isDark
                    ? Colors.white.withValues(alpha: 0.06)
                    : Colors.black.withValues(alpha: 0.05)),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isPlaying
                  ? (isDark ? const Color(0xFFD97706) : const Color(0xFFB45309))
                  : (isDark ? Colors.white12 : Colors.black12),
              width: isPlaying ? 1.4 : 1.0,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                firstTrack?.emoji ?? '🎵',
                style: const TextStyle(fontSize: 13),
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  isPlaying
                      ? (activeIds.length > 1
                          ? '${activeIds.length} Mix'
                          : (firstTrack?.label ?? 'Playing'))
                      : 'Sounds',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: isPlaying ? FontWeight.bold : FontWeight.w500,
                    color: isPlaying
                        ? (isDark
                            ? const Color(0xFFFCD34D)
                            : const Color(0xFF92400E))
                        : (isDark ? Colors.white70 : Colors.black87),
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
