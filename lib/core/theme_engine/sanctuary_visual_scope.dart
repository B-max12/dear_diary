import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'sanctuary_theme_id.dart';
import 'sanctuary_theme_provider.dart';

/// Lightweight [InheritedWidget] placed near the app root so shared icon and
/// mood widgets (`AnimatedGifIcon`, `AnimatedStoryPadEmoji`) automatically
/// resolve the active theme's asset pack without crashing in bare widget tests
/// that omit `ProviderScope`.
class SanctuaryVisualScope extends InheritedWidget {
  const SanctuaryVisualScope({
    super.key,
    required this.themeId,
    required super.child,
  });

  final SanctuaryThemeId themeId;

  static SanctuaryThemeId? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<SanctuaryVisualScope>()
        ?.themeId;
  }

  /// Resolves the active [SanctuaryThemeId] from [SanctuaryVisualScope] first,
  /// then safely checks an enclosing [ProviderScope] if present, and falls back
  /// to [SanctuaryThemeId.classic] in standalone unit tests.
  static SanctuaryThemeId resolveThemeId(
    BuildContext context, {
    SanctuaryThemeId? override,
  }) {
    if (override != null) return override;
    final scoped = maybeOf(context);
    if (scoped != null) return scoped;
    try {
      return ProviderScope.containerOf(context, listen: false)
          .read(activeSanctuaryIdProvider);
    } catch (_) {
      return SanctuaryThemeId.classic;
    }
  }

  @override
  bool updateShouldNotify(covariant SanctuaryVisualScope oldWidget) =>
      oldWidget.themeId != themeId;
}
