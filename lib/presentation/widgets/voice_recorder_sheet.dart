import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/duration_format.dart';
import '../controllers/voice_recorder_controller.dart';
import '../providers/audio_providers.dart';

/// Bottom sheet modal for recording voice notes (spec §25).
/// Start → live stopwatch ticker → pause / resume / cancel / save.
class VoiceRecorderSheet extends ConsumerStatefulWidget {
  const VoiceRecorderSheet({super.key});

  @override
  ConsumerState<VoiceRecorderSheet> createState() =>
      _VoiceRecorderSheetState();
}

class _VoiceRecorderSheetState extends ConsumerState<VoiceRecorderSheet> {
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _startRecording());
  }

  Future<void> _startRecording() async {
    final controller = ref.read(voiceRecorderControllerProvider);
    final started = await controller.start();
    if (!started && mounted) {
      setState(() {
        _error = 'Microphone permission was denied or recording failed.';
      });
    }
  }

  Future<void> _save() async {
    final controller = ref.read(voiceRecorderControllerProvider);
    final recorded = await controller.stop();
    if (mounted) {
      Navigator.of(context).pop(recorded);
    }
  }

  Future<void> _cancel() async {
    final controller = ref.read(voiceRecorderControllerProvider);
    await controller.cancel();
    if (mounted) {
      Navigator.of(context).pop(null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final controller = ref.watch(voiceRecorderControllerProvider);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Record Voice Note',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 24),
            if (_error != null) ...[
              Icon(Icons.error_outline,
                  size: 40, color: theme.colorScheme.error),
              const SizedBox(height: 12),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: TextStyle(color: theme.colorScheme.error),
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(null),
                child: const Text('Close'),
              ),
            ] else ...[
              AnimatedBuilder(
                animation: controller,
                builder: (context, _) {
                  final isPaused = controller.state == RecorderState.paused;
                  final timeStr =
                      DurationFormat.mmssFromDuration(controller.elapsed);

                  return Column(
                    children: [
                      Container(
                        width: 80,
                        height: 80,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isPaused
                              ? theme.colorScheme.surfaceContainerHighest
                              : theme.colorScheme.primaryContainer,
                        ),
                        child: Icon(
                          Icons.mic,
                          size: 38,
                          color: isPaused
                              ? theme.colorScheme.onSurfaceVariant
                              : theme.colorScheme.primary,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        timeStr,
                        style: theme.textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        isPaused ? 'Paused' : 'Recording…',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: isPaused
                              ? theme.colorScheme.outline
                              : theme.colorScheme.primary,
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 32),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  IconButton.outlined(
                    tooltip: 'Cancel recording',
                    icon: const Icon(Icons.close),
                    onPressed: _cancel,
                  ),
                  AnimatedBuilder(
                    animation: controller,
                    builder: (context, _) {
                      final isPaused =
                          controller.state == RecorderState.paused;
                      return IconButton.filledTonal(
                        tooltip: isPaused ? 'Resume' : 'Pause',
                        icon: Icon(isPaused
                            ? Icons.play_arrow
                            : Icons.pause),
                        onPressed: isPaused
                            ? controller.resume
                            : controller.pause,
                      );
                    },
                  ),
                  FilledButton.icon(
                    onPressed: _save,
                    icon: const Icon(Icons.check),
                    label: const Text('Save'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
