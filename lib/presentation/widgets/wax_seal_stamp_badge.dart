import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/date_format.dart';
import '../../services/security/stamp_service.dart';
import '../engine/wax_seal_studio_renderer.dart';
import '../providers/customization_providers.dart';

/// Refined Wax Studio seal treatment displayed cleanly beneath the last line
/// of a sealed diary entry or private letter (`reference/Wax-Studio.jpg`).
///
/// Renders the exact immutable [StampData.design] snapshot (shape, motif,
/// border, wax pigment, finish, underlay, patina, monogram or custom sign)
/// centered between fine hairline rules with one localized stamp timestamp.
class WaxSealStampBadge extends ConsumerWidget {
  const WaxSealStampBadge({
    super.key,
    required this.stampData,
    this.sealSize = 112,
  });

  final StampData stampData;
  final double sealSize;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final custom = ref.watch(appCustomizationsProvider);
    final liteMode = custom.effectiveLiteMode;

    final ruleColor = isDark
        ? const Color(0xFF80603F)
        : const Color(0xFFA68966).withValues(alpha: 0.72);
    final flareColor = isDark
        ? const Color(0xFFEFC587)
        : const Color(0xFFB47832);
    final captionColor = isDark
        ? const Color(0xFFE5C69D)
        : const Color(0xFF6B543E);

    final timestamp =
        'Sealed on ${DiaryDateFormat.shortDate(stampData.stampedAt)} at ${DiaryDateFormat.time(stampData.stampedAt)}';

    return Semantics(
      label: timestamp,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Expanded(
                  child: _HairlineWithFlare(
                    lineColor: ruleColor,
                    flareColor: flareColor,
                    flareOnLeft: true,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: WaxSealVisual(
                    key: const Key('wax_seal_stamp_visual'),
                    snapshot: stampData.design,
                    size: sealSize,
                    liteMode: liteMode,
                    rasterSize: 224,
                  ),
                ),
                Expanded(
                  child: _HairlineWithFlare(
                    lineColor: ruleColor,
                    flareColor: flareColor,
                    flareOnLeft: false,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              timestamp,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'WaxLora',
                fontFamilyFallback: const ['serif'],
                fontStyle: FontStyle.italic,
                fontSize: 13,
                color: captionColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HairlineWithFlare extends StatelessWidget {
  const _HairlineWithFlare({
    required this.lineColor,
    required this.flareColor,
    required this.flareOnLeft,
  });

  final Color lineColor;
  final Color flareColor;
  final bool flareOnLeft;

  @override
  Widget build(BuildContext context) {
    final flare = CustomPaint(
      size: const Size(10, 10),
      painter: _StarFlarePainter(color: flareColor),
    );
    final line = Expanded(
      child: Container(
        height: 1,
        color: lineColor,
      ),
    );
    return Row(
      children: flareOnLeft
          ? [flare, const SizedBox(width: 4), line]
          : [line, const SizedBox(width: 4), flare],
    );
  }
}

class _StarFlarePainter extends CustomPainter {
  const _StarFlarePainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final r = size.width / 2;
    final p = Path()
      ..moveTo(cx, cy - r)
      ..quadraticBezierTo(cx + r * 0.14, cy - r * 0.14, cx + r, cy)
      ..quadraticBezierTo(cx + r * 0.14, cy + r * 0.14, cx, cy + r)
      ..quadraticBezierTo(cx - r * 0.14, cy + r * 0.14, cx - r, cy)
      ..quadraticBezierTo(cx - r * 0.14, cy - r * 0.14, cx, cy - r)
      ..close();
    canvas.drawPath(p, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_StarFlarePainter old) => old.color != color;
}
