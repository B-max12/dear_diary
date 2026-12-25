import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../domain/entities/wax_seal_snapshot.dart';
import 'wax_seal_studio_renderer.dart';

// ──────────────────────────────────────────────────────────────────────────────
//  WAX SEAL 3D PAINTER — Custom Wax Seal Workshop Rendering
//
//  Renders photorealistic 3D wax seals with:
//    • Wax blob shape with natural edge irregularity
//    • Embossed central motif with shadow & highlight
//    • Specular sheen highlight sweep
//    • Customizable seal shape, border, wax color, and motif
// ──────────────────────────────────────────────────────────────────────────────

/// Shape of the wax seal base.
enum SealShape {
  circle('Circle', '⭕'),
  oval('Oval', '🥚'),
  shield('Shield', '🛡️'),
  octagon('Octagon', '🛑'),
  heart('Heart', '❤️');

  const SealShape(this.label, this.emoji);
  final String label;
  final String emoji;
}

/// Central motif stamped into the wax.
enum SealMotif {
  quillInk('Quill & Ink', ''),
  initials('Monogram', ''),
  customSignature('Custom Sign', ''),
  botanicalBranch('Olive sprig', ''),
  crescentStar('Crescent & Star', ''),
  royalCrown('Royal crown', ''),
  compass('Compass rose', ''),
  laurelWreath('Laurel wreath', ''),
  geometricPattern('Rosette', ''),
  roseBlossom('Vintage rose', ''),
  skeletonKey('Secret key', ''),
  wiseOwl('Midnight owl', ''),
  monarchButterfly('Butterfly', ''),
  treeOfLife('Tree of life', ''),
  zodiacAries('Aries', ''),
  zodiacTaurus('Taurus', ''),
  zodiacGemini('Gemini', ''),
  zodiacCancer('Cancer', '');

  const SealMotif(this.label, this.emoji);
  final String label;
  final String emoji;
}

/// Metallic powder / leaf dusting brushed onto the raised embossing.
enum WaxDusting {
  none('Natural Wax', null),
  goldLeaf('Gold Leaf', Color(0xFFE5C158)),
  antiqueSilver('Silver Dust', Color(0xFFD6DCE5)),
  roseBronze('Rose Bronze', Color(0xFFD98A6C));

  const WaxDusting(this.label, this.tint);
  final String label;
  final Color? tint;
}

/// Botanical or ribbon underlay placed beneath the molten wax.
enum SealUnderlay {
  none('None', ''),
  satinRibbon('Crimson Ribbon', '🎀'),
  pressedLavender('Pressed Lavender', '🌿'),
  vintageTwine('Hemp Twine', '🧵');

  const SealUnderlay(this.label, this.emoji);
  final String label;
  final String emoji;
}

/// Border decoration around the seal edge.
enum SealBorder {
  ropeTwist('Rope Twist', '🪢'),
  laurelWreath('Laurel Wreath', '🌿'),
  greekKey('Greek Key', '🏛️'),
  plainBead('Plain Bead', '⚪'),
  doubleRing('Double Ring', '⭕');

  const SealBorder(this.label, this.emoji);
  final String label;
  final String emoji;
}

/// Predefined wax colors.
class WaxColor {
  const WaxColor({required this.name, required this.primary, required this.highlight, required this.shadow});

  final String name;
  final Color primary;
  final Color highlight;
  final Color shadow;

  static const crimson = WaxColor(
    name: 'Crimson',
    primary: Color(0xFF8B2519),
    highlight: Color(0xFFCD5C50),
    shadow: Color(0xFF5A1610),
  );

  static const forestGreen = WaxColor(
    name: 'Forest Green',
    primary: Color(0xFF2D5A1E),
    highlight: Color(0xFF5A8B40),
    shadow: Color(0xFF1A3510),
  );

  static const royalPurple = WaxColor(
    name: 'Royal Purple',
    primary: Color(0xFF5A1E6E),
    highlight: Color(0xFF8B4BA0),
    shadow: Color(0xFF3A1048),
  );

  static const midnightBlue = WaxColor(
    name: 'Midnight Blue',
    primary: Color(0xFF1E3A6E),
    highlight: Color(0xFF4A6EA0),
    shadow: Color(0xFF102448),
  );

  static const antiqueGold = WaxColor(
    name: 'Antique Gold',
    primary: Color(0xFF8B7328),
    highlight: Color(0xFFD4AF37),
    shadow: Color(0xFF5A4A18),
  );

