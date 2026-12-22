import 'package:flutter/material.dart';

import '../../core/theme_engine/sanctuary_theme_id.dart';
import '../../core/theme_engine/sanctuary_visual_scope.dart';

/// Maps Unicode emojis (and StoryPad feeling keys) to the 50 high-resolution
/// illustrated StoryPad `assets/emoji-64/*.png` sprites, and renders them with
/// an interactive spring-bounce & subtle breathing animation.
class StoryPadEmojiCatalog {
  StoryPadEmojiCatalog._();

  static const Map<String, String> emojiToAsset = {
    '😊': 'assets/emoji-64/smiling-face-with-smiling-eyes-64x64-1395594.png',
    '😄': 'assets/emoji-64/grinning-face-with-smiling-eyes-64x64-1395548.png',
    '😁': 'assets/emoji-64/beaming-face-with-smiling-eyes-64x64-1395554.png',
    '😀': 'assets/emoji-64/grinning-face-64x64-1395591.png',
    '😆': 'assets/emoji-64/grinning-squinting-face-64x64-1395574.png',
    '😅': 'assets/emoji-64/grinning-face-with-sweat-64x64-1395555.png',
    '😂': 'assets/emoji-64/face-with-tears-of-joy-64x64-1395560.png',
    '🙂': 'assets/emoji-64/slightly-smiling-face-64x64-1395552.png',
    '😉': 'assets/emoji-64/winking-face-64x64-1395551.png',
    '😇': 'assets/emoji-64/smiling-face-with-halo-64x64-1395582.png',
    '🥰': 'assets/emoji-64/smiling-face-with-hearts-64x64-1395545.png',
    '😍': 'assets/emoji-64/smiling-face-with-heart-eyes-64x64-1395589.png',
    '🤩': 'assets/emoji-64/star-struck-64x64-1395565.png',
    '😘': 'assets/emoji-64/face-blowing-a-kiss-64x64-1395556.png',
    '😋': 'assets/emoji-64/face-savoring-food-64x64-1395567.png',
    '😛': 'assets/emoji-64/face-with-tongue-64x64-1395588.png',
    '😜': 'assets/emoji-64/winking-face-with-tongue-64x64-1395583.png',
    '🤪': 'assets/emoji-64/zany-face-64x64-1395572.png',
    '😝': 'assets/emoji-64/squinting-face-with-tongue-64x64-1395581.png',
    '🤑': 'assets/emoji-64/money-mouth-face-64x64-1395557.png',
    '🥳': 'assets/emoji-64/smiling-face-with-hearts-64x64-1395545.png',
    '😎': 'assets/emoji-64/smiling-face-with-sunglasses-64x64-1395549.png',
    '🤓': 'assets/emoji-64/nerd-face-64x64-1395568.png',
    '🧐': 'assets/emoji-64/face-with-monocle-64x64-1395562.png',
    '😏': 'assets/emoji-64/smirking-face-64x64-1395593.png',
    '😐': 'assets/emoji-64/neutral-face-64x64-1395585.png',
    '😑': 'assets/emoji-64/expressionless-face-64x64-1395580.png',
    '😶': 'assets/emoji-64/face-without-mouth-64x64-1395577.png',
    '🙄': 'assets/emoji-64/face-with-rolling-eyes-64x64-1395546.png',
    '🤨': 'assets/emoji-64/face-with-raised-eyebrow-64x64-1395571.png',
    '🤔': 'assets/emoji-64/face-with-raised-eyebrow-64x64-1395571.png',
    '😬': 'assets/emoji-64/grimacing-face-64x64-1395576.png',
    '😔': 'assets/emoji-64/disappointed-face-64x64-1395587.png',
    '😞': 'assets/emoji-64/disappointed-face-64x64-1395587.png',
    '😓': 'assets/emoji-64/downcast-face-with-sweat-64x64-1395586.png',
    '🥺': 'assets/emoji-64/crying-face-64x64-1395579.png',
    '😢': 'assets/emoji-64/crying-face-64x64-1395579.png',
    '😭': 'assets/emoji-64/loudly-crying-face-64x64-1395592.png',
    '😤': 'assets/emoji-64/pouting-face-64x64-1395575.png',
    '😡': 'assets/emoji-64/pouting-face-64x64-1395575.png',
    '🤬': 'assets/emoji-64/face-with-symbols-on-mouth-64x64-1395550.png',
    '😈': 'assets/emoji-64/smiling-face-with-horns-64x64-1395558.png',
    '😴': 'assets/emoji-64/sleeping-face-64x64-1395590.png',
    '🥱': 'assets/emoji-64/tired-face-64x64-1395547.png',
    '😫': 'assets/emoji-64/tired-face-64x64-1395547.png',
    '😩': 'assets/emoji-64/confounded-face-64x64-1395561.png',
    '🤤': 'assets/emoji-64/drooling-face-64x64-1395566.png',
    '😮': 'assets/emoji-64/face-with-open-mouth-64x64-1395578.png',
    '😰': 'assets/emoji-64/fearful-face-64x64-1395553.png',
    '😨': 'assets/emoji-64/fearful-face-64x64-1395553.png',
    '😱': 'assets/emoji-64/fearful-face-64x64-1395553.png',
    '😕': 'assets/emoji-64/confused-face-64x64-1395584.png',
    '😳': 'assets/emoji-64/flushed-face-64x64-1395564.png',
    '😵': 'assets/emoji-64/dizzy-face-64x64-1395573.png',
    '🤢': 'assets/emoji-64/nauseated-face-64x64-1395559.png',
    '🤮': 'assets/emoji-64/face-vomiting-64x64-1395569.png',
    '😷': 'assets/emoji-64/face-with-medical-mask-64x64-1395570.png',
    '🤒': 'assets/emoji-64/face-with-head-bandage-64x64-1395563.png',
    '🤕': 'assets/emoji-64/face-with-head-bandage-64x64-1395563.png',
    // Default lookup mood symbols mapped to matching 50-pack artwork
    '❤️': 'assets/emoji-64/smiling-face-with-hearts-64x64-1395545.png',
    '❤': 'assets/emoji-64/smiling-face-with-hearts-64x64-1395545.png',
    '✨': 'assets/emoji-64/smiling-face-with-halo-64x64-1395582.png',
    '😌': 'assets/emoji-64/smiling-face-with-smiling-eyes-64x64-1395594.png',
    '🙏': 'assets/emoji-64/smiling-face-with-halo-64x64-1395582.png',
    '🎉': 'assets/emoji-64/star-struck-64x64-1395565.png',
    '💪': 'assets/emoji-64/smiling-face-with-sunglasses-64x64-1395549.png',
    '🌸': 'assets/emoji-64/slightly-smiling-face-64x64-1395552.png',
    '🔥': 'assets/emoji-64/star-struck-64x64-1395565.png',
    '💭': 'assets/emoji-64/face-with-raised-eyebrow-64x64-1395571.png',
    '🌧️': 'assets/emoji-64/downcast-face-with-sweat-64x64-1395586.png',
  };

