import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/routing/navigation_extensions.dart';
import '../../../domain/entities/diary_entry.dart';
import '../../../domain/entities/mood.dart';
import '../../../presentation/providers/diary_providers.dart';
import '../../../presentation/providers/diary_screen_providers.dart';
import '../../../services/ai/tools/time_mirror_service.dart';
import '../../engine/candlelight_engine.dart';
import '../../providers/analysis_providers.dart';
import '../../widgets/ai_status_banner.dart';
import '../../widgets/offline_feature_card.dart';

/// Screen allowing the user to converse with their past self from historical entries,
/// with Safina acting as an empathetic mediator.
class TimeMirrorScreen extends ConsumerStatefulWidget {
  const TimeMirrorScreen({super.key});

  @override
  ConsumerState<TimeMirrorScreen> createState() => _TimeMirrorScreenState();
}

class _TimeMirrorScreenState extends ConsumerState<TimeMirrorScreen> {
  DiaryEntry? _selectedEntry;
  final TextEditingController _presentThoughtController = TextEditingController();
  TimeMirrorSession? _activeSession;
  bool _isSynthesizing = false;

  @override
  void dispose() {
    _presentThoughtController.dispose();
    super.dispose();
  }

  Future<void> _startSession(DiaryEntry entry) async {
    setState(() {
      _selectedEntry = entry;
      _isSynthesizing = true;
    });

    try {
      final isOnline = await checkRealInternetConnection();
      if (!isOnline) {
        throw const OfflineFeatureException('Time Mirror');
      }

      final aiService = await ref.read(safinaAIServiceProvider.future);
      final service = TimeMirrorService(aiService);

      final session = await service.initiateSession(
        pastEntry: entry,
        presentThoughts: _presentThoughtController.text.trim(),
      ).timeout(
        const Duration(seconds: 15),
        onTimeout: () => throw const OfflineFeatureException('Time Mirror'),
      );

      if (mounted) {
        setState(() {
          _activeSession = session;
          _isSynthesizing = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSynthesizing = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is OfflineFeatureException
                  ? e.toString()
                  : 'Time Mirror error: ${e.toString()}',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final entriesAsync = ref.watch(diaryEntriesStreamProvider);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const AppBackButton(),
        title: const Text('🪞 Time Mirror — Past Self Dialogue'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Color(0xFFD4AF37)),
            tooltip: _selectedEntry != null ? 'Re-mediate with Safina' : 'Refresh Entries',
            onPressed: () {
              if (_selectedEntry != null && !_isSynthesizing) {
                _startSession(_selectedEntry!);
              } else if (_selectedEntry == null) {
                ref.invalidate(allEntriesProvider);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Entries refreshed'),
                    duration: Duration(milliseconds: 900),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            },
          ),
        ],
      ),
      body: CandlelightOverlay(
        config: AtmosphereConfig.presets[0],
        enabled: isDark,
        child: SafeArea(
          child: entriesAsync.when(
            loading: () => const Center(
              child: CircularProgressIndicator(color: Color(0xFFD4AF37)),
            ),
            error: (err, _) => Center(
              child: Text(
                'Error loading diary entries: $err',
                style: const TextStyle(color: Color(0xFFEF4444)),
              ),
            ),
            data: (List<DiaryEntry> entries) {
              if (entries.isEmpty) {
                return Center(
                  child: Text(
                    'Write historical entries first to begin time mirror dialogue.',
                    style: TextStyle(
                      color: isDark ? const Color(0xFFA8A29E) : theme.textTheme.bodySmall?.color,
                    ),
                  ),
                );
              }

              if (_isSynthesizing) {
                return Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(color: Color(0xFFD4AF37)),
                      const SizedBox(height: 16),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 24),
                        child: Text(
                          'Safina is bridging the horizon between your past & present...',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Color(0xFFD4AF37),
                            fontFamily: 'CrimsonPro',
                            fontSize: 16,
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.close),
                        label: const Text('Cancel'),
                        onPressed: () {
                          setState(() {
                            _isSynthesizing = false;
                          });
                        },
                      ),
                    ],
                  ),
                );
              }

              if (_activeSession != null) {
                return _buildDialogueView(_activeSession!, isDark, theme);
              }

              return _buildEntryPickerView(entries, isDark, theme);
            },
          ),
        ),
      ),
    );
  }

  Widget _buildEntryPickerView(List<DiaryEntry> entries, bool isDark, ThemeData theme) {
    final moods = ref.watch(displayMoodsProvider).value ?? const <Mood>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: Text(
            'SELECT A MOMENT IN TIME TO CONVERSE WITH:',
            style: TextStyle(
              color: isDark ? const Color(0xFFD4AF37) : const Color(0xFFB45309),
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
              fontSize: 12,
            ),
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: entries.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final entry = entries[index];
              final d = entry.entryDate;
              final dateStr = '${d.day}/${d.month}/${d.year}';
              final preview = entry.plainTextContent.length > 90
                  ? '${entry.plainTextContent.substring(0, 90)}...'
                  : entry.plainTextContent;
              final mood = entry.moodId != null
                  ? moods.where((m) => m.id == entry.moodId).firstOrNull
                  : null;

              final cardBg = isDark ? const Color(0xFF292524) : theme.cardColor;
              final borderColor = isDark ? const Color(0xFF44403C) : theme.dividerColor;

              return InkWell(
                onTap: () => _startSession(entry),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: borderColor),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.04),
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Text(
                              dateStr,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: isDark ? const Color(0xFFD4AF37) : const Color(0xFFB45309),
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          if (mood != null)
                            Text(
                              '${mood.icon} ${mood.name}',
                              style: TextStyle(
                                color: isDark ? const Color(0xFFA8A29E) : theme.textTheme.bodySmall?.color,
                                fontSize: 12,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        preview.isNotEmpty ? preview : '(Empty entry)',
                        style: TextStyle(
                          color: isDark ? const Color(0xFFE7E5E4) : (theme.textTheme.bodyMedium?.color ?? Colors.black87),
                          fontSize: 13,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildDialogueView(TimeMirrorSession session, bool isDark, ThemeData theme) {
    final cardBg = isDark ? const Color(0xFF292524) : theme.cardColor;
    final borderColor = isDark ? const Color(0xFF44403C) : theme.dividerColor;
    final textColor = isDark ? const Color(0xFFFFF8E7) : (theme.textTheme.bodyMedium?.color ?? Colors.black87);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // AI Status Banner
          AIStatusBanner(
            isAIGenerated: session.isAIGenerated,
            featureName: 'Time Mirror Dialogue',
            onRefresh: () => _startSession(session.historicalEntry),
          ),

          // Return to entries button
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => setState(() => _activeSession = null),
              icon: const Icon(Icons.arrow_back, color: Color(0xFFD4AF37), size: 16),
              label: const Text('Pick Another Date', style: TextStyle(color: Color(0xFFD4AF37))),
            ),
          ),
          const SizedBox(height: 10),

          // Historical Context Banner
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isDark
                  ? const Color(0xFF451A03).withValues(alpha: 0.6)
                  : const Color(0xFFFEF3C7).withValues(alpha: 0.8),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isDark ? const Color(0xFF92400E) : const Color(0xFFD97706),
              ),
            ),
            child: Text(
              session.historicalContextSummary,
              style: TextStyle(
                color: isDark ? const Color(0xFFFDE68A) : const Color(0xFF92400E),
                fontSize: 13,
                height: 1.4,
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Dialogue items
          for (final turn in session.dialogue) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: turn.isPastSelf
                    ? cardBg
                    : (isDark ? const Color(0xFF1E293B) : const Color(0xFFF0FDF4)),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: turn.isPastSelf
                      ? (isDark ? const Color(0xFF78350F) : const Color(0xFFD4AF37))
                      : (isDark ? const Color(0xFF38BDF8).withValues(alpha: 0.4) : const Color(0xFF10B981)),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(turn.isPastSelf ? '🕰️' : '🌱', style: const TextStyle(fontSize: 16)),
                      const SizedBox(width: 8),
                      Text(
                        turn.speakerName,
                        style: TextStyle(
                          color: turn.isPastSelf
                              ? (isDark ? const Color(0xFFD4AF37) : const Color(0xFFB45309))
                              : (isDark ? const Color(0xFF38BDF8) : const Color(0xFF059669)),
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    turn.message,
                    style: TextStyle(color: textColor, height: 1.45),
                  ),
                ],
              ),
            ),
          ],

          // Safina Mediation Box
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1C1917) : cardBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFD4AF37).withValues(alpha: 0.7)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.05),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Text('✨', style: TextStyle(fontSize: 18)),
                        const SizedBox(width: 8),
                        Text(
                          'Safina’s Perspective',
                          style: TextStyle(
                            color: isDark ? const Color(0xFFD4AF37) : const Color(0xFFB45309),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    if (session.isAIGenerated)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFFD4AF37).withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: const Color(0xFFD4AF37).withValues(alpha: 0.6),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.auto_awesome, color: Color(0xFFD4AF37), size: 11),
                            const SizedBox(width: 4),
                            Text(
                              'AI Mediated',
                              style: TextStyle(
                                color: isDark ? const Color(0xFFFFF8E7) : const Color(0xFF92400E),
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  session.safinaMediation,
                  style: TextStyle(
                    color: isDark ? const Color(0xFFE7E5E4) : (theme.textTheme.bodyMedium?.color ?? Colors.black87),
                    height: 1.5,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // User Present Thought Input Box
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Write to your past self today:',
                  style: TextStyle(
                    color: textColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _presentThoughtController,
                  maxLines: 3,
                  style: TextStyle(color: textColor),
                  decoration: InputDecoration(
                    hintText: 'Share what you have learned since that day...',
                    hintStyle: TextStyle(
                      color: isDark ? const Color(0xFF78716C) : theme.hintColor,
                      fontSize: 13,
                    ),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerRight,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isDark ? const Color(0xFF78350F) : const Color(0xFFD4AF37),
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () => _startSession(session.historicalEntry),
                    icon: const Icon(Icons.send, size: 16),
                    label: const Text('Update Dialogue with Safina'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
