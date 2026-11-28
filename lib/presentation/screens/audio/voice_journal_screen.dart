import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/utils/duration_format.dart';
import '../../../domain/entities/voice_entry_extra.dart';
import '../../../services/ai/analysis/voice_journal_transformer.dart';
import '../../../services/audio/audio_playback_service.dart';
import '../../controllers/voice_recorder_controller.dart';
import '../../providers/ai_providers.dart';
import '../../providers/audio_providers.dart';

/// Screen hosting Voice Journal Mode: dictating or speaking stream-of-consciousness thoughts
/// and transforming them via Safina AI into a structured, evocative diary entry.
class VoiceJournalScreen extends ConsumerStatefulWidget {
  const VoiceJournalScreen({super.key});

  @override
  ConsumerState<VoiceJournalScreen> createState() => _VoiceJournalScreenState();
}

class _VoiceJournalScreenState extends ConsumerState<VoiceJournalScreen> {
  final _transcriptController = TextEditingController();
  RecordedVoiceNote? _finishedNote;
  bool _isTransforming = false;
  StructuredVoiceEntry? _result;
  AudioPlaybackService? _playbackService;
  Duration _playbackDuration = Duration.zero;

  VoiceRecorderController get _controller =>
      ref.read(voiceRecorderControllerProvider);

  @override
  void dispose() {
    _transcriptController.dispose();
    _playbackService?.dispose();
    super.dispose();
  }

