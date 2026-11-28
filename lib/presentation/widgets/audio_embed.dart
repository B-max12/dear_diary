import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/duration_format.dart';
import '../providers/media_providers.dart';
import 'voice_note_player_sheet.dart';

/// Document embed: inline `dear-audio` (Task 11).
///
/// ✅ flutter_quill 11.5.1 ke liye: `Embeddable` extend karein,
/// `super('dear-audio')` pass karein, `type` getter override **na** karein.
class DearAudioEmbed extends Embeddable {
  const DearAudioEmbed(this.mediaId) : super('dear-audio', mediaId);

  /// Media ID jo embed ke andar store hoti hai.
  final String mediaId;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DearAudioEmbed &&
          runtimeType == other.runtimeType &&
          mediaId == other.mediaId;

  @override
  int get hashCode => mediaId.hashCode;

  @override
  String toString() => 'DearAudioEmbed($mediaId)';
}

/// ⚠️ flutter_quill drift guard: inline embed mein data
/// `embedContext.node.value` se nikalta hai (custom object).
class DearAudioEmbedBuilder extends EmbedBuilder {
  DearAudioEmbedBuilder({this.gap = 20});

  /// Inline chip ki height control karta hai.
  /// (Notebook grid phase ke liye `gap` ko slot height ka multiple rakhein.)
  final double gap;

  @override
  String get key => 'dear-audio';

  /// 👈 Inline embed ke liye ZAROORI — Quill ko batata hai ke embed
  /// text ke saath inline rakha jaye, nayi line na le.
  bool get wantsInline => true;

  @override
  Widget build(BuildContext context, EmbedContext embedContext) {
    final value = embedContext.node.value;
    final mediaId = value is DearAudioEmbed
        ? value.mediaId
        : (value.data as String? ?? '');
    return _CompactAudioBlock(mediaId: mediaId, gap: gap);
  }
}

/// Compact inline [🎙 VOICE NOTE — mm:ss] block (spec §21):
/// NEVER the audio player in the page. Tap → opens the playback sheet.
///
/// ✅ Ab yeh inline hai, isliye height chhoti hai aur text ke saath
/// ek hi line mein baithta hai.
class _CompactAudioBlock extends ConsumerWidget {
  const _CompactAudioBlock({required this.mediaId, required this.gap});

  final String mediaId;
  final double gap;

  void _open(BuildContext context, WidgetRef ref) {
    final media = ref.read(mediaByIdProvider(mediaId)).value;
    if (media == null) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => VoiceNotePlayerSheet(mediaId: mediaId),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final media = ref.watch(mediaByIdProvider(mediaId)).value;

    final label = media == null
        ? '🎙 VOICE NOTE (REMOVED)'
        : '🎙 VOICE NOTE — ${DurationFormat.mmss(media.durationSeconds ?? 0)}';

    // Inline chip ki height — `gap` ke around, taake parameter ka
    // naam aur behaviour barqarar rahe.
    final chipHeight = gap + 1;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: InkWell(
        onTap: media == null ? null : () => _open(context, ref),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          height: chipHeight,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: theme.dividerColor, width: 1),
            color: theme.colorScheme.surface,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                media == null
                    ? Icons.mic_off_outlined
                    : Icons.play_arrow_rounded,
                size: 16,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                  fontSize: 10,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}