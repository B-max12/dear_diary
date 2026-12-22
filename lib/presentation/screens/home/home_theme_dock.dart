import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../../../core/theme/app_gif_icons.dart';
import '../../../core/theme_engine/sanctuary_theme_id.dart';
import '../../../domain/entities/app_customizations.dart';

typedef HomeDockItem = ({String label, String? gif, IconData icon});

/// Visual layer only. HomeShell owns the active route, titles and haptics.
/// Artwork is authored on a 360 x 68 grid. No text is baked into the images.
class HomeThemeDock extends StatelessWidget {
  const HomeThemeDock({
    super.key,
    required this.themeId,
    required this.night,
    required this.accent,
    required this.settings,
    required this.selectedIndex,
    required this.items,
    required this.onTap,
  }) : assert(selectedIndex >= 0 && selectedIndex < 4);

  final SanctuaryThemeId themeId;
  final bool night;
  final Color accent;
  final AppCustomizations settings;
  final int selectedIndex;
  final List<HomeDockItem> items;
  final ValueChanged<int> onTap;

  String get _mode => night ? 'night' : 'day';

  _Skin get _skin => switch (themeId) {
        SanctuaryThemeId.storybook => const _Skin(
            'book', 300, 47.3, 0xff5f4526, 0xff345327, 0xffffe8bc, 0xfff9e2a2,
          ),
        SanctuaryThemeId.jadeSerenity => const _Skin(
            'jade', 340, 49, 0xff235245, 0xff164b36, 0xffc5e6d6, 0xffffdf98,
          ),
        SanctuaryThemeId.typewriter => const _Skin(
            'keys', 165, 49.6, 0xfff6d4a2, 0xfffff1cd, 0xffedd0a0, 0xffffebb9,
          ),
        SanctuaryThemeId.etherealGlass => const _Skin(
            'glass', 360, 47.1, 0xff51397a, 0xffffffff, 0xfff8f4ff, 0xffffffff,
          ),
        SanctuaryThemeId.myWorld => const _Skin(
            'tiles', 290, 48, 0xff342d43, 0xff29233d, 0xfffffdf8, 0xffffffff,
          ),
        SanctuaryThemeId.classic => const _Skin(
            'folio', 245, 47.8, 0xff6b5342, 0xff6f391e, 0xffecd8bf, 0xffffeac7,
          ),
      };

  Curve get _curve => themeId == SanctuaryThemeId.etherealGlass
      ? Curves.easeInOut
      : Curves.easeOutCubic;