  Future<void> _toggleRecord() async {
    final c = _controller;

    if (c.state == RecorderState.idle) {
      // Discard previous recording playback
      await _playbackService?.dispose();
      _playbackService = null;
      setState(() {
        _finishedNote = null;
        _result = null;
      });

      final started = await c.start();
      if (!started && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Microphone permission required.')),
        );
      }
    } else if (c.state == RecorderState.recording) {
      await c.pause();
    } else if (c.state == RecorderState.paused) {
      await c.resume();
    }
  }

  Future<void> _stopRecord() async {
    final c = _controller;
    final note = await c.stop();
    if (note != null) {
      final playback = ref.read(audioPlaybackServiceFactoryProvider)();
      final dur = await playback.load(note.path);
      setState(() {
        _finishedNote = note;
        _playbackService = playback;
        _playbackDuration = dur ?? Duration(seconds: note.durationSeconds);
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Recording finished! (${DurationFormat.mmssFromDuration(Duration(seconds: note.durationSeconds))}) Save or transform below.',
            ),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } else {
      setState(() {
        _finishedNote = null;
      });
    }
  }

  void _saveDirectlyToDiary() {
    final note = _finishedNote;
    final now = DateTime.now();
    final defaultTitle = 'Voice Reflection ${DiaryDateFormat.friendly(now)}';
    final userText = _transcriptController.text.trim();
    final defaultContent = userText.isNotEmpty
        ? userText
        : '🎙️ Spoken voice note recorded on ${DiaryDateFormat.friendly(now)} (${note != null ? DurationFormat.mmssFromDuration(Duration(seconds: note.durationSeconds)) : ""}).';

    context.push(
      RouteNames.diaryNew,
      extra: VoiceEntryExtra(
        title: defaultTitle,
        content: defaultContent,
        moodNameHint: 'Peaceful',
        audioPath: note?.path,
      ),
    );
  }

  Future<void> _transformToDiary() async {
    final text = _transcriptController.text.trim();
    if (text.isEmpty && _finishedNote == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Speak or type your thoughts before transforming.'),
        ),
      );
      return;
    }

    setState(() => _isTransforming = true);

    dynamic aiService;
    try {
      aiService = ref.read(aiServiceProvider).value;
    } catch (_) {
      aiService = null;
    }

    final transformer = VoiceJournalTransformer(aiService);
    final now = DateTime.now();
    final rawPrompt = text.isNotEmpty
        ? text
        : 'Voice journal recorded on ${DiaryDateFormat.friendly(now)}. '
            'Duration: ${_finishedNote?.durationSeconds ?? 0} seconds. '
            'Expressing personal thoughts, reflections, and emotional state.';

    final structured = await transformer.transform(
      rawTranscript: rawPrompt,
      date: now,
    );

    if (mounted) {
      setState(() {
        _result = structured;
        _isTransforming = false;
      });
    }
  }

  void _openAndSaveTransformed() {
    if (_result == null) return;
    final res = _result!;

    final contentBuf = StringBuffer(res.content);
    if (res.takeaways.isNotEmpty) {
      contentBuf.writeln('\n\nKey Takeaways:');
      for (final t in res.takeaways) {
        contentBuf.writeln('• $t');
      }
    }

    context.push(
      RouteNames.diaryNew,
      extra: VoiceEntryExtra(
        title: res.title,
        content: contentBuf.toString(),
        moodNameHint: res.detectedMood,
        categoryNameHint: res.suggestedCategory,
        audioPath: _finishedNote?.path,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final recorder = ref.watch(voiceRecorderControllerProvider);
    final isRecording = recorder.state == RecorderState.recording;
    final elapsed = recorder.elapsed;
    final minutes = elapsed.inMinutes.toString().padLeft(2, '0');
    final seconds = (elapsed.inSeconds % 60).toString().padLeft(2, '0');

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Voice Journal Mode',
          style: TextStyle(fontFamily: 'serif', fontWeight: FontWeight.bold),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            // Studio Recording Card
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF26201B) : const Color(0xFFF9F5EC),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isDark ? const Color(0xFF4A3E34) : const Color(0xFFE2D6C5),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.06),
                    blurRadius: 10,
                  ),
                ],
              ),
              child: Column(
                children: [
                  // Timer
                  Text(
                    '$minutes:$seconds',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 36,
                      fontWeight: FontWeight.bold,
                      color: isRecording
                          ? const Color(0xFFDC2626)
                          : (isDark ? AppColors.darkTextPrimary : AppColors.textPrimary),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    isRecording
                        ? '🎙️ Listening to your thoughts...'
                        : recorder.state == RecorderState.paused
                            ? '⏸️ Paused. Tap mic to resume or tap Finish'
                            : _finishedNote != null
                                ? '✅ Recording ready'
                                : 'Tap mic to start speaking',
                    style: TextStyle(
                      fontSize: 13,
                      color: isDark ? Colors.grey[400] : Colors.grey[600],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Big Mic Button with glow ring
                  GestureDetector(
                    onTap: _toggleRecord,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        color: isRecording
                            ? const Color(0xFFDC2626)
                            : Theme.of(context).colorScheme.primary,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: (isRecording
                                    ? const Color(0xFFDC2626)
                                    : Theme.of(context).colorScheme.primary)
                                .withValues(alpha: isRecording ? 0.6 : 0.25),
                            blurRadius: isRecording ? 20 : 8,
                            spreadRadius: isRecording ? 4 : 0,
                          ),
                        ],
                      ),
                      child: Icon(
                        isRecording ? Icons.pause : Icons.mic,
                        color: isRecording
                            ? Colors.white
                            : Theme.of(context).colorScheme.onPrimary,
                        size: 38,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  if (recorder.isActive)
                    ElevatedButton.icon(
                      icon: const Icon(Icons.stop_circle_outlined, size: 20),
                      label: const Text('Finish Recording'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFDC2626),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: _stopRecord,
                    ),
                ],
              ),
            ),

            // ── Recording Ready Banner & Quick Action Buttons ──
            if (_finishedNote != null) ...[
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF2E241B) : const Color(0xFFFAF3E5),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: const Color(0xFFE5A93C).withValues(alpha: 0.5),
                    width: 1.2,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.check_circle, color: Color(0xFFD97706), size: 20),
                        const SizedBox(width: 8),
                        Text(
                          'Voice Recording Captured',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: isDark ? const Color(0xFFF0D5B0) : const Color(0xFF8B5E3C),
                          ),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE5A93C).withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            DurationFormat.mmssFromDuration(
                              Duration(seconds: _finishedNote!.durationSeconds),
                            ),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'monospace',
                              color: Color(0xFFD97706),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (_playbackService != null) ...[
                      const SizedBox(height: 12),
                      _VoicePlaybackRow(
                        playback: _playbackService!,
                        totalDuration: _playbackDuration,
                      ),
                    ],
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.bookmark_add_outlined, size: 18),
                            label: const Text('Save to Diary', style: TextStyle(fontSize: 12.5)),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            onPressed: _saveDirectlyToDiary,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton.icon(
                            icon: const Icon(Icons.auto_awesome, size: 18),
                            label: const Text('Transform AI', style: TextStyle(fontSize: 12.5)),
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFFD97706),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            onPressed: _isTransforming ? null : _transformToDiary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 24),

            // Transcript text area (allows speech-to-text or manual thoughts)
            Text(
              'Spoken Stream of Consciousness & Notes',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _transcriptController,
              maxLines: 4,
              decoration: InputDecoration(
                hintText:
                    'What did you talk about? Or type raw thoughts for Safina to polish...',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),

            const SizedBox(height: 16),

            // AI Transform Trigger
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                icon: _isTransforming
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Theme.of(context).colorScheme.onPrimary,
                        ),
                      )
                    : const Icon(Icons.auto_awesome),
                label: Text(
                  _isTransforming
                      ? 'Safina is crafting your entry...'
                      : '✨ Transform into Diary Entry',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  foregroundColor: Theme.of(context).colorScheme.onPrimary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: _isTransforming ? null : _transformToDiary,
              ),
            ),

            // Transformed Result Preview
            if (_result != null) ...[
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF2A231C) : const Color(0xFFFFFDF9),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: const Color(0xFFE5A93C).withValues(alpha: 0.5),
                    width: 1.5,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            _result!.title,
                            style: const TextStyle(
                              fontFamily: 'serif',
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color:
                                const Color(0xFFE5A93C).withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            'Mood: ${_result!.detectedMood}',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFFD97706),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 20),
                    Text(
                      _result!.content,
                      style: const TextStyle(
                        fontFamily: 'serif',
                        fontSize: 14.5,
                        height: 1.55,
                      ),
                    ),
                    if (_result!.takeaways.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Text(
                        'Key Takeaways:',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: isDark ? Colors.grey[300] : Colors.grey[700],
                        ),
                      ),
                      const SizedBox(height: 4),
                      ..._result!.takeaways.map((t) => Padding(
                            padding: const EdgeInsets.only(bottom: 2),
                            child: Row(
                              children: [
                                const Text('• ',
                                    style: TextStyle(
                                        color: Color(0xFFD97706),
                                        fontWeight: FontWeight.bold)),
                                Expanded(
                                  child: Text(
                                    t,
                                    style: const TextStyle(fontSize: 12.5),
                                  ),
                                ),
                              ],
                            ),
                          )),
                    ],
                    const SizedBox(height: 20),

                    // Open in Diary Editor
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        icon: const Icon(Icons.edit_note),
                        label: const Text('Open & Save in Diary Editor'),
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          backgroundColor: Theme.of(context).colorScheme.primary,
                          foregroundColor: Theme.of(context).colorScheme.onPrimary,
                        ),
                        onPressed: _openAndSaveTransformed,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _VoicePlaybackRow extends StatelessWidget {
  const _VoicePlaybackRow({
    required this.playback,
    required this.totalDuration,
  });

  final AudioPlaybackService playback;
  final Duration totalDuration;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<bool>(
      stream: playback.playingStream,
      initialData: false,
      builder: (context, playingSnap) {
        final isPlaying = playingSnap.data ?? false;
        return StreamBuilder<Duration>(
          stream: playback.positionStream,
          initialData: Duration.zero,
          builder: (context, posSnap) {
            final pos = posSnap.data ?? Duration.zero;
            final maxMs = totalDuration.inMilliseconds.toDouble();
            final curMs = pos.inMilliseconds.toDouble().clamp(0.0, maxMs > 0 ? maxMs : 1.0);

            return Row(
              children: [
                IconButton(
                  icon: Icon(
                    isPlaying ? Icons.pause_circle_filled : Icons.play_circle_fill,
                    color: const Color(0xFFD97706),
                    size: 32,
                  ),
                  onPressed: () {
                    if (isPlaying) {
                      playback.pause();
                    } else {
                      playback.play();
                    }
                  },
                ),
                Expanded(
                  child: Slider(
                    value: curMs,
                    min: 0,
                    max: maxMs > 0 ? maxMs : 1.0,
                    activeColor: const Color(0xFFD97706),
                    onChanged: (val) {
                      playback.seek(Duration(milliseconds: val.round()));
                    },
                  ),
                ),
                Text(
                  DurationFormat.mmssFromDuration(pos),
                  style: const TextStyle(fontSize: 11, fontFamily: 'monospace'),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
