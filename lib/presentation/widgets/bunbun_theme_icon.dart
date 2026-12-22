import 'package:flutter/material.dart';

import '../../core/theme_engine/sanctuary_theme_id.dart';
import '../../core/theme_engine/sanctuary_visual_scope.dart';

/// Renders the user-supplied BunBun Study Buddy icon (`bunbun_icon.svg` /
/// `bunbun_icon.png`) automatically color-matched to the active UI theme's
/// palette (cap, daisy kerchief, outline, and blush).
class BunBunThemeIcon extends StatelessWidget {
  const BunBunThemeIcon({
    super.key,
    this.size = 28.0,
    this.themeId,
  });

  final double size;
  final SanctuaryThemeId? themeId;

  /// Returns the bundled 256×256 transparent PNG matched to [themeId].
  static String assetFor(SanctuaryThemeId themeId) => switch (themeId) {
        SanctuaryThemeId.classic => 'assets/bunbun/icons/bunbun_classic.png',
        SanctuaryThemeId.storybook => 'assets/bunbun/icons/bunbun_storybook.png',
        SanctuaryThemeId.typewriter => 'assets/bunbun/icons/bunbun_typewriter.png',
        SanctuaryThemeId.etherealGlass =>
          'assets/bunbun/icons/bunbun_ethereal_glass.png',
        SanctuaryThemeId.jadeSerenity =>
          'assets/bunbun/icons/bunbun_jade_serenity.png',
        SanctuaryThemeId.myWorld => 'assets/bunbun/icons/bunbun_my_world.png',
      };

  @override
  Widget build(BuildContext context) {
    final resolved =
        SanctuaryVisualScope.resolveThemeId(context, override: themeId);
    final asset = assetFor(resolved);
    return Image.asset(
      asset,
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      semanticLabel: 'BunBun Study Buddy',
      errorBuilder: (_, __, ___) => Icon(
        Icons.cruelty_free_rounded,
        size: size * 0.78,
        color: Theme.of(context).colorScheme.primary,
      ),
    );
  }
}
