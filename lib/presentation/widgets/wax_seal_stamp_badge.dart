import 'package:flutter/material.dart';
import '../../core/utils/date_format.dart';
import '../../services/security/stamp_service.dart';
import '../engine/wax_seal_3d_painter.dart';

/// Decorative wax seal stamp badge displayed at the bottom of a sealed entry or letter.
class WaxSealStampBadge extends StatelessWidget {
  const WaxSealStampBadge({
    super.key,
    required this.stampData,
  });

  final StampData stampData;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    SealMotif motif = SealMotif.quillInk;
    try {
      motif = SealMotif.values.byName(stampData.motif);
    } catch (_) {}

    WaxColor color = WaxColor.crimson;
    try {
      color = WaxColor.all.firstWhere(
        (c) => c.name.toLowerCase() == stampData.waxColor.toLowerCase(),
        orElse: () => WaxColor.crimson,
      );
    } catch (_) {}

    final design = SealDesign(
      shape: SealShape.circle,
      motif: motif,
      border: SealBorder.ropeTwist,
      waxColor: color,
      initialsText: stampData.initials,
    );

    final goldColor = isDark ? const Color(0xFFD4AF37) : const Color(0xFFB45309);
    final cardBg = isDark
        ? const Color(0xFF1C1917).withValues(alpha: 0.8)
        : const Color(0xFFFFFDF5);

    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
        padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 20),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: goldColor.withValues(alpha: 0.35),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.08),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 100,
              height: 100,
              child: CustomPaint(
                painter: WaxSeal3DPainter(
                  design: design,
                  sheenPhase: 1.0,
                  size: 90.0,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              '✦ SEALED & PRESERVED ✦',
              style: TextStyle(
                color: goldColor,
                fontWeight: FontWeight.bold,
                fontSize: 12,
                letterSpacing: 2.0,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Stamped on ${DiaryDateFormat.shortDate(stampData.stampedAt)} at ${DiaryDateFormat.time(stampData.stampedAt)}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontSize: 11,
                fontStyle: FontStyle.italic,
              ),
            ),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: goldColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: goldColor.withValues(alpha: 0.2)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.lock_rounded, size: 12, color: goldColor),
                  const SizedBox(width: 4),
                  Text(
                    'Lifetime Read-Only Authenticity',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: goldColor,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