  static String? assetFor(
    String emojiOrKey, {
    SanctuaryThemeId themeId = SanctuaryThemeId.classic,
  }) {
    final base = emojiToAsset[emojiOrKey.trim()];
    if (base == null) return null;
    if (themeId == SanctuaryThemeId.classic ||
        !base.startsWith('assets/emoji-64/')) {
      return base;
    }
    final folder = switch (themeId) {
      SanctuaryThemeId.etherealGlass => 'assets/themed_moods/eg',
      SanctuaryThemeId.jadeSerenity => 'assets/themed_moods/js',
      SanctuaryThemeId.myWorld => 'assets/themed_moods/mw',
      SanctuaryThemeId.storybook => 'assets/themed_moods/sb',
      SanctuaryThemeId.typewriter => 'assets/themed_moods/tw',
      SanctuaryThemeId.classic => 'assets/emoji-64',
    };
    final filename = base.substring('assets/emoji-64/'.length);
    return '$folder/$filename';
  }
}

/// Interactive, animated emoji/icon widget that renders the active UI theme's
/// 50 illustrated mood PNG sprites (falling back to Classic `assets/emoji-64/`
/// and crisp Unicode emoji) with a playful spring bounce on mount and tap.
class AnimatedStoryPadEmoji extends StatefulWidget {
  const AnimatedStoryPadEmoji({
    super.key,
    required this.emoji,
    this.size = 24.0,
    this.interactive = false,
    this.onTap,
    this.themeId,
  });

  final String emoji;
  final double size;
  final bool interactive;
  final VoidCallback? onTap;
  final SanctuaryThemeId? themeId;

  @override
  State<AnimatedStoryPadEmoji> createState() => _AnimatedStoryPadEmojiState();
}

class _AnimatedStoryPadEmojiState extends State<AnimatedStoryPadEmoji>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
    _scale = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.78, end: 1.16), weight: 55),
      TweenSequenceItem(tween: Tween(begin: 1.16, end: 0.95), weight: 25),
      TweenSequenceItem(tween: Tween(begin: 0.95, end: 1.0), weight: 20),
    ]).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));
    _controller.forward();
  }

  @override
  void didUpdateWidget(covariant AnimatedStoryPadEmoji oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.emoji != widget.emoji) {
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _triggerBounce() {
    _controller.forward(from: 0.0);
    widget.onTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    final resolvedTheme =
        SanctuaryVisualScope.resolveThemeId(context, override: widget.themeId);
    final asset =
        StoryPadEmojiCatalog.assetFor(widget.emoji, themeId: resolvedTheme);
    final fallbackClassic = StoryPadEmojiCatalog.assetFor(widget.emoji);
    final child = Semantics(
      label: widget.emoji,
      child: ScaleTransition(
      scale: _scale,
      child: asset != null
          ? Image.asset(
              asset,
              width: widget.size,
              height: widget.size,
              filterQuality: FilterQuality.medium,
              errorBuilder: (_, __, ___) {
                if (fallbackClassic != null && fallbackClassic != asset) {
                  return Image.asset(
                    fallbackClassic,
                    width: widget.size,
                    height: widget.size,
                    filterQuality: FilterQuality.medium,
                    errorBuilder: (_, __, ___) => Text(
                      widget.emoji,
                      style: TextStyle(fontSize: widget.size * 0.85),
                    ),
                  );
                }
                return Text(
                  widget.emoji,
                  style: TextStyle(fontSize: widget.size * 0.85),
                );
              },
            )
          : Text(
              widget.emoji,
              style: TextStyle(fontSize: widget.size * 0.85),
            ),
      ),
    );

    if (!widget.interactive && widget.onTap == null) {
      return child;
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _triggerBounce,
      child: child,
    );
  }
}

