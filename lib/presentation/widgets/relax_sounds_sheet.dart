import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_gif_icons.dart';
import '../../services/audio/multi_ambient_player_service.dart';
import '../providers/relax_sounds_provider.dart';

/// Opens the StoryPad-inspired 2-tab Relaxing Sounds mixer bottom sheet.
Future<void> showRelaxSoundsSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    showDragHandle: false,
    useSafeArea: true,
    builder: (_) => const RelaxSoundsSheet(),
  );
}

class RelaxSoundsSheet extends ConsumerWidget {
  const RelaxSoundsSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final soundState = ref.watch(relaxSoundsProvider);
    final notifier = ref.read(relaxSoundsProvider.notifier);

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          decoration: BoxDecoration(
            color: isDark
                ? const Color(0xFF221D18).withValues(alpha: 0.90)
                : const Color(0xFFFAF7F0).withValues(alpha: 0.93),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border.all(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.12)
                  : Colors.white.withValues(alpha: 0.85),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.6 : 0.15),
                blurRadius: 24,
                offset: const Offset(0, -6),
              ),
            ],
          ),
          child: DefaultTabController(
            length: 2,
            child: SizedBox(
              height: MediaQuery.of(context).size.height * 0.85,
              child: Column(
                children: [
                  Center(
                    child: Container(
                      margin: const EdgeInsets.only(top: 10, bottom: 6),
                      width: 44,
                      height: 4.5,
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.22)
                            : Colors.black.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
            // Header row
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 16, 8),
              child: Row(
                children: [
                  const AnimatedGifIcon(
                    AppGifIcons.music,
                    size: 28,
                    fallbackIcon: Icons.music_note_rounded,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Relaxing Sounds', style: theme.textTheme.titleLarge),
                        Text(
                          'All 25 StoryPad & cozy ambient sounds',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  if (soundState.hasActiveTracks) ...[
                    IconButton(
                      icon: Icon(
                        soundState.isPlaying
                            ? Icons.pause_circle_filled_rounded
                            : Icons.play_circle_filled_rounded,
                        size: 32,
                        color: theme.colorScheme.primary,
                      ),
                      tooltip: soundState.isPlaying ? 'Pause' : 'Play',
                      onPressed: notifier.togglePlayPause,
                    ),
                    IconButton(
                      icon: const Icon(Icons.stop_circle_outlined),
                      tooltip: 'Stop All',
                      onPressed: notifier.stopAll,
                    ),
                  ],
                ],
              ),
            ),

            // Timer & Save Mix controls
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _TimerChip(
                      label: soundState.remainingTimer == null
                          ? 'Timer: Off'
                          : 'Timer: ${_formatDuration(soundState.remainingTimer!)}',
                      isActive: soundState.remainingTimer != null,
                      onTap: () => _pickTimer(
                        context,
                        notifier,
                        soundState.remainingTimer,
                      ),
                    ),
                    if (soundState.hasActiveTracks)
                      ActionChip(
                        avatar: const Icon(Icons.bookmark_add_outlined, size: 18),
                        label: const Text('Save Mix'),
                        onPressed: () => _promptSaveMix(context, notifier),
                      ),
                  ],
                ),
              ),
            ),

            if (soundState.errorMessage != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                child: Text(
                  soundState.errorMessage!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ),

            const SizedBox(height: 8),
            const TabBar(
              tabs: [
                Tab(text: 'Sounds'),
                Tab(text: 'Sound Mixes'),
              ],
            ),

            Expanded(
              child: TabBarView(
                children: [
                  _SoundsTab(soundState: soundState, notifier: notifier),
                  _MixesTab(soundState: soundState, notifier: notifier),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  ),
),
);
  }

  String _formatDuration(Duration d) {
    final mins = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final secs = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (d.inHours > 0) return '${d.inHours}:$mins:$secs';
    return '$mins:$secs';
  }

  Future<void> _pickTimer(
    BuildContext context,
    RelaxSoundsNotifier notifier,
    Duration? current,
  ) async {
    final choice = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.timer_off_outlined),
              title: const Text('Turn Off Timer'),
              onTap: () => Navigator.pop(ctx, 0),
            ),
            for (final mins in const [15, 30, 45, 60])
              ListTile(
                leading: const Icon(Icons.timer_outlined),
                title: Text('$mins minutes'),
                onTap: () => Navigator.pop(ctx, mins),
              ),
          ],
        ),
      ),
    );
    if (choice == null) return;
    notifier.setTimer(choice == 0 ? null : Duration(minutes: choice));
  }

  Future<void> _promptSaveMix(
    BuildContext context,
    RelaxSoundsNotifier notifier,
  ) async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Save Sound Mix'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'e.g., Piano & Light Rain',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name != null && name.trim().isNotEmpty) {
      await notifier.saveCurrentMix(name);
    }
  }
}

