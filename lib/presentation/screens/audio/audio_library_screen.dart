import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/routing/navigation_extensions.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/utils/duration_format.dart';
import '../../../domain/entities/diary_media.dart';
import '../../providers/audio_providers.dart';
import '../../widgets/app_error.dart';
import '../../widgets/app_loading.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/voice_note_player_sheet.dart';

/// Audio Library (spec §21): list of voice notes, newest first.
/// Tap → opens player sheet with scrubbing and entry link.
class AudioLibraryScreen extends ConsumerWidget {
  const AudioLibraryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final audios = ref.watch(audiosProvider);

    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: const Text('Voice Notes'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh Voice Notes',
            onPressed: () {
              ref.invalidate(audiosProvider);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Voice notes refreshed'),
                  duration: Duration(milliseconds: 900),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: audios.when(
          loading: () => const AppLoading(),
          error: (_, __) => AppError(
            message: "Couldn't load your voice notes.",
            onRetry: () => ref.invalidate(audiosProvider),
          ),
          data: (list) {
            if (list.isEmpty) {
              return const EmptyState(
                icon: Icons.mic_none_outlined,
                message:
                    'No voice notes recorded yet.\nVoice notes you add to entries appear here.',
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              itemCount: list.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, index) =>
                  _AudioTile(media: list[index]),
            );
          },
        ),
      ),
    );
  }
}

class _AudioTile extends StatelessWidget {
  const _AudioTile({required this.media});

  final DiaryMedia media;

  @override
  Widget build(BuildContext context) {
    final durationStr =
        DurationFormat.mmss(media.durationSeconds ?? 0);
    final dateStr = DiaryDateFormat.longDate(media.createdAt);

    return ListTile(
      key: ValueKey('audio-tile-${media.id}'),
      leading: CircleAvatar(
        backgroundColor:
            Theme.of(context).colorScheme.primaryContainer,
        child: Icon(
          Icons.mic,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
      title: Text('Voice Note — $durationStr'),
      subtitle: Text(dateStr),
      trailing: const Icon(Icons.chevron_right),
      onTap: () {
        showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          showDragHandle: true,
          builder: (_) => VoiceNotePlayerSheet(mediaId: media.id),
        );
      },
    );
  }
}