  static const obsidianBlack = WaxColor(
    name: 'Obsidian Black',
    primary: Color(0xFF2A2A2A),
    highlight: Color(0xFF5A5A5A),
    shadow: Color(0xFF111111),
  );

  static const copperRose = WaxColor(
    name: 'Copper Rose',
    primary: Color(0xFFA45A49),
    highlight: Color(0xFFD98A76),
    shadow: Color(0xFF633226),
  );

  static const emeraldJade = WaxColor(
    name: 'Emerald Jade',
    primary: Color(0xFF14532D),
    highlight: Color(0xFF348C58),
    shadow: Color(0xFF0A2E18),
  );

  static const pearlWhite = WaxColor(
    name: 'Pearl Ivory',
    primary: Color(0xFFD6CFC2),
    highlight: Color(0xFFF5EFE6),
    shadow: Color(0xFF9A9080),
  );

  static const List<WaxColor> all = [
    crimson,
    forestGreen,
    royalPurple,
    midnightBlue,
    antiqueGold,
    obsidianBlack,
    copperRose,
    emeraldJade,
    pearlWhite,
  ];
}

/// Complete seal design configuration.
class SealDesign {
  const SealDesign({
    this.shape = SealShape.circle,
    this.motif = SealMotif.quillInk,
    this.border = SealBorder.ropeTwist,
    this.waxColor = WaxColor.crimson,
    this.initialsText = 'DD',
    this.dusting = WaxDusting.none,
    this.underlay = SealUnderlay.none,
    this.patinaIntensity = 0.0,
    this.customSignatureStrokes = const [],
    this.customSignatureId,
  });

  final SealShape shape;
  final SealMotif motif;
  final SealBorder border;
  final WaxColor waxColor;
  final String initialsText;
  final WaxDusting dusting;
  final SealUnderlay underlay;
  final double patinaIntensity;
  final List<List<List<double>>> customSignatureStrokes;
  final String? customSignatureId;

  WaxSealSnapshot toSnapshot() => WaxSealSnapshot(
        shape: shape.name,
        motif: motif.name,
        border: border.name,
        waxColorName: waxColor.name,
        initialsText: initialsText,
        dusting: dusting.name,
        underlay: underlay.name,
        patinaIntensity: patinaIntensity,
        customSignatureStrokes: customSignatureStrokes,
        customSignatureId: customSignatureId,
      );

  factory SealDesign.fromSnapshot(WaxSealSnapshot snap) =>
      SealDesign.fromJson(snap.toJson());

  SealDesign copyWith({
    SealShape? shape,
    SealMotif? motif,
    SealBorder? border,
    WaxColor? waxColor,
    String? initialsText,
    WaxDusting? dusting,
    SealUnderlay? underlay,
    double? patinaIntensity,
    List<List<List<double>>>? customSignatureStrokes,
    String? customSignatureId,
  }) =>
      SealDesign(
        shape: shape ?? this.shape,
        motif: motif ?? this.motif,
        border: border ?? this.border,
        waxColor: waxColor ?? this.waxColor,
        initialsText: initialsText ?? this.initialsText,
        dusting: dusting ?? this.dusting,
        underlay: underlay ?? this.underlay,
        patinaIntensity: patinaIntensity ?? this.patinaIntensity,
        customSignatureStrokes:
            customSignatureStrokes ?? this.customSignatureStrokes,
        customSignatureId: customSignatureId ?? this.customSignatureId,
      );

  Map<String, dynamic> toJson() => toSnapshot().toJson();

  factory SealDesign.fromJson(Map<String, dynamic> json) {
    final snap = WaxSealSnapshot.fromJson(json);
    SealShape shape = SealShape.circle;
    SealMotif motif = SealMotif.quillInk;
    SealBorder border = SealBorder.ropeTwist;
    WaxDusting dusting = WaxDusting.none;
    SealUnderlay underlay = SealUnderlay.none;

    try { shape = SealShape.values.byName(snap.shape); } catch (_) {}
    try { motif = SealMotif.values.byName(snap.motif); } catch (_) {}
    try { border = SealBorder.values.byName(snap.border); } catch (_) {}
    try { dusting = WaxDusting.values.byName(snap.dusting); } catch (_) {}
    try { underlay = SealUnderlay.values.byName(snap.underlay); } catch (_) {}

    final waxColor = WaxColor.all.firstWhere(
      (c) => c.name.toLowerCase() == snap.waxColorName.toLowerCase(),
      orElse: () => WaxColor.crimson,
    );

    return SealDesign(
      shape: shape,
      motif: motif,
      border: border,
      waxColor: waxColor,
      initialsText: snap.initialsText,
      dusting: dusting,
      underlay: underlay,
      patinaIntensity: snap.patinaIntensity,
      customSignatureStrokes: snap.customSignatureStrokes,
      customSignatureId: snap.customSignatureId,
    );
  }
}