class _SoundsTab extends StatelessWidget {
  const _SoundsTab({
    required this.soundState,
    required this.notifier,
  });

  final RelaxSoundsState soundState;
  final RelaxSoundsNotifier notifier;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: [
        if (soundState.hasActiveTracks) ...[
          Text('Active Mix', style: theme.textTheme.labelLarge),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Column(
                children: [
                  for (final entry in soundState.activeVolumes.entries)
                    if (RelaxSoundTrack.fromId(entry.key) case final track?)
                      Row(
                        children: [
                          Image.asset(
                            _iconAssetForTrack(track),
                            width: 22,
                            height: 22,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(width: 10),
                          SizedBox(
                            width: 112,
                            child: Text(
                              track.label,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyMedium,
                            ),
                          ),
                          Expanded(
                            child: Slider(
                              value: entry.value,
                              min: 0.05,
                              max: 1.0,
                              onChanged: (v) => notifier.setVolume(track.id, v),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close, size: 18),
                            onPressed: () => notifier.toggleTrack(track),
                          ),
                        ],
                      ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
        ],

        for (final category in RelaxSoundCategory.values) ...[
          const SizedBox(height: 10),
          Text(category.label, style: theme.textTheme.labelLarge),
          const SizedBox(height: 10),
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 1.02,
            children: [
              for (final track in RelaxSoundTrack.values
                  .where((t) => t.category == category))
                _SoundTile(
                  track: track,
                  isSelected: soundState.activeVolumes.containsKey(track.id),
                  isDownloading:
                      soundState.downloadingTrackIds.contains(track.id),
                  isCached: soundState.cachedTrackIds.contains(track.id),
                  onTap: () => notifier.toggleTrack(track),
                ),
            ],
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

class _MixesTab extends StatelessWidget {
  const _MixesTab({
    required this.soundState,
    required this.notifier,
  });

  final RelaxSoundsState soundState;
  final RelaxSoundsNotifier notifier;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (soundState.savedMixes.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Layer 2 or more sounds in the Sounds tab and tap "Save Mix" to keep your favorite atmosphere.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium,
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
      itemCount: soundState.savedMixes.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final mix = soundState.savedMixes[index];
        final tracks = mix.volumesByTrackId.keys
            .map(RelaxSoundTrack.fromId)
            .whereType<RelaxSoundTrack>()
            .toList();
        final labels = tracks.map((t) => t.label).join(' · ');

        final isDark = theme.brightness == Brightness.dark;

        return ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
            child: Container(
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.05)
                    : Colors.white.withValues(alpha: 0.70),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.10)
                      : Colors.white.withValues(alpha: 0.85),
                  width: 1.1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.30 : 0.06),
                    blurRadius: 6,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: ListTile(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            leading: AnimatedGifIcon(
              tracks.isNotEmpty
                  ? _iconAssetForTrack(tracks.first)
                  : AppGifIcons.music,
              size: 30,
              fallbackIcon: Icons.music_note_rounded,
            ),
            title: Text(
              mix.name,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            subtitle: Text(
              labels,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: mix.id.startsWith('preset_')
                ? IconButton(
                    icon: const Icon(Icons.play_arrow_rounded),
                    onPressed: () => notifier.applyMix(mix),
                  )
                : IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => notifier.deleteMix(mix.id),
                  ),
            onTap: () => notifier.applyMix(mix),
          ),
        ),
          ),
        );
      },
    );
  }
}

class _TimerChip extends StatelessWidget {
  const _TimerChip({
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  final String label;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      avatar: Icon(
        isActive ? Icons.timer : Icons.timer_outlined,
        size: 18,
      ),
      label: Text(label),
      onPressed: onTap,
    );
  }
}

class _SoundTile extends StatelessWidget {
  const _SoundTile({
    required this.track,
    required this.isSelected,
    required this.isDownloading,
    required this.isCached,
    required this.onTap,
  });

