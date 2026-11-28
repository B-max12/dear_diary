import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/routing/navigation_extensions.dart';
import '../../../core/routing/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../services/ai/analysis/sunday_summary_generator.dart';
import '../../providers/sunday_summary_providers.dart';
import '../../widgets/ai_status_banner.dart';
import '../../widgets/app_loading.dart';
import '../../widgets/offline_feature_card.dart';

class SundaySummaryScreen extends ConsumerWidget {
  const SundaySummaryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reportAsync = ref.watch(sundaySummaryReportProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: const Text('The Sunday Summary'),
        actions: [
          IconButton(
            icon: const Icon(Icons.share_outlined),
            tooltip: 'Share Broadsheet',
            onPressed: () {
              final report = reportAsync.value;
              if (report != null) {
                _copyReportToClipboard(context, report);
              }
            },
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Regenerate Summary',
            onPressed: () {
              ref.invalidate(sundaySummaryReportProvider);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Regenerating Sunday Summary...'),
                  duration: Duration(milliseconds: 1000),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: reportAsync.when(
          data: (report) => RefreshIndicator(
            onRefresh: () async => ref.invalidate(sundaySummaryReportProvider),
            child: Scrollbar(
              thumbVisibility: true,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AIStatusBanner(
                  isAIGenerated: report.isAIGenerated,
                  featureName: 'The Sunday Summary',
                  onRefresh: () => ref.invalidate(sundaySummaryReportProvider),
                ),
                // Vintage Broadsheet Masthead
                Center(
                  child: Column(
                    children: [
                      Text(
                        'THE SUNDAY SUMMARY',
                        style: TextStyle(
                          fontFamily: 'serif',
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 2.5,
                          color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(width: 40, height: 1, color: isDark ? Colors.white30 : Colors.black26),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            child: Text(
                              'WEEKLY EDITORIAL DIGEST & CHRONICLE',
                              style: TextStyle(
                                fontSize: 9,
                                letterSpacing: 1.5,
                                fontWeight: FontWeight.w600,
                                color: isDark ? Colors.grey[400] : Colors.grey[600],
                              ),
                            ),
                          ),
                          Container(width: 40, height: 1, color: isDark ? Colors.white30 : Colors.black26),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${report.totalEntriesWritten} Reflections • ${report.totalWordsWritten} Words Pen'
                        'ned',
                        style: TextStyle(
                          fontSize: 12,
                          fontStyle: FontStyle.italic,
                          color: isDark ? Colors.grey[400] : Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Divider(thickness: 2, color: isDark ? AppColors.darkBorder : AppColors.border),
                const SizedBox(height: 16),

                // Lead Headline
                Text(
                  report.headline,
                  style: TextStyle(
                    fontFamily: 'serif',
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    height: 1.25,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 14),

                // Editorial Overview
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkSurface : AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isDark ? AppColors.darkBorder : AppColors.border,
                    ),
                  ),
                  child: Text(
                    report.editorialOverview,
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.6,
                      color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // Emotional Arc Card
                if (report.emotionalArc.isNotEmpty)
                  _SectionCard(
                    title: 'Emotional Weather & Arc',
                    icon: '🌊',
                    content: Text(
                      report.emotionalArc,
                      style: const TextStyle(fontSize: 14, height: 1.5),
                    ),
                  ),

                // Golden Quote of the Week
                if (report.quoteOfTheWeek.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Theme.of(context).colorScheme.primary.withValues(alpha: 0.12),
                          Theme.of(context).colorScheme.primary.withValues(alpha: 0.04),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Text('✍️ ', style: TextStyle(fontSize: 16)),
                            Text(
                              'QUOTE OF THE WEEK',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1.2,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          '"${report.quoteOfTheWeek}"',
                          style: const TextStyle(
                            fontFamily: 'serif',
                            fontSize: 17,
                            fontStyle: FontStyle.italic,
                            height: 1.45,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                // Weekly Milestones
                if (report.weeklyMilestones.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  _SectionCard(
                    title: 'Weekly Milestones & Victories',
                    icon: '🏆',
                    content: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: report.weeklyMilestones
                          .map((m) => Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('• ', style: TextStyle(fontWeight: FontWeight.bold)),
                                    Expanded(
                                      child: Text(
                                        m,
                                        style: const TextStyle(fontSize: 13, height: 1.4),
                                      ),
                                    ),
                                  ],
                                ),
                              ))
                          .toList(),
                    ),
                  ),
                ],

                // Recurring Themes
                if (report.recurringThemes.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  _SectionCard(
                    title: 'Recurring Thoughts & Inquiries',
                    icon: '💭',
                    content: Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: report.recurringThemes
                          .map((theme) => Chip(
                                label: Text(theme, style: const TextStyle(fontSize: 12)),
                                padding: EdgeInsets.zero,
                              ))
                          .toList(),
                    ),
                  ),
                ],

                // Gratitude Anthology
                if (report.gratitudeHighlights.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  _SectionCard(
                    title: 'Gratitude Anthology',
                    icon: '✨',
                    content: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: report.gratitudeHighlights
                          .map((g) => Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('💛 ', style: TextStyle(fontSize: 12)),
                                    Expanded(
                                      child: Text(
                                        g,
                                        style: const TextStyle(fontSize: 13, height: 1.4),
                                      ),
                                    ),
                                  ],
                                ),
                              ))
                          .toList(),
                    ),
                  ),
                ],

                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
      loading: () => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AppLoading(),
            const SizedBox(height: 16),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                'Safina is curating your Sunday Summary...',
                textAlign: TextAlign.center,
                style: TextStyle(fontStyle: FontStyle.italic, fontSize: 13),
              ),
            ),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              icon: const Icon(Icons.arrow_back),
              label: const Text('Go Back'),
              onPressed: () => context.safePop(RouteNames.analysis),
            ),
          ],
        ),
      ),
      error: (err, _) {
        return OfflineFeatureCard(
          featureName: 'The Sunday Summary',
          onRetry: () => ref.invalidate(sundaySummaryReportProvider),
          onBack: () => context.safePop(RouteNames.analysis),
        );
      },
    ),
  ),
);
}

  void _copyReportToClipboard(BuildContext context, SundaySummaryReport report) {
    final text = '''
📰 THE SUNDAY SUMMARY
${report.headline}

${report.editorialOverview}

🌊 Emotional Arc:
${report.emotionalArc}

✍️ Quote of the Week:
"${report.quoteOfTheWeek}"

🏆 Milestones:
${report.weeklyMilestones.map((m) => '- $m').join('\n')}

✨ Gratitude:
${report.gratitudeHighlights.map((g) => '- $g').join('\n')}
''';

    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Sunday Summary copied to clipboard!')),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.icon,
    required this.content,
  });

  final String title;
  final String icon;
  final Widget content;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(icon, style: const TextStyle(fontSize: 16)),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          content,
        ],
      ),
    );
  }
}
