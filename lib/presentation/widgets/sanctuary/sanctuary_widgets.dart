import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';

import '../../../core/theme_engine/sanctuary_theme_id.dart';
import '../../../core/theme_engine/sanctuary_theme_tokens.dart';
import '../../../core/utils/haptics.dart';
import '../storypad_emoji_icon.dart';

/// Shared textured or optical-glass card container driven by [SanctuaryThemeDefinition].
class SanctuarySurfaceCard extends StatelessWidget {
  const SanctuarySurfaceCard({
    super.key,
    required this.def,
    required this.isNight,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.borderRadius = 20,
    this.doubleGoldBorder = false,
  });

  final SanctuaryThemeDefinition def;
  final bool isNight;
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final bool doubleGoldBorder;

  @override
  Widget build(BuildContext context) {
    final tokens = def.tokensFor(isNight);
    final isEthereal = def.id == SanctuaryThemeId.etherealGlass;
    final inner = Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        color: tokens.isGlass ? null : tokens.surface,
        gradient: tokens.isGlass
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: isNight
                    ? [
                        tokens.surface.withValues(alpha: 0.72),
                        tokens.surfaceSecondary.withValues(alpha: 0.56),
                        if (isEthereal)
                          const Color(0xFF885CF6).withValues(alpha: 0.14),
                      ]
                    : [
                        const Color(0xB8FFFFFF),
                        tokens.surface.withValues(alpha: 0.74),
                        if (isEthereal)
                          const Color(0x52E2E8F0),
                      ],
              )
            : null,
        border: Border.all(
          color: doubleGoldBorder
              ? tokens.ornamentGold.withValues(alpha: isNight ? 0.55 : 0.72)
              : tokens.border.withValues(alpha: tokens.isGlass ? 0.92 : 0.90),
          width: doubleGoldBorder ? 1.4 : (tokens.isGlass ? 1.3 : 1.1),
        ),
        boxShadow: [
          if (tokens.isGlass && isEthereal)
            BoxShadow(
              color: const Color(0xFF885CF6)
                  .withValues(alpha: isNight ? 0.24 : 0.14),
              blurRadius: 22,
              spreadRadius: -2,
              offset: const Offset(0, 8),
            ),
          if (tokens.isGlass && isEthereal)
            BoxShadow(
              color: const Color(0xFF06B6D4)
                  .withValues(alpha: isNight ? 0.14 : 0.08),
              blurRadius: 14,
              offset: const Offset(-4, -2),
            ),
          BoxShadow(
            color: Colors.black.withValues(alpha: isNight ? 0.36 : 0.08),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius - 1),
        child: Stack(
          children: [
            // Subtle local paper/silk texture layer
            if (!tokens.isGlass)
              Positioned.fill(
                child: IgnorePointer(
                  child: Opacity(
                    opacity: isNight ? 0.08 : 0.24,
                    child: Image.asset(
                      def.assets.paperFor(isNight),
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                    ),
                  ),
                ),
              ),
            if (doubleGoldBorder)
              Positioned.fill(
                child: IgnorePointer(
                  child: Container(
                    margin: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(borderRadius - 4),
                      border: Border.all(
                        color: tokens.ornamentGold
                            .withValues(alpha: isNight ? 0.28 : 0.42),
                        width: 0.9,
                      ),
                    ),
                  ),
                ),
              ),
            Padding(padding: padding, child: child),
          ],
        ),
      ),
    );

    if (!tokens.isGlass) return inner;
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: isEthereal ? 20 : 14,
          sigmaY: isEthereal ? 20 : 14,
        ),
        child: inner,
      ),
    );
  }
}

/// Full-bleed illustrated Hero Header with native overlays (app title, subtitle,
/// white circular Search & Lock buttons) — never embeds UI text inside artwork.
class SanctuaryHeroHeader extends StatelessWidget {
  const SanctuaryHeroHeader({
    super.key,
    required this.def,
    required this.isNight,
    required this.appTitle,
    required this.onSearch,
    required this.onLock,
    this.subtitle = 'YOUR STORY',
    this.onSounds,
    this.height = 248,
  });