  final RelaxSoundTrack track;
  final bool isSelected;
  final bool isDownloading;
  final bool isCached;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bgColor = isSelected
        ? theme.colorScheme.primary.withValues(alpha: isDark ? 0.35 : 0.20)
        : (isDark
            ? Colors.white.withValues(alpha: 0.05)
            : Colors.white.withValues(alpha: 0.70));
    final borderColor = isSelected
        ? theme.colorScheme.primary
        : (isDark
            ? Colors.white.withValues(alpha: 0.10)
            : Colors.white.withValues(alpha: 0.85));

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: bgColor,
          border: Border.all(
            color: borderColor,
            width: isSelected ? 1.6 : 1.1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.30 : 0.06),
              blurRadius: 6,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Stack(
          children: [
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AnimatedGifIcon(
                    _iconAssetForTrack(track),
                    size: 34,
                    fallbackIcon: Icons.graphic_eq_rounded,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    track.label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight:
                          isSelected ? FontWeight.bold : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            if (isDownloading)
              const Positioned(
                top: 2,
                right: 2,
                child: SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              )
            else if (!isCached && !isSelected)
              Positioned(
                top: 2,
                right: 2,
                child: Icon(
                  Icons.cloud_download_outlined,
                  size: 14,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

String _iconAssetForTrack(RelaxSoundTrack track) => switch (track) {
      RelaxSoundTrack.acousticGuitar => AppGifIcons.electricGuitar,
      RelaxSoundTrack.serenePiano => AppGifIcons.piano,
      RelaxSoundTrack.sereneMoments => AppGifIcons.sereneMoments,
      RelaxSoundTrack.musicBox => AppGifIcons.musicBox,
      RelaxSoundTrack.lightRain => AppGifIcons.lightRain,
      RelaxSoundTrack.rainOnWindow => AppGifIcons.rainOnWindow,
      RelaxSoundTrack.heavyRain => AppGifIcons.heavyRain,
      RelaxSoundTrack.thunder => AppGifIcons.thunder,
      RelaxSoundTrack.oceanWaves => AppGifIcons.oceanWaves,
      RelaxSoundTrack.riverStream => AppGifIcons.river,
      RelaxSoundTrack.droplets => AppGifIcons.drop,
      RelaxSoundTrack.bubbles => AppGifIcons.bubbles,
      RelaxSoundTrack.nightCrickets => AppGifIcons.cricket,
      RelaxSoundTrack.cicada => 'assets/custom_icons/cicada.png',
      RelaxSoundTrack.frogs => AppGifIcons.frog,
      RelaxSoundTrack.forestBirds => AppGifIcons.forestBirds,
      RelaxSoundTrack.seagulls => AppGifIcons.seagull,
      RelaxSoundTrack.windChime => AppGifIcons.windChime,
      RelaxSoundTrack.bambooWindchime => AppGifIcons.bamboo,
      RelaxSoundTrack.singingBowl => AppGifIcons.singingBowl,
      RelaxSoundTrack.tickingClock => AppGifIcons.tickingClock,
      RelaxSoundTrack.campfire => AppGifIcons.campfire,
      RelaxSoundTrack.cafe => AppGifIcons.coffeeShop,
      RelaxSoundTrack.heartbeat => AppGifIcons.heartbeat,
      RelaxSoundTrack.typing => AppGifIcons.typing,
    };
