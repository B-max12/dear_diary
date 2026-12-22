import 'package:flutter/material.dart';

import '../../../core/theme_engine/sanctuary_theme_id.dart';

/// Indexed by the month being browsed, independent of the selected day or year.
/// The existing asset directories are already registered in pubspec.yaml.
String? calendarMonthAsset(SanctuaryThemeId theme, DateTime visibleMonth) {
  if (theme == SanctuaryThemeId.classic) return null;
  final folder = theme == SanctuaryThemeId.myWorld ? 'backgrounds' : 'headers';
  final month = visibleMonth.month.toString().padLeft(2, '0');
  return 'assets/themes/${theme.id}/$folder/calendar_$month.webp';
}

/// Only used in the Calendar tab. Keep the previous picture visible while the
/// next one decodes. A late completion cannot override a newer month choice.
class CalendarMonthArt extends StatefulWidget {
  const CalendarMonthArt({
    super.key,
    required this.themeId,
    required this.visibleMonth,
    required this.night,
    required this.lite,
    required this.fallbackAsset,
    required this.fallbackColor,
  });

  final SanctuaryThemeId themeId;
  final DateTime visibleMonth;
  final bool night;
  final bool lite;
  final String fallbackAsset;
  final Color fallbackColor;

  @override
  State<CalendarMonthArt> createState() => _CalendarMonthArtState();
}

class _CalendarMonthArtState extends State<CalendarMonthArt> {
  String? _wanted;
  String? _shown;
  int _request = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _update();
  }

  @override
  void didUpdateWidget(CalendarMonthArt oldWidget) {
    super.didUpdateWidget(oldWidget);
    _update();
  }

  void _update() {
    final path = calendarMonthAsset(widget.themeId, widget.visibleMonth);
    if (_wanted == path) return;
    _wanted = path;
    final serial = ++_request;
    if (path == null || _shown == null || widget.lite) {
      _shown = path;
      return;
    }
    if (path != _shown) _prepare(path, serial);
  }

  Future<void> _prepare(String path, int serial) async {
    var failed = false;
    await precacheImage(
      AssetImage(path),
      context,
      onError: (error, trace) { failed = true; },
    );
    if (!mounted || serial != _request) return;
    setState(() => _shown = failed ? null : path);
  }

  Widget _fallback() => Image.asset(
        widget.fallbackAsset,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        excludeFromSemantics: true,
        errorBuilder: (_, __, ___) => ColoredBox(color: widget.fallbackColor),
      );

  @override
  Widget build(BuildContext context) {
    if (widget.themeId == SanctuaryThemeId.classic) {
      return const SizedBox.shrink();
    }
    final path = _shown;
    final reduceMotion = widget.lite || MediaQuery.disableAnimationsOf(context);
    final paleDay = !widget.night &&
        (widget.themeId == SanctuaryThemeId.storybook ||
            widget.themeId == SanctuaryThemeId.jadeSerenity);
    final shade = paleDay
        ? const Color(0xfffff7e9)
        : switch (widget.themeId) {
            SanctuaryThemeId.typewriter => const Color(0xff24130b),
            SanctuaryThemeId.etherealGlass => const Color(0xff241344),
            _ => const Color(0xff091727),
          };

    final picture = SizedBox.expand(
      key: ValueKey<String>(path ?? widget.fallbackAsset),
      child: path == null
          ? _fallback()
          : Image.asset(
              path,
              fit: BoxFit.cover,
              alignment: const AlignmentDirectional(.32, 0),
              matchTextDirection: true,
              gaplessPlayback: true,
              excludeFromSemantics: true,
              errorBuilder: (_, __, ___) => _fallback(),
            ),
    );
    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(color: widget.fallbackColor),
          if (reduceMotion)
            picture
          else
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 280),
              switchInCurve: Curves.easeOut,
              switchOutCurve: Curves.linear,
              layoutBuilder: (current, previous) => Stack(
                fit: StackFit.expand,
                children: [
                  if (previous.isNotEmpty) previous.last,
                  if (current != null) current,
                ],
              ),
              child: picture,
            ),
          if (widget.night && path != null)
            ColoredBox(
              color: widget.themeId == SanctuaryThemeId.typewriter
                  ? const Color(0x55201114)
                  : const Color(0x79091535),
            ),
          // Leave the subject bright on the far side of the title.
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: AlignmentDirectional.centerStart,
                end: AlignmentDirectional.centerEnd,
                stops: const [0, .32, .65],
                colors: [
                  shade.withValues(alpha: paleDay ? .72 : .74),
                  shade.withValues(alpha: paleDay ? .55 : .61),
                  shade.withValues(alpha: 0),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
