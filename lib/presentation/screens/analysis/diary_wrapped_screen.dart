import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/routing/navigation_extensions.dart';
import '../../../core/routing/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../services/analysis/diary_wrapped_generator.dart';
import '../../providers/analysis_providers.dart';
import '../../widgets/offline_feature_card.dart';
import '../../widgets/wax_seal_badge.dart';

class DiaryWrappedScreen extends ConsumerStatefulWidget {
  const DiaryWrappedScreen({super.key, this.year});

  final int? year;

  @override
  ConsumerState<DiaryWrappedScreen> createState() => _DiaryWrappedScreenState();
}

class _DiaryWrappedScreenState extends ConsumerState<DiaryWrappedScreen> {
  late PageController _pageController;
  int _currentPage = 0;
  static const int _totalPages = 5;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final year = widget.year ?? DateTime.now().year;
    final wrappedAsync = ref.watch(diaryWrappedDataProvider(year));
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF191512) : const Color(0xFFF9F5EC),
      body: SafeArea(
        child: wrappedAsync.when(
          data: (wrapped) => _buildCarousel(context, wrapped, isDark),
          loading: () => Stack(
            children: [
              Align(
                alignment: Alignment.topLeft,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: IconButton(
                    icon: const Icon(Icons.arrow_back),
                    tooltip: 'Back',
                    onPressed: () => context.safePop(RouteNames.analysis),
                  ),
                ),
              ),
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircularProgressIndicator(color: Color(0xFFD97706)),
                    const SizedBox(height: 16),
                    Text(
                      'Safina is synthesizing your $year Diary Wrapped...',
                      style: TextStyle(
                        fontFamily: 'serif',
                        color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                        fontSize: 15,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          error: (err, _) => OfflineFeatureCard(
            featureName: 'Diary Wrapped',
            onRetry: () => ref.invalidate(diaryWrappedDataProvider(year)),
            onBack: () => context.safePop(RouteNames.analysis),
          ),
        ),
      ),
    );
  }

  Widget _buildCarousel(BuildContext context, DiaryWrappedData data, bool isDark) {
    final year = widget.year ?? DateTime.now().year;
    return Column(
      children: [
        // Progress Bars & Action Buttons
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              ...List.generate(_totalPages, (i) {
                return Expanded(
                  child: Container(
                    height: 3.5,
                    margin: const EdgeInsets.symmetric(horizontal: 2.5),
                    decoration: BoxDecoration(
                      color: i <= _currentPage
                          ? const Color(0xFFD97706)
                          : (isDark ? Colors.white24 : Colors.black12),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                );
              }),
              const SizedBox(width: 4),
              IconButton(
                icon: const Icon(Icons.refresh, size: 20),
                tooltip: 'Regenerate Wrapped',
                onPressed: () {
                  ref.invalidate(diaryWrappedDataProvider(year));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Regenerating Diary Wrapped...'),
                      duration: Duration(milliseconds: 1000),
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                },
              ),
              IconButton(
                icon: const Icon(Icons.close, size: 20),
                tooltip: 'Close',
                onPressed: () => context.safePop(RouteNames.analysis),
              ),
            ],
          ),
        ),

        // Slide Content
        Expanded(
          child: PageView(
            controller: _pageController,
            onPageChanged: (i) => setState(() => _currentPage = i),
            children: [
              _buildIntroSlide(data, isDark),
              _buildVolumeSlide(data, isDark),
              _buildRhythmSlide(data, isDark),
              _buildMoodSlide(data, isDark),
              _buildSafinaLetterSlide(data, isDark),
            ],
          ),
        ),

        // Navigation Footer
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (_currentPage > 0)
                IconButton(
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () => _pageController.previousPage(
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeInOut,
                  ),
                )
              else
                const SizedBox(width: 48),

              Text(
                '${_currentPage + 1} of $_totalPages',
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),

              if (_currentPage < _totalPages - 1)
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFD97706),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () => _pageController.nextPage(
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeInOut,
                  ),
                  child: const Text('Next'),
                )
              else
                ElevatedButton.icon(
                  icon: const Icon(Icons.share, size: 16),
                  label: const Text('Share Wrapped'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFD97706),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () => _shareWrapped(data),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildIntroSlide(DiaryWrappedData data, bool isDark) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const WaxSealBadge(
            color: Color(0xFF9C4A3C),
            initial: 'D',
            size: 80,
          ),
          const SizedBox(height: 32),
          Text(
            'DEAR DIARY WRAPPED',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 2.0,
              color: isDark ? Colors.amber[300] : const Color(0xFFB45309),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Your ${data.year}\nin Ink & Solitude',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'serif',
              fontSize: 32,
              fontWeight: FontWeight.bold,
              height: 1.2,
              color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Every joy, silent sigh, and quiet revelation recorded this year. Let\'s step through your inner journey.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14.5,
              height: 1.5,
              color: isDark ? Colors.grey[400] : Colors.grey[700],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVolumeSlide(DiaryWrappedData data, bool isDark) {
    final bookPages = (data.totalWords / 250).ceil();

    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text('📖', style: TextStyle(fontSize: 60)),
          const SizedBox(height: 20),
          Text(
            'The Pages of Your Mind',
            style: TextStyle(
              fontFamily: 'serif',
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 28),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF241F1A) : const Color(0xFFFFFDF9),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: isDark ? const Color(0xFF3E3326) : const Color(0xFFE2D6C5),
              ),
            ),
            child: Column(
              children: [
                Text(
                  '${data.totalWords}',
                  style: const TextStyle(
                    fontFamily: 'serif',
                    fontSize: 46,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFD97706),
                  ),
                ),
                const Text(
                  'WORDS WRITTEN',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.2),
                ),
                const Divider(height: 32),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Column(
                      children: [
                        Text(
                          '${data.totalEntries}',
                          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 4),
                        const Text('Diary Entries', style: TextStyle(fontSize: 11, color: Colors.grey)),
                      ],
                    ),
                    Column(
                      children: [
                        Text(
                          '~$bookPages',
                          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 4),
                        const Text('Book Pages', style: TextStyle(fontSize: 11, color: Colors.grey)),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRhythmSlide(DiaryWrappedData data, bool isDark) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text('🌙', style: TextStyle(fontSize: 60)),
          const SizedBox(height: 20),
          Text(
            'Your Natural Cadence',
            style: TextStyle(
              fontFamily: 'serif',
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 24),
          _highlightCard(
            title: 'HAPPIEST & MOST PRODUCTIVE MONTH',
            value: data.happiestMonth,
            description: 'Your thoughts flowed most freely and warmly during this time.',
            isDark: isDark,
          ),
          const SizedBox(height: 16),
          _highlightCard(
            title: 'FAVORITE DAY TO REFLECT',
            value: '${data.mostActiveDay}s',
            description: 'Your sacred quiet day of contemplation and grounding.',
            isDark: isDark,
          ),
        ],
      ),
    );
  }

  Widget _buildMoodSlide(DiaryWrappedData data, bool isDark) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(data.dominantMoodEmoji, style: const TextStyle(fontSize: 64)),
          const SizedBox(height: 16),
          Text(
            'Your Dominant Outlook',
            style: TextStyle(
              fontFamily: 'serif',
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            data.dominantMoodName.toUpperCase(),
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              letterSpacing: 2.0,
              color: Color(0xFFD97706),
            ),
          ),
          const SizedBox(height: 24),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: data.topThemes.map((theme) {
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF2B2520) : const Color(0xFFF3ECE0),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isDark ? const Color(0xFF45392D) : const Color(0xFFE2D6C5),
                  ),
                ),
                child: Text(
                  '# $theme',
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildSafinaLetterSlide(DiaryWrappedData data, bool isDark) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(28, 16, 28, 24),
      children: [
        Center(
          child: Text(
            '🕊️ Safina\'s Year-End Letter',
            style: TextStyle(
              fontFamily: 'serif',
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF241F1A) : const Color(0xFFFFFDF9),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isDark ? const Color(0xFF4A3E34) : const Color(0xFFE2D6C5),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.08),
                blurRadius: 10,
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (data.isAIGenerated)
                Container(
                  margin: const EdgeInsets.only(bottom: 14),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFD97706).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: const Color(0xFFD97706).withValues(alpha: 0.4),
                    ),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.auto_awesome, color: Color(0xFFD97706), size: 13),
                      SizedBox(width: 6),
                      Text(
                        'Safina AI Personalized Letter',
                        style: TextStyle(
                          color: Color(0xFFD97706),
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              Text(
                data.safinaLetter,
                style: TextStyle(
                  fontFamily: 'serif',
                  fontSize: 15.5,
                  height: 1.65,
                  color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 18),
              const Align(
                alignment: Alignment.centerRight,
                child: Text(
                  'With reverence, Safina 🧭',
                  style: TextStyle(
                    fontFamily: 'serif',
                    fontSize: 13,
                    fontStyle: FontStyle.italic,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFD97706),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _highlightCard({
    required String title,
    required String value,
    required String description,
    required bool isDark,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF241F1A) : const Color(0xFFFFFDF9),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? const Color(0xFF3E3326) : const Color(0xFFE2D6C5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, letterSpacing: 1.2, color: Color(0xFFD97706)),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(fontFamily: 'serif', fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            description,
            style: TextStyle(fontSize: 12, color: isDark ? Colors.grey[400] : Colors.grey[600]),
          ),
        ],
      ),
    );
  }

  void _shareWrapped(DiaryWrappedData data) {
    final text = '''
✨ My ${data.year} in Dear Diary ✨
📝 Words Written: ${data.totalWords}
📖 Entries Logged: ${data.totalEntries}
🌟 Prevailing Mood: ${data.dominantMoodEmoji} ${data.dominantMoodName}
🍂 Sunniest Season: ${data.happiestMonth}

Guarded and reflected with Safina AI.
(Shared via Dear Diary)
''';
    SharePlus.instance.share(
      ShareParams(
        text: text,
        subject: 'My ${data.year} Dear Diary Wrapped',
      ),
    );
  }
}
