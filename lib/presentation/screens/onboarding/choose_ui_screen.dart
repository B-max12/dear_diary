import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/route_names.dart';
import '../../../core/theme_engine/sanctuary_theme_id.dart';
import '../../../core/theme_engine/sanctuary_theme_provider.dart';
import '../../../core/theme_engine/sanctuary_theme_tokens.dart';
import '../../../core/utils/haptics.dart';
import '../../../domain/entities/app_customizations.dart';
import '../../providers/customization_providers.dart';

/// "Choose Your Comfort Zone" / "Choose a UI" 3-card peek carousel.
/// Every Personal Sanctuary (Classic, Storybook, The Typewriter, Jade Serenity,
/// Ethereal Glass, and My World Studio) is live, ready, and previews real artwork.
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
      viewportFraction: 0.72,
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
    await notifier.setUiStyle(chosen);

    if (widget.isOnboarding) {
      await notifier.setOnboardingCompleted(true);
      if (widget.onComplete != null) {
        widget.onComplete!();
      } else if (mounted) {
        context.go(RouteNames.today);
      }
      return;
    }

    if (!mounted) return;
    if (chosen.sanctuaryId == SanctuaryThemeId.myWorld) {
      context.pushReplacement(RouteNames.myWorldStudio);
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Switched sanctuary to ${chosen.label}'),
        behavior: SnackBarBehavior.floating,
      ),
    );
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isSmokeOnboarding = widget.isOnboarding;
    final isDark = !isSmokeOnboarding && theme.brightness == Brightness.dark;
    final selected = AppUiStyle.values[_currentIndex];
    final myWorld = ref.watch(myWorldConfigProvider);
    const smokeBg = Color(0xFFF5F4F0);
    const inkBlack = Color(0xFF141414);

    final content = ColoredBox(
      color: isSmokeOnboarding ? smokeBg : theme.scaffoldBackgroundColor,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── Top Banner ("Choose a UI" / "Choose your comfort zone") ──
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  color: isSmokeOnboarding ? Colors.white : null,
                  gradient: isSmokeOnboarding
                      ? null
                      : LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            selected.accentColor.withValues(
                              alpha: isDark ? 0.38 : 0.16,
                            ),
                            theme.colorScheme.primary.withValues(
                              alpha: isDark ? 0.22 : 0.08,
                            ),
                          ],
                        ),
                  border: Border.all(
                    color: isSmokeOnboarding
                        ? const Color(0xFFD8D4CA)
                        : selected.accentColor.withValues(alpha: 0.40),
                  ),
                ),
                child: Row(
                  children: [
                    if (!widget.isOnboarding || widget.onBack != null) ...[
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: widget.onBack ?? () => context.pop(),
                        icon: Icon(
                          Icons.arrow_back_rounded,
                          color: isSmokeOnboarding ? inkBlack : null,
                        ),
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
                              fontFamily: 'serif',
                              fontWeight: FontWeight.w800,
                              color: isSmokeOnboarding ? inkBlack : null,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Every mind has its own world. Find the sanctuary that feels like home.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: isSmokeOnboarding
                                  ? const Color(0xFF52504B)
                                  : theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // ── 3-Card Peek Horizontal Sanctuary Carousel ───────────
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
                final def = SanctuaryThemeRegistry.resolve(
                  style.sanctuaryId,
                  myWorld: myWorld,
                );
                return AnimatedScale(
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutCubic,
                  scale: isActive ? 1.0 : 0.90,
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 240),
                    opacity: isActive ? 1.0 : 0.74,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 8,
                      ),
                      child: _SanctuaryCarouselCard(
                        style: style,
                        def: def,
                        isNight: isDark,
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

          // ── Indicator Dots ──────────────────────────────────────
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 8),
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
                          ? (isSmokeOnboarding ? inkBlack : selected.accentColor)
                          : (isSmokeOnboarding
                              ? const Color(0xFFD0CCC2)
                              : theme.colorScheme.outlineVariant),
                    ),
                  ),
              ],
            ),
          ),

          // ── Bottom Confirm CTA ──────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor:
                    isSmokeOnboarding ? inkBlack : selected.accentColor,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              onPressed: _confirmSelection,
              icon: Icon(
                selected.sanctuaryId == SanctuaryThemeId.myWorld
                    ? Icons.tune_rounded
                    : Icons.check_circle_outline_rounded,
              ),
              label: Text(
                widget.isOnboarding
                    ? 'Start My Journal (${selected.label})'
                    : (selected.sanctuaryId == SanctuaryThemeId.myWorld
                        ? 'Open My World Studio'
                        : 'Apply ${selected.label}'),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
      ),
    );

    if (widget.isOnboarding) return content;
    return Scaffold(body: content);
  }
}

class _SanctuaryCarouselCard extends StatelessWidget {
  const _SanctuaryCarouselCard({
    required this.style,
    required this.def,
    required this.isNight,
    required this.index,
    required this.total,
    required this.isActive,
    required this.onTap,
  });

  final AppUiStyle style;
  final SanctuaryThemeDefinition def;
  final bool isNight;
  final int index;
  final int total;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = def.tokensFor(isNight);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          color: tokens.background,
          border: Border.all(
            color: isActive ? style.accentColor : tokens.border,
            width: isActive ? 2.4 : 1.1,
          ),
          boxShadow: [
            BoxShadow(
              color: style.accentColor.withValues(alpha: isActive ? 0.34 : 0.12),
              blurRadius: isActive ? 22 : 10,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxHeight < 340;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Real Sanctuary Hero Illustration Preview
                Expanded(
                  flex: compact ? 5 : 6,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.asset(
                        def.assets.heroFor(isNight),
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          color: style.surfaceTint,
                        ),
                      ),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black.withValues(alpha: 0.25),
                              Colors.transparent,
                              tokens.background,
                            ],
                          ),
                        ),
                      ),
                      Positioned(
                        top: 12,
                        left: 12,
                        right: 12,
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF16A34A)
                                    .withValues(alpha: 0.92),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Text(
                                'READY NOW',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.8,
                                ),
                              ),
                            ),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.45),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Text(
                                '$index / $total',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // Mini Preview Card + Sanctuary Title + Slogan
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    compact ? 6 : 10,
                    16,
                    compact ? 12 : 16,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (!compact) ...[
                        // Mini mood strip preview
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            for (final moodKey in const [
                              'happy',
                              'calm',
                              'sad',
                              'tired',
                              'loved',
                            ])
                              Container(
                                width: 32,
                                height: 32,
                                padding: const EdgeInsets.all(2),
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Colors.white,
                                ),
                                child: ClipOval(
                                  child: Image.asset(
                                    def.assets.moodAssetFor(moodKey),
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => const Icon(
                                      Icons.circle,
                                      size: 16,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                      ],
                      Row(
                        children: [
                          Text(style.emoji,
                              style: const TextStyle(fontSize: 20)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              style.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontFamily: def.headingFontFamily ?? 'serif',
                                fontWeight: FontWeight.w800,
                                color: tokens.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        style.description,
                        maxLines: compact ? 2 : 3,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: tokens.textSecondary,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
