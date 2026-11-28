import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/navigation_extensions.dart';
import '../../../core/routing/route_names.dart';
import '../../../core/utils/date_format.dart';
import '../../../domain/entities/diary_analysis.dart';
import '../../../services/ai/analysis/diary_analyzer.dart';
import '../../providers/analysis_providers.dart';
import '../../widgets/app_error.dart';
import '../../widgets/app_loading.dart';
import '../../widgets/empty_state.dart';

/// Screen displaying AI diary analysis (daily/weekly/monthly/history)
/// with conservative observations and cached summaries (spec Task 20).
class AnalysisScreen extends ConsumerStatefulWidget {
  const AnalysisScreen({super.key});

  @override
  ConsumerState<AnalysisScreen> createState() => _AnalysisScreenState();
}

class _AnalysisScreenState extends ConsumerState<AnalysisScreen> {
  bool _showHistory = false;
  bool _regenerating = false;

  Future<void> _regenerate() async {
    setState(() => _regenerating = true);
    final selection = ref.read(analysisPeriodSelectionProvider);
    final analyzer = await ref.read(diaryAnalyzerProvider.future);
    final now = DateTime.now();

    final req = switch (selection) {
      AnalysisPeriodSelection.daily => AnalysisRequest(
          type: AnalysisPeriod.daily,
          periodStart: DateTime(now.year, now.month, now.day),
          periodEnd: DateTime(now.year, now.month, now.day),
          forceRegenerate: true,
        ),
      AnalysisPeriodSelection.weekly => AnalysisRequest(
          type: AnalysisPeriod.weekly,
          periodStart: DateTime(now.year, now.month, now.day)
              .subtract(Duration(days: now.weekday - 1)),
          periodEnd: DateTime(now.year, now.month, now.day)
              .subtract(Duration(days: now.weekday - 1))
              .add(const Duration(days: 6)),
          forceRegenerate: true,
        ),
      AnalysisPeriodSelection.monthly => AnalysisRequest(
          type: AnalysisPeriod.monthly,
          periodStart: DateTime(now.year, now.month),
          periodEnd: DateTime(now.year, now.month + 1, 0),
          forceRegenerate: true,
        ),
    };

    await analyzer.analyze(req);
    ref.invalidate(analysisResultProvider);
    if (mounted) setState(() => _regenerating = false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selection = ref.watch(analysisPeriodSelectionProvider);

    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: const Text('AI Analysis'),
        actions: [
          IconButton(
            icon: const Icon(Icons.newspaper_rounded),
            tooltip: 'The Sunday Summary',
            onPressed: () => context.push(RouteNames.sundaySummary),
          ),
          IconButton(
            icon: const Icon(Icons.people_alt_outlined),
            tooltip: 'Circle of Trust (@Mentions)',
            onPressed: () => context.push(RouteNames.relationships),
          ),
          IconButton(
            icon: const Icon(Icons.insights_rounded),
            tooltip: 'Mood Intelligence',
            onPressed: () => context.push(RouteNames.moodIntelligence),
          ),
          if (!_showHistory)
            IconButton(
              icon: _regenerating
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh),
              tooltip: 'Regenerate analysis',
              onPressed: _regenerating ? null : _regenerate,
            ),
          IconButton(
            icon: Icon(_showHistory ? Icons.analytics_outlined : Icons.history),
            tooltip: _showHistory ? 'Current analysis' : 'Analysis history',
            onPressed: () => setState(() => _showHistory = !_showHistory),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              child: SegmentedButton<AnalysisPeriodSelection>(
                segments: const [
                  ButtonSegment(
                    value: AnalysisPeriodSelection.daily,
                    label: Text('Today'),
                  ),
                  ButtonSegment(
                    value: AnalysisPeriodSelection.weekly,
                    label: Text('This Week'),
                  ),
                  ButtonSegment(
                    value: AnalysisPeriodSelection.monthly,
                    label: Text('This Month'),
                  ),
                ],
                selected: {selection},
                onSelectionChanged: (val) {
                  ref
                      .read(analysisPeriodSelectionProvider.notifier)
                      .setSelection(val.first);
                },
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: _showHistory
                  ? _buildHistoryList(ref)
                  : _buildCurrentAnalysis(theme),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCurrentAnalysis(ThemeData theme) {
    final asyncResult = ref.watch(analysisResultProvider);

    return asyncResult.when(
      loading: () => const AppLoading(),
      error: (err, _) => AppError(
        message: "Couldn't load analysis: $err",
        onRetry: () => ref.invalidate(analysisResultProvider),
      ),
      data: (AnalysisResult result) => switch (result) {
        AnalysisNotConfigured(:final message) => EmptyState(
            icon: Icons.auto_awesome_outlined,
            message: message,
            actionLabel: 'Configure AI',
            onAction: () => context.push(RouteNames.aiSettings),
          ),
        AnalysisNoEntries(:final message) => EmptyState(
            icon: Icons.menu_book_outlined,
            message: message,
          ),
        AnalysisFailed(:final message) => AppError(
            message: message,
            onRetry: _regenerate,
          ),
        AnalysisCached(:final analysis) =>
          _buildAnalysisView(theme, analysis, isCached: true),
        AnalysisGenerated(:final analysis) =>
          _buildAnalysisView(theme, analysis, isCached: false),
      },
    );
  }

  Widget _buildAnalysisView(
    ThemeData theme,
    DiaryAnalysis analysis, {
    required bool isCached,
  }) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${DiaryDateFormat.shortDate(analysis.periodStart)} to ${DiaryDateFormat.shortDate(analysis.periodEnd)}',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            if (isCached)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Cached',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onPrimaryContainer,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),

        // ── Summary ───────────────────────────────────────────
        _buildSectionCard(
          theme: theme,
          icon: Icons.article_outlined,
          title: 'Executive Summary',
          child: Text(
            analysis.summary,
            style: theme.textTheme.bodyMedium?.copyWith(height: 1.6),
          ),
        ),
        const SizedBox(height: 14),

        // ── Recurring Topics ──────────────────────────────────
        if (analysis.recurringTopics.isNotEmpty) ...[
          _buildSectionCard(
            theme: theme,
            icon: Icons.tag,
            title: 'Recurring Themes',
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final topic in analysis.recurringTopics)
                  Chip(
                    label: Text(topic),
                    backgroundColor: theme.colorScheme.surfaceContainerHighest,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],

        // ── Important Memories ────────────────────────────────
        if (analysis.importantMemories.isNotEmpty) ...[
          _buildSectionCard(
            theme: theme,
            icon: Icons.star_outline,
            title: 'Key Memories & Moments',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final memory in analysis.importantMemories)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('• '),
                        Expanded(
                          child: Text(
                            memory,
                            style: theme.textTheme.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],

        // ── Mood & Emotional Observations ─────────────────────
        if (analysis.moodObservations.isNotEmpty) ...[
          _buildSectionCard(
            theme: theme,
            icon: Icons.sentiment_satisfied_outlined,
            title: 'Emotional Tone & Observations',
            child: Text(
              analysis.moodObservations,
              style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
            ),
          ),
          const SizedBox(height: 14),
        ],

        // ── Writing Patterns ──────────────────────────────────
        if (analysis.writingPatterns.isNotEmpty) ...[
          _buildSectionCard(
            theme: theme,
            icon: Icons.edit_note_outlined,
            title: 'Writing Patterns',
            child: Text(
              analysis.writingPatterns,
              style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
            ),
          ),
          const SizedBox(height: 14),
        ],

        // ── Questions to Think About ──────────────────────────
        if (analysis.questionsToThinkAbout.isNotEmpty) ...[
          _buildSectionCard(
            theme: theme,
            icon: Icons.psychology_outlined,
            title: 'Questions to Ponder',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final q in analysis.questionsToThinkAbout)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('💭 ', style: theme.textTheme.bodyMedium),
                        Expanded(
                          child: Text(
                            q,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildSectionCard({
    required ThemeData theme,
    required IconData icon,
    required String title,
    required Widget child,
  }) {
    return Card(
      elevation: 0,
      color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: theme.dividerColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 18, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Text(title, style: theme.textTheme.titleSmall),
              ],
            ),
            const SizedBox(height: 10),
            child,
          ],
        ),
      ),
    );
  }

  Widget _buildHistoryList(WidgetRef ref) {
    final allAsync = ref.watch(allAnalysesProvider);

    return allAsync.when(
      loading: () => const AppLoading(),
      error: (e, _) => AppError(
        message: "Couldn't load history: $e",
        onRetry: () => ref.invalidate(allAnalysesProvider),
      ),
      data: (analyses) {
        if (analyses.isEmpty) {
          return const EmptyState(
            icon: Icons.history_edu_outlined,
            message: 'No past analyses yet.',
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.all(20),
          itemCount: analyses.length,
          itemBuilder: (context, index) {
            final a = analyses[index];
            return Card(
              elevation: 0,
              margin: const EdgeInsets.only(bottom: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: Theme.of(context).dividerColor),
              ),
              child: ListTile(
                title: Text('${a.type.toUpperCase()} SUMMARY'),
                subtitle: Text(
                  '${DiaryDateFormat.shortDate(a.periodStart)} to ${DiaryDateFormat.shortDate(a.periodEnd)}\n${a.summary}',
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
                isThreeLine: true,
              ),
            );
          },
        );
      },
    );
  }
}