  final SanctuaryThemeDefinition def;
  final bool isNight;
  final String appTitle;
  final String subtitle;
  final VoidCallback onSearch;
  final VoidCallback onLock;
  final VoidCallback? onSounds;
  final double height;

  @override
  Widget build(BuildContext context) {
    final tokens = def.tokensFor(isNight);
    final topInset = MediaQuery.paddingOf(context).top;
    final totalHeight = height + topInset;
    final customPath = def.assets.customPhotoPath;
    final useCustomFile =
        customPath != null && customPath.isNotEmpty && File(customPath).existsSync();

    return SizedBox(
      height: totalHeight,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Independent text-free hero illustration
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 350),
            child: useCustomFile
                ? Image.file(
                    File(customPath),
                    key: ValueKey('file_$customPath'),
                    fit: BoxFit.cover,
                    width: double.infinity,
                    height: totalHeight,
                  )
                : Image.asset(
                    def.assets.heroFor(isNight),
                    key: ValueKey('asset_${def.assets.heroFor(isNight)}'),
                    fit: BoxFit.cover,
                    width: double.infinity,
                    height: totalHeight,
                    errorBuilder: (_, __, ___) => Image.asset(
                      isNight
                          ? 'assets/themes/storybook/headers/timeline_night.webp'
                          : 'assets/themes/storybook/headers/timeline_day.webp',
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        color: tokens.deepAccent,
                      ),
                    ),
                  ),
          ),

          // Soft top readability scrim + seamless bottom fade into scaffold background
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0.0, 0.36, 0.78, 1.0],
                colors: [
                  tokens.heroScrimTop,
                  Colors.transparent,
                  tokens.heroScrimBottom.withValues(alpha: 0.35),
                  tokens.heroScrimBottom,
                ],
              ),
            ),
          ),

          // Live native header branding + circular white action buttons
          Positioned(
            top: topInset + 10,
            left: 18,
            right: 14,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Branding block: Golden Feather + "Dear Diary" + "— YOUR STORY —"
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (def.assets.featherDecoration != null)
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: Image.asset(
                                def.assets.featherDecoration!,
                                width: 24,
                                height: 24,
                                errorBuilder: (_, __, ___) => Icon(
                                  Icons.history_edu_rounded,
                                  size: 22,
                                  color: tokens.ornamentGold,
                                ),
                              ),
                            ),
                          Flexible(
                            child: Text(
                              appTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: def.headingFontFamily ?? 'serif',
                                fontSize: 30,
                                fontWeight: FontWeight.w800,
                                fontStyle: def.id == SanctuaryThemeId.storybook
                                    ? FontStyle.italic
                                    : FontStyle.normal,
                                color: tokens.heroTextColor,
                                letterSpacing: -0.4,
                                shadows: [
                                  Shadow(
                                    color: (isNight ||
                                            def.id == SanctuaryThemeId.typewriter ||
                                            def.id == SanctuaryThemeId.etherealGlass)
                                        ? Colors.black.withValues(alpha: 0.55)
                                        : Colors.white.withValues(alpha: 0.78),
                                    blurRadius: 10,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 18,
                            height: 1,
                            color: tokens.heroTextColor.withValues(alpha: 0.55),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 7),
                            child: Text(
                              subtitle,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 2.0,
                                color: tokens.heroTextColor
                                    .withValues(alpha: 0.88),
                              ),
                            ),
                          ),
                          Container(
                            width: 18,
                            height: 1,
                            color: tokens.heroTextColor.withValues(alpha: 0.55),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // White circular utility buttons (min 48dp touch area)
                if (onSounds != null)
                  _HeroCircularAction(
                    icon: Icons.music_note_rounded,
                    tooltip: 'Relaxing Sounds',
                    iconColor: tokens.idColorFallback,
                    onTap: onSounds!,
                  ),
                _HeroCircularAction(
                  icon: Icons.search_rounded,
                  tooltip: 'Search Memories',
                  iconColor: tokens.idColorFallback,
                  onTap: onSearch,
                ),
                _HeroCircularAction(
                  icon: Icons.lock_outline_rounded,
                  tooltip: 'Privacy Lock',
                  iconColor: tokens.idColorFallback,
                  onTap: onLock,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

extension _HeroIconColorX on SanctuaryColorTokens {
  Color get idColorFallback => const Color(0xFF3E2615);
}

class _HeroCircularAction extends StatelessWidget {
  const _HeroCircularAction({
    required this.icon,
    required this.tooltip,
    required this.iconColor,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final Color iconColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkResponse(
        onTap: () {
          AppHaptics.selection();
          onTap();
        },
        radius: 26,
        child: SizedBox(
          width: 46,
          height: 46,
          child: Center(
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.94),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.16),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Icon(icon, size: 21, color: iconColor),
            ),
          ),
        ),
      ),
    );
  }
}

