import '../../../core/theme/app_gif_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/routing/navigation_extensions.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_format.dart';
import '../../../domain/entities/time_capsule.dart';
import '../../providers/time_capsule_providers.dart';
import '../../widgets/app_loading.dart';
import '../../widgets/wax_seal_badge.dart';
import 'time_capsule_editor_screen.dart';
import 'time_capsule_reveal_screen.dart';

class TimeCapsuleListScreen extends ConsumerStatefulWidget {
  const TimeCapsuleListScreen({super.key});

  @override
  ConsumerState<TimeCapsuleListScreen> createState() =>
      _TimeCapsuleListScreenState();
}

class _TimeCapsuleListScreenState extends ConsumerState<TimeCapsuleListScreen> {
  String _filter = 'All';

  @override
  Widget build(BuildContext context) {
    final capsulesAsync = ref.watch(timeCapsulesProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: const Text('Time Capsule Letters'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh Capsules',
            onPressed: () => ref.invalidate(timeCapsulesProvider),
          ),
          IconButton(
            icon: const Icon(Icons.info_outline),
            tooltip: 'About Time Capsules',
            onPressed: () => _showAboutDialog(context),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => const TimeCapsuleEditorScreen(),
            ),
          );
        },
        icon: const Icon(Icons.edit_note),
        label: const Text('Seal a Letter'),
      ),
      body: capsulesAsync.when(
        loading: () => const Center(child: AppLoading()),
        error: (_, __) => const Center(child: Text('Could not load capsules.')),
        data: (capsules) {
          final readyCount = capsules.where((c) => c.isUnlockable && !c.isOpened).length;
          final sealedCount = capsules.where((c) => !c.isUnlockable).length;

          final filtered = capsules.where((c) {
            if (_filter == 'Sealed') return !c.isUnlockable;
            if (_filter == 'Ready') return c.isUnlockable && !c.isOpened;
            if (_filter == 'Opened') return c.isOpened;
            return true;
          }).toList();

          return CustomScrollView(
            slivers: [
              // Header Banner
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: isDark
                                ? [const Color(0xFF2A221B), const Color(0xFF1E1712)]
                                : [const Color(0xFFFBF7EE), const Color(0xFFF3ECE0)],
                          ),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: const Color(0xFFD4AF37).withValues(alpha: 0.35),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.05),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            const AnimatedGifIcon(AppGifIcons.timeCapsule, size: 36, fallbackIcon: Icons.hourglass_bottom),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Letters to Your Future Self',
                                    style: TextStyle(
                                      fontFamily: 'serif',
                                      fontSize: 17,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Write your raw feelings, dreams, and hopes today. Sealed until the destined date arrives.',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: isDark ? Colors.grey[400] : Colors.grey[700],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Ready to Unlock Alert Banner
                      if (readyCount > 0) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 12),
                          decoration: BoxDecoration(
                            color: const Color(0xFF059669).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: const Color(0xFF059669).withValues(alpha: 0.3),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Text('✨', style: TextStyle(fontSize: 20)),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  '$readyCount ${readyCount == 1 ? 'letter is' : 'letters are'} ready to unlock today!',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                    color: Color(0xFF059669),
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: () => setState(() => _filter = 'Ready'),
                                child: const Text('View'),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],

                      // Filter Chips
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _buildFilterChip('All', 'All (${capsules.length})'),
                            _buildFilterChip('Sealed', '🔒 Sealed ($sealedCount)'),
                            _buildFilterChip('Ready', '✨ Ready ($readyCount)'),
                            _buildFilterChip('Opened', '📜 Opened'),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              if (capsules.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _EmptyTimeCapsulesView(),
                )
              else if (filtered.isEmpty)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.all(40),
                    child: Center(
                      child: Text(
                        'No time capsules match this filter.',
                        style: TextStyle(color: Colors.grey),
                      ),
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final capsule = filtered[index];
                        return _TimeCapsuleCard(
                          capsule: capsule,
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    TimeCapsuleRevealScreen(capsule: capsule),
                              ),
                            );
                          },
                        );
                      },
                      childCount: filtered.length,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildFilterChip(String filterKey, String label) {
    final isSelected = _filter == filterKey;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: isSelected,
        onSelected: (_) => setState(() => _filter = filterKey),
      ),
    );
  }

  void _showAboutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Text('⏳ '),
            Text('Time Capsule Letters'),
          ],
        ),
        content: const Text(
          'Time Capsules let you write honest, reflective letters to your future self.\n\n'
          '1. Choose a lock period (1 month, 6 months, 1 year, 5 years, or custom).\n'
          '2. Seal the letter with a custom wax seal and monogram stamp.\n'
          '3. Once sealed, the contents remain locked and hidden until the appointed date arrives.\n\n'
          'When the day comes, you will be able to break the wax seal and rediscover who you were.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Understood'),
          ),
        ],
      ),
    );
  }
}

class _TimeCapsuleCard extends StatelessWidget {
  const _TimeCapsuleCard({
    required this.capsule,
    required this.onTap,
  });

  final TimeCapsule capsule;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isUnlocked = capsule.isUnlockable;
    final remaining = capsule.timeRemaining;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isUnlocked
              ? const Color(0xFF059669).withValues(alpha: 0.6)
              : Color(capsule.sealColor).withValues(alpha: 0.35),
          width: isUnlocked ? 1.8 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              WaxSealBadge(
                color: Color(capsule.sealColor),
                initial: capsule.sealInitial,
                size: 52,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      capsule.title,
                      style: const TextStyle(
                        fontFamily: 'serif',
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'To: ${capsule.recipient} • Written ${DiaryDateFormat.shortDate(capsule.createdAt)}',
                      style: TextStyle(
                        fontSize: 11,
                        color: isDark ? Colors.grey[400] : Colors.grey[600],
                      ),
                    ),
                    const SizedBox(height: 8),

                    // Status Pill
                    if (isUnlocked)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFF059669).withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text('🔓 ', style: TextStyle(fontSize: 10)),
                            Text(
                              'Ready to Unlock',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF059669),
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: Color(capsule.sealColor).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text('🔒 ', style: TextStyle(fontSize: 10)),
                            Text(
                              'Unlocks in ${remaining.inDays} days (${DiaryDateFormat.shortDate(capsule.unlockDate)})',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Color(capsule.sealColor),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, size: 22, color: Colors.grey),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyTimeCapsulesView extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const AnimatedGifIcon(AppGifIcons.timeCapsule, size: 52, fallbackIcon: Icons.hourglass_bottom),
            const SizedBox(height: 16),
            const Text(
              'No Time Capsules Sealed Yet',
              style: TextStyle(
                fontFamily: 'serif',
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Write a heartfelt letter to yourself 6 months, 1 year, or 5 years from today.\n'
              'It will be sealed with wax and guarded until the time arrives.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: Colors.grey[600],
                height: 1.4,
              ),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const TimeCapsuleEditorScreen(),
                  ),
                );
              },
              icon: const Icon(Icons.edit_note),
              label: const Text('Write Your First Time Capsule'),
            ),
          ],
        ),
      ),
    );
  }
}