/// Renders a photorealistic 3D wax seal using layered painting.
class WaxSeal3DPainter extends CustomPainter {
  const WaxSeal3DPainter({
    required this.design,
    this.sheenPhase = 0.0,
    this.size = 80.0,
  });

  final SealDesign design;

  /// Phase of the specular sheen animation (0.0 - 1.0).
  final double sheenPhase;
  final double size;

  @override
  void paint(Canvas canvas, Size canvasSize) {
    final center = Offset(canvasSize.width / 2, canvasSize.height / 2);
    final radius = size / 2;

    // ── Layer 0: Underlay (Ribbon / Pressed Lavender / Twine) ──
    _paintUnderlay(canvas, center, radius);

    // ── Unified die-conforming vector relief (ZERO system emojis) ──
    canvas.save();
    canvas.translate(center.dx - radius, center.dy - radius);
    WaxSealVectorFallbackPainter(
      snapshot: design.toSnapshot(),
      showShadow: true,
    ).paint(canvas, Size(size, size));
    canvas.restore();

    // ── Specular sheen sweep ──
    _paintSheen(canvas, center, radius);
  }

  void _paintUnderlay(Canvas canvas, Offset center, double radius) {
    switch (design.underlay) {
      case SealUnderlay.none:
        return;
      case SealUnderlay.satinRibbon:
        final paint = Paint()
          ..color = const Color(0xFF7F1D1D)
          ..style = PaintingStyle.fill;
        final leftTail = Path()
          ..moveTo(center.dx - 10, center.dy)
          ..lineTo(center.dx - radius * 1.25, center.dy + radius * 1.15)
          ..lineTo(center.dx - radius * 0.95, center.dy + radius * 1.05)
          ..lineTo(center.dx - radius * 0.80, center.dy + radius * 1.30)
          ..lineTo(center.dx + 4, center.dy + 12)
          ..close();
        final rightTail = Path()
          ..moveTo(center.dx + 10, center.dy)
          ..lineTo(center.dx + radius * 1.25, center.dy + radius * 1.15)
          ..lineTo(center.dx + radius * 0.95, center.dy + radius * 1.05)
          ..lineTo(center.dx + radius * 0.80, center.dy + radius * 1.30)
          ..lineTo(center.dx - 4, center.dy + 12)
          ..close();
        canvas.drawPath(leftTail, paint);
        canvas.drawPath(rightTail, paint);
      case SealUnderlay.pressedLavender:
        final stemPaint = Paint()
          ..color = const Color(0xFF4D6B53)
          ..strokeWidth = 2.2
          ..style = PaintingStyle.stroke;
        canvas.drawLine(
          Offset(center.dx - radius * 1.15, center.dy + radius * 1.10),
          Offset(center.dx + radius * 1.15, center.dy - radius * 1.10),
          stemPaint,
        );
        final budPaint = Paint()..color = const Color(0xFF7E57C2);
        for (int i = -4; i <= 4; i++) {
          if (i.abs() < 2) continue;
          final offset = Offset(
            center.dx + i * (radius * 0.22),
            center.dy - i * (radius * 0.22),
          );
          canvas.drawOval(
            Rect.fromCenter(center: offset, width: 7, height: 11),
            budPaint,
          );
        }
      case SealUnderlay.vintageTwine:
        final twinePaint = Paint()
          ..color = const Color(0xFFB08D57)
          ..strokeWidth = 2.6
          ..style = PaintingStyle.stroke;
        canvas.drawLine(
          Offset(center.dx - radius * 1.3, center.dy),
          Offset(center.dx + radius * 1.3, center.dy),
          twinePaint,
        );
        canvas.drawLine(
          Offset(center.dx, center.dy - radius * 1.3),
          Offset(center.dx, center.dy + radius * 1.3),
          twinePaint,
        );
    }
  }