/// Overlapping decorative parchment / glass Greeting Card matching `storybook.webp`.
class SanctuaryGreetingCard extends StatelessWidget {
  const SanctuaryGreetingCard({
    super.key,
    required this.def,
    required this.isNight,
    required this.dateLabel,
    required this.greeting,
    this.prompt = 'What chapter will today bring to your story?',
  });

  final SanctuaryThemeDefinition def;
  final bool isNight;
  final String dateLabel;
  final String greeting;
  final String prompt;

  @override
  Widget build(BuildContext context) {
    final tokens = def.tokensFor(isNight);
    return SanctuarySurfaceCard(
      def: def,
      isNight: isNight,
      borderRadius: 22,
      doubleGoldBorder: def.id == SanctuaryThemeId.storybook ||
          def.id == SanctuaryThemeId.typewriter,
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      child: Stack(
        children: [
          if (def.assets.cornerDecoration != null)
            Positioned(
              right: -10,
              top: -8,
              child: IgnorePointer(
                child: Opacity(
                  opacity: isNight ? 0.35 : 0.72,
                  child: Image.asset(
                    def.assets.cornerDecoration!,
                    width: 84,
                    height: 84,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  ),
                ),
              ),
            ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                dateLabel,
                style: TextStyle(
                  fontFamily: def.headingFontFamily ?? 'serif',
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: tokens.textSecondary,
                ),
              ),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.only(right: 54),
                child: Text(
                  '$greeting.',
                  style: TextStyle(
                    fontFamily: def.headingFontFamily ?? 'serif',
                    fontSize: 27,
                    fontWeight: FontWeight.w800,
                    height: 1.15,
                    color: tokens.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                prompt,
                style: TextStyle(
                  fontFamily: def.bodyFontFamily,
                  fontSize: 13.5,
                  color: tokens.textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Interactive 5-character illustrated Mood Selector ("How are you feeling today?").
class SanctuaryMoodSelector extends StatelessWidget {
  const SanctuaryMoodSelector({
    super.key,
    required this.def,
    required this.isNight,
    required this.selectedMoodKey,
    required this.onSelectMood,
  });

  final SanctuaryThemeDefinition def;
  final bool isNight;
  final String? selectedMoodKey;
  final ValueChanged<String> onSelectMood;

  static const List<
      ({String key, String label, String emoji, Color pillDay, Color pillNight})>
      _moods = [
    (
      key: 'happy',
      label: 'Happy',
      emoji: '😊',
      pillDay: Color(0xFFF4D58A),
      pillNight: Color(0x55F4D58A),
    ),
    (
      key: 'peaceful',
      label: 'Peaceful',
      emoji: '✨',
      pillDay: Color(0xFFD5E2C8),
      pillNight: Color(0x55609B8D),
    ),
    (
      key: 'sad',
      label: 'Sad',
      emoji: '😔',
      pillDay: Color(0xFFCDE0F5),
      pillNight: Color(0x55818CF8),
    ),
    (
      key: 'anxious',
      label: 'Anxious',
      emoji: '😰',
      pillDay: Color(0xFFE1D4EE),
      pillNight: Color(0x55A78BFA),
    ),
    (
      key: 'grateful',
      label: 'Grateful',
      emoji: '❤️',
      pillDay: Color(0xFFF3CDD3),
      pillNight: Color(0x55E8A0BF),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final tokens = def.tokensFor(isNight);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'How are you feeling today?',
          style: TextStyle(
            fontFamily: def.headingFontFamily ?? 'serif',
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: tokens.textPrimary,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            for (final m in _moods)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: _MoodBadgeItem(
                    emoji: m.emoji,
                    themeId: def.id,
                    label: m.label,
                    pillColor: isNight ? m.pillNight : m.pillDay,
                    textColor: tokens.textPrimary,
                    accentColor: tokens.primaryAccent,
                    isGlass: tokens.isGlass,
                    isSelected: selectedMoodKey == m.key,
                    onTap: () {
                      AppHaptics.selection();
                      onSelectMood(m.key);
                    },
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _MoodBadgeItem extends StatelessWidget {
  const _MoodBadgeItem({
    required this.emoji,
    required this.themeId,
    required this.label,
    required this.pillColor,
    required this.textColor,
    required this.accentColor,
    required this.isGlass,
    required this.isSelected,
    required this.onTap,
  });

  final String emoji;
  final SanctuaryThemeId themeId;
  final String label;
  final Color pillColor;
  final Color textColor;
  final Color accentColor;
  final bool isGlass;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: isSelected,
      label: 'Mood $label',
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedScale(
          duration: const Duration(milliseconds: 180),
          scale: isSelected ? 1.07 : 1.0,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isGlass
                      ? Colors.white.withValues(alpha: 0.72)
                      : Colors.white,
                  border: Border.all(
                    color: isSelected
                        ? accentColor
                        : Colors.white.withValues(alpha: 0.9),
                    width: isSelected ? 2.5 : 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: isSelected
                          ? accentColor.withValues(alpha: 0.35)
                          : Colors.black.withValues(alpha: 0.10),
                      blurRadius: isSelected ? 12 : 7,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Center(
                  child: AnimatedStoryPadEmoji(
                    emoji: emoji,
                    size: 40,
                    themeId: themeId,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                decoration: BoxDecoration(
                  color: pillColor,
                  borderRadius: BorderRadius.circular(10),
                  border: isSelected
                      ? Border.all(color: accentColor, width: 1.2)
                      : null,
                ),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                    color: textColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Handcrafted Storybook / Sanctuary Entry Card with vintage binding rings,
/// calendar date block, serif title, preview, mood chip, stable scenic art,
/// and circular Favorite Heart button.
class SanctuaryChapterCard extends StatelessWidget {
  const SanctuaryChapterCard({
    super.key,
    required this.def,
    required this.isNight,
    required this.entryId,
    required this.date,
    required this.title,
    required this.preview,
    required this.onTap,
    this.moodName,
    this.isFavorite = false,
    this.onToggleFavorite,
    this.onLongPress,
    this.selected = false,
    this.showArtwork = true,
  });

  final SanctuaryThemeDefinition def;
  final bool isNight;
  final String entryId;
  final DateTime date;
  final String title;
  final String preview;
  final String? moodName;
  final bool isFavorite;
  final VoidCallback onTap;
  final VoidCallback? onToggleFavorite;
  final VoidCallback? onLongPress;
  final bool selected;
  final bool showArtwork;

  static const List<String> _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  @override
  Widget build(BuildContext context) {
    final tokens = def.tokensFor(isNight);
    final hasRings = def.cardStyle == SanctuaryCardStyle.storybookBookRings ||
        def.cardStyle == SanctuaryCardStyle.typewriterParchment;
    final artPath = def.assets.entryArtFor(entryId);
    final monthStr = _months[(date.month - 1).clamp(0, 11)];

    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Padding(
            padding: EdgeInsets.only(left: hasRings ? 6 : 0),
            child: SanctuarySurfaceCard(
              def: def,
              isNight: isNight,
              borderRadius: 20,
              doubleGoldBorder: selected,
              padding: EdgeInsets.fromLTRB(hasRings ? 14 : 12, 12, 12, 12),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // ── Date Column ("Dec 17" + botanical accent) ──
                    SizedBox(
                      width: 48,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            monthStr,
                            style: TextStyle(
                              fontFamily: def.headingFontFamily ?? 'serif',
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: tokens.textSecondary,
                            ),
                          ),
                          Text(
                            '${date.day}',
                            style: TextStyle(
                              fontFamily: def.headingFontFamily ?? 'serif',
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                              height: 1.05,
                              color: tokens.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Icon(
                            def.id == SanctuaryThemeId.jadeSerenity
                                ? Icons.spa_outlined
                                : Icons.eco_outlined,
                            size: 15,
                            color: tokens.ornamentGold,
                          ),
                        ],
                      ),
                    ),
                    Container(
                      width: 1,
                      margin: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      color: tokens.border.withValues(alpha: 0.7),
                    ),

                    // ── Content Column (Title + Excerpt + Mood Pill) ──
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            title.trim().isEmpty ? 'Untitled Page' : title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: def.headingFontFamily ?? 'serif',
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: tokens.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            preview.trim().isEmpty
                                ? 'Tap to open and continue writing this chapter...'
                                : preview,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: def.bodyFontFamily,
                              fontSize: 12.5,
                              height: 1.35,
                              color: tokens.textSecondary,
                            ),
                          ),
                          if (moodName != null && moodName!.trim().isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: tokens.primaryAccent
                                    .withValues(alpha: isNight ? 0.24 : 0.12),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  ClipOval(
                                    child: Image.asset(
                                      def.assets.moodAssetFor(moodName!),
                                      width: 15,
                                      height: 15,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) => Icon(
                                        Icons.eco_rounded,
                                        size: 13,
                                        color: tokens.primaryAccent,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    moodName!,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: tokens.textPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),

                    // ── Right Storybook Scene Thumbnail + Heart Button ──
                    if (showArtwork) ...[
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 98,
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(14),
                                child: Image.asset(
                                  artPath,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => Container(
                                    color: tokens.surfaceSecondary,
                                  ),
                                ),
                              ),
                            ),
                            if (onToggleFavorite != null)
                              Positioned(
                                top: 4,
                                right: 4,
                                child: GestureDetector(
                                  onTap: () {
                                    AppHaptics.selection();
                                    onToggleFavorite!();
                                  },
                                  child: Container(
                                    width: 28,
                                    height: 28,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color:
                                          Colors.white.withValues(alpha: 0.92),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black
                                              .withValues(alpha: 0.14),
                                          blurRadius: 4,
                                        ),
                                      ],
                                    ),
                                    child: Icon(
                                      isFavorite
                                          ? Icons.favorite_rounded
                                          : Icons.favorite_border_rounded,
                                      size: 16,
                                      color: isFavorite
                                          ? const Color(0xFFE11D48)
                                          : const Color(0xFF6B5E54),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),

          // Decorative 3D Vintage Binding Rings on Left Edge (Storybook/Typewriter)
          if (hasRings)
            Positioned(
              left: 0,
              top: 18,
              bottom: 18,
              width: 16,
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _VintageBindingRingsPainter(
                    ringColor: tokens.ornamentGold,
                    holeColor: tokens.deepAccent.withValues(alpha: 0.45),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _VintageBindingRingsPainter extends CustomPainter {
  const _VintageBindingRingsPainter({
    required this.ringColor,
    required this.holeColor,
  });

  final Color ringColor;
  final Color holeColor;

  @override
  void paint(Canvas canvas, Size size) {
    const ringCount = 3;
    final holePaint = Paint()..color = holeColor;
    final ringPaint = Paint()
      ..color = ringColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;

    for (var i = 0; i < ringCount; i++) {
      final y = ringCount == 1
          ? size.height / 2
          : (size.height * (i / (ringCount - 1)));
      // Punched paper hole
      canvas.drawCircle(Offset(11.5, y), 3.1, holePaint);
      // Curved brass binding hoop
      final path = Path()
        ..moveTo(2.0, y - 3.0)
        ..quadraticBezierTo(7.5, y - 5.5, 11.5, y);
      canvas.drawPath(path, ringPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _VintageBindingRingsPainter oldDelegate) =>
      oldDelegate.ringColor != ringColor || oldDelegate.holeColor != holeColor;
}

/// Signature stitched Cognac Leather / Carved Jade / Luminous Glass Write CTA button.
class SanctuaryWriteButton extends StatelessWidget {
  const SanctuaryWriteButton({
    super.key,
    required this.def,
    required this.isNight,
    required this.onTap,
    this.labelOverride,
  });

  final SanctuaryThemeDefinition def;
  final bool isNight;
  final VoidCallback onTap;
  final String? labelOverride;

  @override
  Widget build(BuildContext context) {
    final tokens = def.tokensFor(isNight);
    final label = labelOverride ?? def.writeCtaLabel;
    final isStitchedLeather =
        def.writeButtonStyle == SanctuaryWriteButtonStyle.cognacLeatherCapsule ||
            def.writeButtonStyle == SanctuaryWriteButtonStyle.brassTypewriterBar;

    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            AppHaptics.mediumImpact();
            onTap();
          },
          borderRadius: BorderRadius.circular(30),
          child: Container(
            height: 58,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(30),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  tokens.primaryAccent,
                  tokens.deepAccent,
                ],
              ),
              border: Border.all(
                color: tokens.ornamentGold.withValues(alpha: 0.78),
                width: 1.4,
              ),
              boxShadow: [
                BoxShadow(
                  color: tokens.deepAccent.withValues(alpha: 0.42),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(29),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (def.assets.leatherTexture != null && isStitchedLeather)
                    Opacity(
                      opacity: 0.34,
                      child: Image.asset(
                        def.assets.leatherTexture!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                      ),
                    ),
                  if (isStitchedLeather)
                    CustomPaint(
                      painter: _StitchedCapsuleBorderPainter(
                        color: tokens.ornamentGold.withValues(alpha: 0.75),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 22),
                    child: Row(
                      children: [
                        if (def.assets.featherDecoration != null)
                          Image.asset(
                            def.assets.featherDecoration!,
                            width: 24,
                            height: 24,
                            errorBuilder: (_, __, ___) => const Icon(
                              Icons.edit_outlined,
                              color: Color(0xFFFFF6E4),
                              size: 22,
                            ),
                          )
                        else
                          const Icon(
                            Icons.edit_outlined,
                            color: Color(0xFFFFF6E4),
                            size: 22,
                          ),
                        Container(
                          width: 1,
                          height: 22,
                          margin: const EdgeInsets.symmetric(horizontal: 14),
                          color: Colors.white.withValues(alpha: 0.35),
                        ),
                        Expanded(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: def.headingFontFamily ?? 'serif',
                              fontSize: 19,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFFFFF8EB),
                              letterSpacing: 0.2,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.arrow_forward_rounded,
                          color: Color(0xFFFFF8EB),
                          size: 22,
                        ),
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
}

class _StitchedCapsuleBorderPainter extends CustomPainter {
  const _StitchedCapsuleBorderPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(5, 5, size.width - 10, size.height - 10),
      const Radius.circular(24),
    );
    final path = Path()..addRRect(rrect);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    for (final metric in path.computeMetrics()) {
      double distance = 0;
      const dash = 5.0;
      const gap = 4.0;
      while (distance < metric.length) {
        final next = (distance + dash).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _StitchedCapsuleBorderPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Decorative inspirational quote panel with subtle mountain/botanical artwork.
class SanctuaryQuotePanel extends StatelessWidget {
  const SanctuaryQuotePanel({
    super.key,
    required this.def,
    required this.isNight,
  });

  final SanctuaryThemeDefinition def;
  final bool isNight;

  @override
  Widget build(BuildContext context) {
    final tokens = def.tokensFor(isNight);
    return SanctuarySurfaceCard(
      def: def,
      isNight: isNight,
      borderRadius: 20,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      child: Row(
        children: [
          if (def.assets.quoteSketch != null)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Opacity(
                opacity: isNight ? 0.65 : 0.85,
                child: Image.asset(
                  def.assets.quoteSketch!,
                  width: 56,
                  height: 44,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => Icon(
                    Icons.landscape_outlined,
                    size: 32,
                    color: tokens.ornamentGold,
                  ),
                ),
              ),
            ),
          Expanded(
            child: Column(
              children: [
                Text(
                  def.quoteText,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: def.headingFontFamily ?? 'serif',
                    fontSize: 15,
                    fontStyle: FontStyle.italic,
                    fontWeight: FontWeight.w500,
                    height: 1.35,
                    color: tokens.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 28,
                      height: 1,
                      color: tokens.ornamentGold.withValues(alpha: 0.55),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Icon(
                        Icons.auto_awesome_outlined,
                        size: 13,
                        color: tokens.ornamentGold,
                      ),
                    ),
                    Container(
                      width: 28,
                      height: 1,
                      color: tokens.ornamentGold.withValues(alpha: 0.55),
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
}
