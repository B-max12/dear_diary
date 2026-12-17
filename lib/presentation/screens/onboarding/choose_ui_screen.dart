import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/route_names.dart';
import '../../../core/utils/haptics.dart';
import '../../../domain/entities/app_customizations.dart';
import '../../providers/customization_providers.dart';

/// "Choose a UI" carousel screen matching the 3-card peek wireframe.
///
/// Includes the live existing UI (`Dear Diary Classic`) plus styled
/// placeholders for upcoming UI themes (`Old Typewriter Look`, `Chinese Look`,
/// `Polymorphism`, `Village (Cartoon)`, `Glassmorphism`).
class ChooseUiScreen extends ConsumerStatefulWidget {
  const ChooseUiScreen({
    super.key,
    this.isOnboarding = false,
    this.onBack,
    this.onComplete,
  });

  final bool isOnboarding;
  final VoidCallback? onBack;
  final VoidCallback? onComplete;

  @override
  ConsumerState<ChooseUiScreen> createState() => _ChooseUiScreenState();
}

class _ChooseUiScreenState extends ConsumerState<ChooseUiScreen> {
  late final PageController _pageController;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    final current = ref.read(appCustomizationsProvider).uiStyle;
    _currentIndex = AppUiStyle.values.indexOf(current).clamp(
          0,
          AppUiStyle.values.length - 1,
        );
    _pageController = PageController(
      initialPage: _currentIndex,
      viewportFraction: 0.68,
    );
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _confirmSelection() async {
    AppHaptics.mediumImpact();
    final chosen = AppUiStyle.values[_currentIndex];
    final notifier = ref.read(appCustomizationsProvider.notifier);

    if (chosen.isReady) {
      await notifier.setUiStyle(chosen);
    } else {
      // Keep the existing ready UI active while noting their chosen upcoming skin.
      await notifier.setUiStyle(chosen);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${chosen.label} is a placeholder (coming soon). Using Dear Diary Classic until it launches!',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }

    if (widget.isOnboarding) {
      await notifier.setOnboardingCompleted(true);
      if (widget.onComplete != null) {
        widget.onComplete!();
      } else if (mounted) {
        context.go(RouteNames.today);
      }
    } else if (mounted) {
      if (chosen.isReady) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Active UI: ${chosen.label}'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final selected = AppUiStyle.values[_currentIndex];

    final content = SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Top Banner ("Choose a UI") ─────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    theme.colorScheme.primary.withValues(
                      alpha: isDark ? 0.34 : 0.16,
                    ),
                    selected.accentColor.withValues(
                      alpha: isDark ? 0.24 : 0.10,
                    ),
                  ],
                ),
                border: Border.all(
                  color: theme.colorScheme.primary.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                children: [
                  if (!widget.isOnboarding || widget.onBack != null) ...[
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: widget.onBack ?? () => context.pop(),
                      icon: const Icon(Icons.arrow_back_rounded),
                      tooltip: 'Back',
                    ),
                    const SizedBox(width: 4),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Choose a UI',
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Swipe to preview styles — your current Dear Diary UI is ready now, and more looks are on the way.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ── 3-Card Peek Horizontal Carousel ────────────────────
          Expanded(
            child: PageView.builder(
              controller: _pageController,
              itemCount: AppUiStyle.values.length,
              onPageChanged: (idx) {
                AppHaptics.selection();
                setState(() => _currentIndex = idx);
              },
              itemBuilder: (context, index) {
                final style = AppUiStyle.values[index];
                final isActive = index == _currentIndex;
                return AnimatedScale(
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutCubic,
                  scale: isActive ? 1.0 : 0.90,
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 240),
                    opacity: isActive ? 1.0 : 0.72,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 10,
                      ),
                      child: _UiStylePreviewCard(
                        style: style,
                        index: index + 1,
                        total: AppUiStyle.values.length,
                        isActive: isActive,
                        onTap: () {
                          if (!isActive) {
                            _pageController.animateToPage(
                              index,
                              duration: const Duration(milliseconds: 280),
                              curve: Curves.easeOutCubic,
                            );
                          }
                        },
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          // ── Page Indicator Dots ────────────────────────────────
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < AppUiStyle.values.length; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: i == _currentIndex ? 22 : 7,
                    height: 7,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      color: i == _currentIndex
                          ? selected.accentColor
                          : theme.colorScheme.outlineVariant,
                    ),
                  ),
              ],
            ),
          ),

          // ── Bottom Action Button ───────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onPressed: _confirmSelection,
                  icon: Icon(
                    selected.isReady
                        ? Icons.check_circle_outline_rounded
                        : Icons.auto_awesome_rounded,
                  ),
                  label: Text(
                    widget.isOnboarding
                        ? (selected.isReady
                            ? 'Start My Journal (${selected.label})'
                            : 'Continue (Preview Saved · Classic Active)')
                        : (selected.isReady
                            ? 'Use ${selected.label}'
                            : 'Save Choice (${selected.label} · Coming Soon)'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    if (widget.isOnboarding) return content;
    return Scaffold(body: content);
  }
}

class _UiStylePreviewCard extends StatelessWidget {
  const _UiStylePreviewCard({
    required this.style,
    required this.index,
    required this.total,
    required this.isActive,
    required this.onTap,
  });

  final AppUiStyle style;
  final int index;
  final int total;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              style.surfaceTint.withValues(alpha: isDark ? 0.94 : 0.88),
              style.accentColor.withValues(alpha: isDark ? 0.52 : 0.72),
            ],
          ),
          border: Border.all(
            color: isActive
                ? Colors.white.withValues(alpha: 0.70)
                : Colors.white.withValues(alpha: 0.22),
            width: isActive ? 2.2 : 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: style.accentColor.withValues(alpha: isActive ? 0.38 : 0.14),
              blurRadius: isActive ? 22 : 10,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top badge row
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: style.isReady
                          ? const Color(0xFF16A34A).withValues(alpha: 0.90)
                          : Colors.black.withValues(alpha: 0.38),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.30),
                      ),
                    ),
                    child: Text(
                      style.isReady ? 'READY NOW' : 'COMING SOON',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '$index / $total',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.80),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Mini visual UI preview mockup inside the card
              Expanded(
                child: _MiniUiMockup(style: style),
              ),
              const SizedBox(height: 16),

              // Title & description
              Row(
                children: [
                  Text(style.emoji, style: const TextStyle(fontSize: 22)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      style.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                style.description,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: Colors.white.withValues(alpha: 0.86),
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Stylised mini-phone preview for each UI option (live Classic + placeholders).
class _MiniUiMockup extends StatelessWidget {
  const _MiniUiMockup({required this.style});
  final AppUiStyle style;

  @override
  Widget build(BuildContext context) {
    final borderRadius = switch (style) {
      AppUiStyle.oldTypewriter => 6.0,
      AppUiStyle.chineseLook => 10.0,
      AppUiStyle.polymorphism => 24.0,
      AppUiStyle.villageCartoon => 22.0,
      AppUiStyle.glassmorphism => 20.0,
      AppUiStyle.classicDearDiary => 18.0,
    };

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxHeight < 200;
        return Container(
          width: double.infinity,
          padding: EdgeInsets.all(compact ? 10 : 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(borderRadius),
            color: Colors.black.withValues(alpha: 0.24),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.28),
              width: style == AppUiStyle.villageCartoon ? 2.0 : 1.0,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Simulated top bar
              Row(
                children: [
                  Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Center(
                      child:
                          Text(style.emoji, style: const TextStyle(fontSize: 10)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: 66,
                    height: 8,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.78),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const Spacer(),
                  Container(
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: 0.45),
                    ),
                  ),
                ],
              ),
              SizedBox(height: compact ? 8 : 14),

              // Simulated entry cards
              for (var i = 0; i < (compact ? 1 : 2); i++) ...[
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.all(compact ? 8 : 10),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(borderRadius * 0.65),
                    color: Colors.white.withValues(alpha: i == 0 ? 0.18 : 0.11),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.18),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: i == 0 ? 96 : 74,
                        height: 7,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.82),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        width: double.infinity,
                        height: 5,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.40),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: compact ? 6 : 8),
              ],

              const Spacer(),

              if (!style.isReady)
                Center(
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'UI Placeholder · In Design',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.90),
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),

              const Spacer(),

              // Simulated floating bottom dock
              Container(
                height: compact ? 18 : 22,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  color: Colors.white.withValues(alpha: 0.22),
                  border:
                      Border.all(color: Colors.white.withValues(alpha: 0.25)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: List.generate(
                    4,
                    (i) => Container(
                      width: compact ? 10 : 12,
                      height: compact ? 10 : 12,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i == 0
                            ? Colors.white
                            : Colors.white.withValues(alpha: 0.45),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