  void _paintSheen(Canvas canvas, Offset center, double radius) {
    // Animated specular highlight sweep across the seal surface
    final sheenAngle = sheenPhase * math.pi * 2;
    final sheenX = center.dx + math.cos(sheenAngle) * radius * 0.3;
    final sheenY = center.dy + math.sin(sheenAngle) * radius * 0.3;

    final sheenPaint = Paint()
      ..shader = RadialGradient(
        center: Alignment(
          (sheenX - center.dx) / radius,
          (sheenY - center.dy) / radius,
        ),
        radius: 0.5,
        colors: [
          Colors.white.withValues(alpha: 0.12),
          Colors.transparent,
        ],
      ).createShader(
        Rect.fromCircle(center: center, radius: radius),
      );

    final path = _buildSealPath(center, radius);
    canvas.drawPath(path, sheenPaint);
  }

  Path _buildSealPath(Offset center, double radius) {
    switch (design.shape) {
      case SealShape.circle:
        return Path()
          ..addOval(Rect.fromCircle(center: center, radius: radius));

      case SealShape.oval:
        return Path()
          ..addOval(Rect.fromCenter(
            center: center,
            width: radius * 2.2,
            height: radius * 1.8,
          ));

      case SealShape.shield:
        return Path()
          ..moveTo(center.dx, center.dy - radius)
          ..quadraticBezierTo(
            center.dx + radius, center.dy - radius * 0.6,
            center.dx + radius * 0.85, center.dy + radius * 0.2,
          )
          ..quadraticBezierTo(
            center.dx + radius * 0.5, center.dy + radius,
            center.dx, center.dy + radius * 1.1,
          )
          ..quadraticBezierTo(
            center.dx - radius * 0.5, center.dy + radius,
            center.dx - radius * 0.85, center.dy + radius * 0.2,
          )
          ..quadraticBezierTo(
            center.dx - radius, center.dy - radius * 0.6,
            center.dx, center.dy - radius,
          )
          ..close();

      case SealShape.octagon:
        final path = Path();
        for (var i = 0; i < 8; i++) {
          final angle = (i / 8) * math.pi * 2 - math.pi / 8;
          final x = center.dx + math.cos(angle) * radius;
          final y = center.dy + math.sin(angle) * radius;
          if (i == 0) {
            path.moveTo(x, y);
          } else {
            path.lineTo(x, y);
          }
        }
        path.close();
        return path;

      case SealShape.heart:
        return Path()
          ..moveTo(center.dx, center.dy + radius * 0.8)
          ..cubicTo(
            center.dx - radius * 1.2, center.dy + radius * 0.1,
            center.dx - radius * 0.8, center.dy - radius * 0.9,
            center.dx, center.dy - radius * 0.4,
          )
          ..cubicTo(
            center.dx + radius * 0.8, center.dy - radius * 0.9,
            center.dx + radius * 1.2, center.dy + radius * 0.1,
            center.dx, center.dy + radius * 0.8,
          )
          ..close();
    }
  }

  @override
  bool shouldRepaint(WaxSeal3DPainter oldDelegate) =>
      oldDelegate.sheenPhase != sheenPhase ||
      oldDelegate.size != size;
}

/// Interactive animated wax seal widget with sheen sweep.
class AnimatedWaxSeal extends StatefulWidget {
  const AnimatedWaxSeal({
    super.key,
    required this.design,
    this.size = 80.0,
    this.animateSheen = true,
    this.onTap,
  });

  final SealDesign design;
  final double size;
  final bool animateSheen;
  final VoidCallback? onTap;

  @override
  State<AnimatedWaxSeal> createState() => _AnimatedWaxSealState();
}

class _AnimatedWaxSealState extends State<AnimatedWaxSeal>
    with SingleTickerProviderStateMixin {
  late AnimationController _sheenController;

  @override
  void initState() {
    super.initState();
    _sheenController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    );

    if (widget.animateSheen) {
      _sheenController.repeat();
    }
  }

  @override
  void dispose() {
    _sheenController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onTap,
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: AnimatedBuilder(
          animation: _sheenController,
          builder: (context, _) => CustomPaint(
            painter: WaxSeal3DPainter(
              design: widget.design,
              sheenPhase: _sheenController.value,
              size: widget.size,
            ),
          ),
        ),
      ),
    );
  }
}