  @override
  Widget build(BuildContext context) {
    assert(items.length == 4);
    final still = settings.effectiveLiteMode ||
        MediaQuery.disableAnimationsOf(context);
    final duration = still ? Duration.zero : Duration(milliseconds: _skin.ms);
    final scale = MediaQuery.textScalerOf(context).scale(11.5) / 11.5;
    final h = 68.0 + (scale - 1).clamp(0.0, 1.4).toDouble() * 23.0;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 2, 12, 6),
        child: Align(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: SizedBox(
              height: h,
              child: LayoutBuilder(builder: (context, bounds) {
                final w = bounds.maxWidth;
                final margin = w / 36.0;
                final slot = (w - 2 * margin) / 4;
                final lens = math.min(80.0, slot - 1.0);
                return RepaintBoundary(
                  child: ClipRect(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (themeId != SanctuaryThemeId.myWorld)
                          _surface('${_skin.art}_$_mode', w, h),
                        if (themeId == SanctuaryThemeId.etherealGlass ||
                            themeId == SanctuaryThemeId.classic)
                          AnimatedPositionedDirectional(
                            duration: duration,
                            curve: _curve,
                            start: margin + selectedIndex * slot + (slot - lens) / 2,
                            width: lens,
                            top: 0,
                            bottom: 0,
                            child: _image(
                              themeId == SanctuaryThemeId.classic
                                  ? 'tab_$_mode'
                                  : 'lens',
                              lens,
                              h,
                            ),
                          ),
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: margin),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (var i = 0; i < items.length; ++i)
                                Expanded(
                                  child: _button(
                                    context, i, slot, h, duration, still,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }

  Widget _image(
    String name,
    double w,
    double h, {
    double alpha = 1,
    Color? tint,
  }) {
    return Image.asset(
      'assets/home_docks/$name.png',
      width: w,
      height: h,
      fit: BoxFit.fill,
      filterQuality: FilterQuality.medium,
      gaplessPlayback: true,
      excludeFromSemantics: true,
      color: tint,
      colorBlendMode: tint == null ? null : BlendMode.srcATop,
      opacity: alpha == 1 ? null : AlwaysStoppedAnimation<double>(alpha),
    );
  }

  // Restrict the blur to the interior, away from the transparent artwork.
  // Keep the four detached cards free of separate backdrop passes.
  Widget _surface(String name, double w, double h, {bool card = false}) {
    if (!settings.shouldUseBlur) return _image(name, w, h);
    final light = settings.lighterLiquidGlass;
    final tint = switch (settings.glassStyle) {
      LiquidGlassStyle.smoke => const Color(0xff222838)
          .withValues(alpha: light ? .08 : .15),
      LiquidGlassStyle.tinted => accent.withValues(alpha: light ? .08 : .13),
      LiquidGlassStyle.clear || LiquidGlassStyle.frost => null,
    };
    final alpha = switch (settings.glassStyle) {
      LiquidGlassStyle.clear => light ? .80 : .85,
      LiquidGlassStyle.frost => light ? .88 : .94,
      LiquidGlassStyle.smoke || LiquidGlassStyle.tinted => light ? .85 : .91,
    };
    final art = _image(name, w, h, alpha: alpha, tint: tint);
    if (card) return art;
    final blur = light ? 7.0 : 12.0;
    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          left: 8,
          right: 8,
          top: h * .16,
          bottom: h * .18,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(
              themeId == SanctuaryThemeId.etherealGlass ? h / 2 : 9,
            ),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
              child: const SizedBox.expand(),
            ),
          ),
        ),
        art,
      ],
    );
  }

  Widget _button(
    BuildContext context,
    int index,
    double w,
    double h,
    Duration duration,
    bool still,
  ) {
    final item = items[index];
    final selected = selectedIndex == index;
    void choose() => onTap(index);

    return Semantics(
      key: ValueKey('home_dock_$index'),
      button: true,
      selected: selected,
      label: item.label,
      onTap: choose,
      excludeSemantics: true,
      child: Tooltip(
        excludeFromSemantics: true,
        message: item.label,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: choose,
            excludeFromSemantics: true,
            borderRadius: BorderRadius.circular(16),
            splashFactory: NoSplash.splashFactory,
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(end: selected ? 1.0 : 0.0),
              duration: duration,
              curve: _curve,
              builder: (context, value, _) {
                final pulse = math.sin(math.pi * value);
                final lift = themeId == SanctuaryThemeId.myWorld
                    ? -3.9 * value - 2 * pulse
                    : 0.0;
                return Transform.translate(
                  offset: Offset(0, lift),
                  transformHitTests: false,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      ..._layers(index, w, h, value, pulse, still),
                      _label(context, item.label, w, h, selected, value),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _label(
    BuildContext context,
    String label,
    double w,
    double h,
    bool selected,
    double weight,
  ) {
    final mono = themeId == SanctuaryThemeId.typewriter;
    final serif = themeId == SanctuaryThemeId.jadeSerenity ||
        themeId == SanctuaryThemeId.classic;
    final textSize = mono ? 10.7 : (serif ? 11.4 : 11.75);
    final bright = themeId == SanctuaryThemeId.etherealGlass
        ? weight > .5
        : selected;
    final color = night
        ? (bright ? _skin.nightOn : _skin.nightOff)
        : (bright ? _skin.dayOn : _skin.dayOff);
    final showCaps = mono &&
        const {'Timeline', 'Calendar', 'Safina', 'More'}.contains(label);
    final inset = themeId == SanctuaryThemeId.myWorld ||
            themeId == SanctuaryThemeId.etherealGlass
        ? math.max(3.0, (w - 66) / 2)
        : 3.0;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final room = 18.0 + (h - 68) * .85;
    return Positioned(
      left: inset,
      right: inset,
      top: _skin.labelY * h / 68 - room / 2 - (isRtl ? 1.0 : 0.0),
      height: room,
      child: Center(
        child: Text(
          showCaps ? label.toUpperCase() : label,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: (Theme.of(context).textTheme.labelSmall ?? const TextStyle())
              .copyWith(
            fontFamily: showCaps ? 'monospace' : (serif ? 'serif' : null),
            letterSpacing: 0,
            height: 1.12,
            color: Color(color),
            fontSize: textSize,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
          ),
        ),
      ),
    );
  }

  List<Widget> _layers(
    int i, double w, double h, double t, double pulse, bool still,
  ) {
    final out = <Widget>[];
    final sy = h / 68;
    final iconMode = t > .5 ? 'on' : _mode;

    void place(Widget child, double y, double width, double height) {
      out.add(Positioned(
        left: (w - width) / 2,
        top: y * sy - height / 2,
        width: width,
        height: height,
        child: child,
      ));
    }

    void icon(String name, double y, double size, [double angle = 0]) {
      final image = _image(name, size, size);
      place(
        angle == 0 ? image : Transform.rotate(angle: angle, child: image),
        y, size, size,
      );
    }

    switch (themeId) {
      case SanctuaryThemeId.storybook:
        if (t > 0) {
          place(_image('ribbon', 80, h, alpha: t), 34 - 14 * (1 - t), 80, h);
        }
        icon('book_$i', 22 - t - pulse * 1.5, 37 + 1.5 * t,
            (i.isEven ? 1 : -1) * .12 * pulse);
      case SanctuaryThemeId.jadeSerenity:
        if (t > 0) {
          final scale = .65 + .35 * t + .12 * pulse;
          place(
            Transform.scale(
              scale: scale,
              alignment: const Alignment(0, -12 / 34),
              child: _image('lotus', 80, h, alpha: t),
            ),
            34, 80, h,
          );
        }
        icon('jade_${i}_$iconMode', 23.8 - 1.8 * t, 38);
      case SanctuaryThemeId.typewriter:
        final size = 38 - 1.4 * t - 2 * pulse;
        final y = 23.1 + t + 1.7 * pulse;
        place(_image('key_$i', size, size), y, size, size);
        if (t > 0) {
          place(_image('key_${i}_on', size, size, alpha: t), y, size, size);
        }
      case SanctuaryThemeId.etherealGlass:
        icon('glass_${i}_$iconMode', 24.6, 37 + 3 * t + 1.4 * pulse);
      case SanctuaryThemeId.myWorld:
        final card = math.min(w + 1.5, 80.0);
        if (t > 0) {
          place(
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(17),
                color: accent.withValues(alpha: t),
              ),
            ),
            33, card, 58 * sy,
          );
        }
        place(
          _surface('tile_${i}_$_mode', card, 64 * sy, card: true),
          34, card, 64 * sy,
        );
        icon('sticker_$i', 24.5, 36 + 2 * t, (i.isEven ? -1 : 1) * .12 * pulse);
        if (t > 0) {
          place(
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(2),
                color: accent.withValues(alpha: t),
              ),
            ),
            57, 18, 2.3,
          );
        }
      case SanctuaryThemeId.classic:
        final gifSize = 25.4 + 2.6 * t;
        final item = items[i];
        final face = still
            ? Icon(item.icon, color: const Color(0xff673d24), size: 21)
            : AnimatedGifIcon(
                item.gif,
                size: gifSize,
                circular: true,
                padding: 1.75,
                fallbackIcon: item.icon,
                fallbackColor: const Color(0xff673d24),
              );
        place(
          DecoratedBox(
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
            ),
            child: Center(child: face),
          ),
          25.5 - 1.6 * pulse, gifSize, gifSize,
        );
    }
    return out;
  }
}

class _Skin {
  const _Skin(
    this.art, this.ms, this.labelY, this.dayOff, this.dayOn,
    this.nightOff, this.nightOn,
  );
  final String art;
  final int ms;
  final double labelY;
  final int dayOff;
  final int dayOn;
  final int nightOff;
  final int nightOn;
}
