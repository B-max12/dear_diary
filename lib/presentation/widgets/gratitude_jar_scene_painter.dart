import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/theme_engine/sanctuary_theme_id.dart';
import '../../domain/entities/gratitude_note.dart';
import '../../services/gratitude/gratitude_jar_assets.dart';
import '../../services/gratitude/gratitude_jar_motion.dart';
import '../../services/gratitude/gratitude_milestone.dart';

/// Maps the `450 × 800` preview design coordinate space uniformly into any
/// viewport while respecting safe-area insets and keeping the wooden desk
/// extending edge-to-edge without stretching the jar.
class GratitudeJarStageLayout {
  const GratitudeJarStageLayout({
    required this.viewportSize,
    required this.stageRect,
    required this.scale,
  });

  static const double designWidth = 450.0;
  static const double designHeight = 800.0;

  final Size viewportSize;
  final Rect stageRect;
  final double scale;

  static GratitudeJarStageLayout compute(
    Size viewportSize, {
    EdgeInsets safePadding = EdgeInsets.zero,
  }) {
    final availW = math.max(1.0, viewportSize.width - safePadding.horizontal);
    final availH = math.max(1.0, viewportSize.height - safePadding.vertical);
    final scale = math.min(availW / designWidth, availH / designHeight);
    final stageW = designWidth * scale;
    final stageH = designHeight * scale;
    final left = safePadding.left + (availW - stageW) * 0.5;
    final top = safePadding.top + (availH - stageH) * 0.5;
    return GratitudeJarStageLayout(
      viewportSize: viewportSize,
      stageRect: Rect.fromLTWH(left, top, stageW, stageH),
      scale: scale,
    );
  }

  /// Converts a rect in `450 × 800` design coordinates into viewport pixels.
  Rect designToViewportRect(Rect designRect) {
    return Rect.fromLTWH(
      stageRect.left + designRect.left * scale,
      stageRect.top + designRect.top * scale,
      designRect.width * scale,
      designRect.height * scale,
    );
  }

  /// Exact paper sheet rect in `450 × 800` design units at rest (`t = 0 ms`).
  static const Rect restingPaperDesignRect = Rect.fromLTWH(
    225.0 - 171.0, // 54.0
    243.0 - 102.0, // 141.0
    342.0,
    204.0,
  );
}

/// Deterministic placement for an extra resting scroll inside the jar glass.
class _RestingScrollPlacement {
  const _RestingScrollPlacement({
    required this.x,
    required this.y,
    required this.width,
    required this.angle,
  });

  final double x;
  final double y;
  final double width;
  final double angle;
}

/// Faithful Flutter Canvas port of `reference/Motion-Reference.txt` &
/// `reference/Jar-Preview.html`.
///
/// Consumes preloaded [GratitudeJarLoadedAssets] and a sampled
/// [GratitudeJarMotionFrame] (driven by a single 5,500 ms `AnimationController`)
/// with zero per-frame decoding, font loading, or provider reads.
class GratitudeJarScenePainter extends CustomPainter {
  const GratitudeJarScenePainter({
    required this.assets,
    required this.frame,
    required this.notes,
    this.maxNotes = 200,
    this.writtenPaperImage,
    this.excludedNoteId,
    this.showPaper = false,
    this.hasMovingNote = false,
    this.showConfirmation = false,
    this.showHeader = true,
    this.safePadding = EdgeInsets.zero,
    this.liteMode = false,
    this.shakeProgress = 0.0,
    this.shakeSeed = 1,
    this.engravedName,
    this.vineGrowthProgress = 1.0,
    this.crystalHighlightProgress = 0.0,
    this.sanctuaryId = SanctuaryThemeId.classic,
    this.paperColorCode = GratitudeJarPaperRenderer.defaultPaperColorCode,
    this.restingJarYOffset = 0.0,
    this.restingJarScaleMultiplier = 1.0,
    this.accentOverride,
  });

  final GratitudeJarLoadedAssets assets;
  final GratitudeJarMotionFrame frame;
  final List<GratitudeNote> notes;
  final int maxNotes;

  /// Temporary in-memory `1026 × 612` written paper image during drop/retrieval,
  /// or `null` to render the blank paper surface (e.g., behind the live editor).
  final ui.Image? writtenPaperImage;

  /// Note ID currently animated outside/entering the jar — excluded from the
  /// resting interior stack so the active note is drawn strictly once.
  final String? excludedNoteId;

  /// Whether to render the flat/rolling paper layer (`t < 1150 ms`).
  final bool showPaper;

  /// Whether a moving note is actively flying/dropping/unrolling.
  final bool hasMovingNote;

  /// Whether to render the final warm glow, glints, heart, and
  /// `"A little moment, safely kept."` (`false` during reverse retrieval).
  final bool showConfirmation;

  /// Whether to render the `'DEAR DIARY'` / `'Gratitude Jar'` stage header.
  final bool showHeader;

  final EdgeInsets safePadding;
  final bool liteMode;
  final double shakeProgress;
  final int shakeSeed;
  final String? engravedName;
  final double vineGrowthProgress;
  final double crystalHighlightProgress;
  final SanctuaryThemeId sanctuaryId;
  final int paperColorCode;
  final double restingJarYOffset;
  final double restingJarScaleMultiplier;
  final Color? accentOverride;

  /// Maximum number of interior resting scrolls drawn to maintain 60 fps.
  static const int maxRenderedRestingScrolls = 24;

  static final Path _heartUnitPath = _buildHeartPath();

  static Path _buildHeartPath() {
    // Exact Path2D('M0 8 C-20 -6 -5 -14 0 -5 C5 -14 20 -6 0 8')
    return Path()
      ..moveTo(0, 8)
      ..cubicTo(-20, -6, -5, -14, 0, -5)
      ..cubicTo(5, -14, 20, -6, 0, 8)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final layout = GratitudeJarStageLayout.compute(
      size,
      safePadding: safePadding,
    );

    // 1. Edge-to-edge writing desk background (BoxFit.cover — zero stretching).
    _paintDeskCover(canvas, size, assets.writingDesk);

    // 2. Foreground 450 × 800 stage fitted uniformly into safe area.
    canvas.save();
    canvas.translate(layout.stageRect.left, layout.stageRect.top);
    canvas.scale(layout.scale, layout.scale);

    // 3. Stage header ('DEAR DIARY' / 'Gratitude Jar').
    if (showHeader) {
      _paintCenteredText(
        canvas,
        'DEAR DIARY',
        x: 225.0,
        baselineY: 55.0,
        style: const TextStyle(
          fontFamily: 'sans-serif',
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          letterSpacing: 3.5,
          color: Color(0xFF623D3D),
        ),
      );
      _paintCenteredText(
        canvas,
        'Gratitude Jar',
        x: 225.0,
        baselineY: 101.0,
        style: const TextStyle(
          fontFamily: 'JarBook',
          fontSize: 43.0,
          fontWeight: FontWeight.w700,
          color: Color(0xFF492938),
        ),
      );
    }

    // 4. Layered glass jar, interior notes, overlay jewelry, lid & glow.
    _paintJar(canvas);

    // 5. Paper sheet / rolling curl (0..1150 ms) or external scroll (1150..3550 ms).
    if (showPaper && frame.ms < 1150.0) {
      _paintPaper(canvas);
    } else if (hasMovingNote && frame.ms >= 1150.0 && frame.ms < 3550.0) {
      _paintScroll(
        canvas,
        x: frame.scrollX,
        y: frame.scrollY,
        width: frame.scrollWidth,
        angle: frame.scrollAngle,
        tie: frame.tie,
        shake: frame.tailLag,
        ribbonColor: _resolvedRibbonColor(paperColorCode),
      );
    }

    // 6. Final confirmation heart & caption (4900..5500 ms).
    if (showConfirmation && frame.confirmation > 0.0) {
      final opa = frame.confirmation.clamp(0.0, 1.0);
      _paintHeart(
        canvas,
        x: 225.0,
        y: 156.0,
        size: 11.0,
        color: assets.palette.primary.withValues(alpha: opa),
      );
      _paintCenteredText(
        canvas,
        'A little moment, safely kept.',
        x: 225.0,
        baselineY: 197.0,
        style: TextStyle(
          fontFamily: 'JarHand',
          fontSize: 29.0,
          color: const Color(0xFF573542).withValues(alpha: opa),
        ),
      );
    }

    canvas.restore();
  }

  void _paintDeskCover(Canvas canvas, Size size, ui.Image desk) {
    final srcW = desk.width.toDouble();
    final srcH = desk.height.toDouble();
    if (srcW <= 0 || srcH <= 0 || size.width <= 0 || size.height <= 0) return;

    final scale = math.max(size.width / srcW, size.height / srcH);
    final drawW = srcW * scale;
    final drawH = srcH * scale;
    final left = (size.width - drawW) * 0.5;
    final top = (size.height - drawH) * 0.5;

    canvas.drawImageRect(
      desk,
      Rect.fromLTWH(0, 0, srcW, srcH),
      Rect.fromLTWH(left, top, drawW, drawH),
      Paint()..filterQuality = FilterQuality.medium,
    );
  }

  /// Resolves a note's stored [colorCode] into a satin ribbon tint.
  /// Returns `null` when matching the legacy default gold so default artwork
  /// keeps its original palette ribbon; non-default colors tint the ribbon & bow.
  Color? _resolvedRibbonColor(int? colorCode) {
    if (colorCode == null ||
        colorCode == GratitudeJarPaperRenderer.defaultPaperColorCode) {
      return null;
    }
    return Color(colorCode);
  }

  /// Luminance-preserving satin ribbon color filter that keeps dark outlines
  /// and glossy silk highlights intact while shifting hue to [ribbonColor].
  ColorFilter _ribbonTintFilter(Color ribbonColor) {
    final r = ribbonColor.r;
    final g = ribbonColor.g;
    final b = ribbonColor.b;
    // Map sprite luminance (0.299 R + 0.587 G + 0.114 B) into target satin RGB
    // with a gentle highlight boost so bows stay rich and dimensional.
    const boost = 1.25;
    return ColorFilter.matrix(<double>[
      0.299 * r * boost, 0.587 * r * boost, 0.114 * r * boost, 0, r * 18,
      0.299 * g * boost, 0.587 * g * boost, 0.114 * g * boost, 0, g * 18,
      0.299 * b * boost, 0.587 * b * boost, 0.114 * b * boost, 0, b * 18,
      0, 0, 0, 1, 0,
    ]);
  }

  void _paintPart(
    Canvas canvas,
    String id, {
    double opacity = 1.0,
    double shadowBlur = 0.0,
    double shadowOffsetY = 0.0,
    double shadowOpacity = 0.2,
    ColorFilter? colorFilter,
  }) {
    final img = assets.imageFor(id);
    final spec = assets.specFor(id);
    if (img == null || spec == null || opacity <= 0.0) return;

    final src = Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble());
    final dst = spec.dest;

    if (shadowBlur > 0.0 && shadowOpacity > 0.0) {
      final shadowAlpha = (shadowOpacity * opacity).clamp(0.0, 1.0);
      final shadowPaint = Paint()
        ..colorFilter = ColorFilter.mode(
          Color.fromRGBO(73, 37, 22, shadowAlpha),
          BlendMode.srcIn,
        )
        ..filterQuality = FilterQuality.low;
      if (!liteMode) {
        final sigma = shadowBlur * 0.5;
        shadowPaint.imageFilter = ui.ImageFilter.blur(
          sigmaX: sigma,
          sigmaY: sigma,
        );
      }
      canvas.drawImageRect(
        img,
        src,
        dst.shift(Offset(0, shadowOffsetY)),
        shadowPaint,
      );
    }

    final paint = Paint()..filterQuality = FilterQuality.medium;
    if (colorFilter != null) {
      paint.colorFilter = colorFilter;
    }
    if (opacity < 1.0) {
      paint.color = Color.fromRGBO(255, 255, 255, opacity.clamp(0.0, 1.0));
    }
    canvas.drawImageRect(img, src, dst, paint);
  }

  void _paintTurn(
    Canvas canvas,
    String id,
    double angle, {
    double sx = 1.0,
    double sy = 1.0,
    double opacity = 1.0,
    ColorFilter? colorFilter,
  }) {
    final spec = assets.specFor(id);
    if (spec == null || opacity <= 0.0) return;
    final px = spec.pivot.dx;
    final py = spec.pivot.dy;
    canvas.save();
    canvas.translate(px, py);
    if (angle != 0.0) canvas.rotate(angle);
    if (sx != 1.0 || sy != 1.0) canvas.scale(sx, sy);
    canvas.translate(-px, -py);
    _paintPart(canvas, id, opacity: opacity, colorFilter: colorFilter);
    canvas.restore();
  }

  void _paintPaper(Canvas canvas) {
    final a = frame.roll;
    final lift = frame.lift;
    final sc = frame.pageScale;
    final len = frame.pageVisibleHeight;
    final r = frame.rollRadius;
    final curl = math.min(len, r * 0.62);
    final paperImg = writtenPaperImage ?? assets.blankPaper;
    final paperW = paperImg.width.toDouble();
    final paperH = paperImg.height.toDouble();

    canvas.save();
    canvas.translate(225.0, frame.pageY);
    if (frame.pageAngle != 0.0) canvas.rotate(frame.pageAngle);
    if (sc != 1.0) canvas.scale(sc, sc);

    final cy = len * 0.5;
    final top = -len * 0.5;

    if (len > 0.25) {
      // Soft drop shadow behind flat paper sheet.
      final rect = Rect.fromLTWH(-171.0, top, 342.0, len);
      final blurRadius = 9.0 + 8.0 * lift;
      final offsetY = 5.0 + 6.0 * lift;
      final shadowPaint = Paint()..color = const Color(0x33492516);
      if (!liteMode) {
        shadowPaint.maskFilter = MaskFilter.blur(
          BlurStyle.normal,
          blurRadius * 0.5,
        );
      }
      canvas.drawRect(rect.shift(Offset(0, offsetY)), shadowPaint);
      canvas.drawRect(rect, Paint()..color = const Color(0xFFF4DAA3));

      final face = len - curl;
      final imgPaint = Paint()..filterQuality = FilterQuality.medium;

      // Upper still-flat region.
      if (face > 0.0) {
        final srcH = (face * 3.0).clamp(0.0, paperH);
        if (srcH > 0.0) {
          canvas.drawImageRect(
            paperImg,
            Rect.fromLTWH(0, 0, paperW, srcH),
            Rect.fromLTWH(-171.0, top, 342.0, face),
            imgPaint,
          );
        }
      }

      // 24 narrow curved source strips bending written ink into the curl.
      if (curl > 0.1) {
        const strips = 24;
        for (var j = 0; j < strips; j++) {
          final m = j / strips;
          final n = (j + 1) / strips;
          final u = face + curl * math.sin(m * 1.57) * 0.64;
          final v = face + curl * math.sin(n * 1.57) * 0.64;
          final srcTop = ((face + curl * m) * 3.0).clamp(0.0, paperH - 0.5);
          final srcH = (curl / 8.0).clamp(0.1, paperH - srcTop);
          canvas.drawImageRect(
            paperImg,
            Rect.fromLTWH(0, srcTop, paperW, srcH),
            Rect.fromLTWH(-171.0, top + u, 342.0, (v - u) + 0.25),
            imgPaint,
          );
        }
      }

      // If rendering blank paper behind live TextField (writtenPaperImage == null),
      // apply optional stationery tint + 'A LITTLE MEMORY' subtitle identically.
      if (writtenPaperImage == null && a <= 0.0001) {
        final wash = GratitudeJarPaperRenderer.toneWashForCode(paperColorCode);
        if (wash != null) {
          canvas.drawRect(
            Rect.fromLTWH(-171.0 + 10.5, top + 10.5, 321.0, 183.0),
            Paint()..color = wash,
          );
        }
        _paintCenteredText(
          canvas,
          'A LITTLE MEMORY',
          x: 0.0,
          baselineY: top + 57.0,
          style: const TextStyle(
            fontFamily: 'sans-serif',
            fontSize: 9.5,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.9,
            color: Color(0xFF8D5841),
          ),
        );
      }
    }

    // Wound rolled paper cylinder aligned at exact handoff to scroll().
    if (a > 0.0001) {
      const progressX = 342.0 / 425.0;
      final progressY = r / 44.0;
      canvas.save();
      canvas.translate(0.0, cy);
      canvas.scale(progressX, progressY);
      canvas.translate(-256.0, -278.0);
      _paintPart(
        canvas,
        'rolled_paper',
        shadowBlur: 6.0,
        shadowOffsetY: 4.0,
        shadowOpacity: 0.2,
      );
      canvas.restore();
    }

    canvas.restore();
  }

  void _paintScroll(
    Canvas canvas, {
    required double x,
    required double y,
    required double width,
    required double angle,
    double tie = 1.0,
    double shake = 0.0,
    Color? ribbonColor,
  }) {
    final sScale = width / 425.0;
    final ribbonFilter =
        ribbonColor != null ? _ribbonTintFilter(ribbonColor) : null;
    final sweepColor = ribbonColor ?? assets.palette.primary;
    canvas.save();
    canvas.translate(x, y);
    if (angle != 0.0) canvas.rotate(angle);
    canvas.scale(sScale, sScale);
    canvas.translate(-256.0, -278.0);

    _paintPart(
      canvas,
      'rolled_paper',
      shadowBlur: 4.0,
      shadowOffsetY: 2.0,
      shadowOpacity: 0.21,
    );

    if (tie <= 0.0) {
      canvas.restore();
      return;
    }

    // Center silk band revealed vertically as ribbon wraps.
    final wrap = GratitudeJarMotionMath.smoothRange(tie, 0.0, 0.45);
    if (wrap > 0.0) {
      canvas.save();
      canvas.clipRect(Rect.fromLTWH(224.0, 227.0, 64.0, 105.0 * wrap));
      _paintPart(canvas, 'scroll_band', colorFilter: ribbonFilter);
      canvas.restore();
    }

    // Two mirrored ribbon ends sweep in, cross over the face, and tighten.
    final a = GratitudeJarMotionMath.smoothRange(tie, 0.0, 0.58);
    final b = GratitudeJarMotionMath.smoothRange(tie, 0.47, 0.91);
    if (tie < 0.91) {
      final sweepAlpha =
          (GratitudeJarMotionMath.smoothRange(tie, 0.0, 0.12) * (1.0 - b))
              .clamp(0.0, 1.0);
      if (sweepAlpha > 0.001) {
        final rx = GratitudeJarMotionMath.lerp(224.0, -12.0, a);
        final ry = GratitudeJarMotionMath.lerp(-112.0, 10.0, a);
        final path = Path()
          ..moveTo(14.0, -42.0)
          ..cubicTo(
            45.0,
            -89.0 + 123.0 * a,
            88.0 - 100.0 * a,
            ry - 9.0 + 55.0 * math.sin(math.pi * a),
            rx,
            ry,
          );
        final strokes = <(Color, double)>[
          (const Color(0xFF44203E).withValues(alpha: sweepAlpha), 20.0),
          (sweepColor.withValues(alpha: sweepAlpha), 17.0),
          (
            Colors.white.withValues(alpha: (0x77 / 255.0) * sweepAlpha),
            3.0,
          ),
        ];

        for (final sign in const [-1.0, 1.0]) {
          canvas.save();
          canvas.translate(256.0, 278.0);
          canvas.scale(sign, 1.0);
          for (final (col, strokeW) in strokes) {
            canvas.drawPath(
              path,
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeCap = StrokeCap.round
                ..strokeWidth = strokeW
                ..color = col,
            );
          }
          canvas.restore();
        }
      }
    }

    // Bow tails, loops (with overshoot), and central knot.
    if (tie > 0.41) {
      final tail = GratitudeJarMotionMath.smoothRange(tie, 0.41, 0.86);
      final bow = GratitudeJarMotionMath.smoothRange(tie, 0.52, 0.94);
      final knot = GratitudeJarMotionMath.smoothRange(tie, 0.45, 0.70);

      for (final side in const ['left', 'right']) {
        final sign = side == 'left' ? 1.0 : -1.0;
        final tailAngle = sign *
                ((1.0 - tail) * 1.14 +
                    0.17 * math.sin(14.0 * tie) * math.sin(math.pi * tail)) +
            shake;
        final tailScale = math.max(0.001, tail);
        _paintTurn(
          canvas,
          'bow_tail_$side',
          tailAngle,
          sx: tailScale,
          sy: tailScale,
          colorFilter: ribbonFilter,
        );
        if (bow > 0.0) {
          _paintTurn(
            canvas,
            'bow_loop_$side',
            -sign * (1.0 - bow) * 0.42,
            sx: bow * (1.0 + 0.13 * math.sin(bow * math.pi)),
            sy: bow,
            colorFilter: ribbonFilter,
          );
        }
      }
      if (knot > 0.0) {
        _paintTurn(
          canvas,
          'bow_knot',
          0.0,
          sx: knot,
          sy: knot,
          colorFilter: ribbonFilter,
        );
      }
    }

    canvas.restore();
  }

  void _paintJar(Canvas canvas) {
    final manifest = assets.manifest;
    final effectiveScale = frame.jarScale * restingJarScaleMultiplier;
    final effectiveJarY = frame.jarY + restingJarYOffset;

    final restingNotes = excludedNoteId == null
        ? notes
        : notes.where((n) => n.id != excludedNoteId).toList(growable: false);
    final totalVisibleCount = notes.length;
    final stage = GratitudeMilestone.stageFor(totalVisibleCount, maxNotes);

    final shakeWobble = shakeProgress > 0.0
        ? math.sin(shakeProgress * math.pi * 6.0) * (1.0 - shakeProgress) * 0.11
        : 0.0;
    final shakeShiftX = shakeProgress > 0.0
        ? math.sin(shakeProgress * math.pi * 8.0) * (1.0 - shakeProgress) * 12.0
        : 0.0;

    canvas.save();
    canvas.translate(225.0 + shakeShiftX, effectiveJarY);
    if (shakeWobble != 0.0) {
      canvas.translate(0.0, 175.0 * effectiveScale);
      canvas.rotate(shakeWobble);
      canvas.translate(0.0, -175.0 * effectiveScale);
    }
    canvas.scale(effectiveScale, effectiveScale);
    canvas.translate(-268.0, -22.0);

    // 1. Rear jar layers in exact sprites.json order.
    for (final id in manifest.rearOrder) {
      _paintPart(canvas, id);
    }

    // 2. Real resting scrolls clipped inside the glass body.
    if (restingNotes.isNotEmpty) {
      canvas.save();
      canvas.clipPath(manifest.maskPath);
      _paintRestingScrolls(canvas, restingNotes);
      canvas.restore();
    }

    // 3. Moving scroll entering behind the front rim (t >= 3550 ms).
    if (hasMovingNote && frame.ms >= 3550.0) {
      canvas.save();
      canvas.clipPath(manifest.entryMaskPath);
      final stackAdjust = _stackYAdjustForCount(restingNotes.length);
      final local = GratitudeJarMotionMath.toLocalScroll(
        frame,
        isEmptyJar: restingNotes.isEmpty,
        stackYAdjust: stackAdjust,
      );
      _paintScroll(
        canvas,
        x: local.x,
        y: local.y,
        width: local.width,
        angle: frame.scrollAngle,
        tie: frame.tie,
        shake: frame.tailLag,
        ribbonColor: _resolvedRibbonColor(paperColorCode),
      );
      canvas.restore();
    }

    // 4. Overlay glass, reflections, front rim, neck ribbon, tag, beads & butterfly.
    _paintPart(canvas, 'jar_front');
    _paintPart(canvas, 'reflections');
    _paintPart(canvas, 'rim_front');

    // Silhouette-compatible 25%+ golden lattice & 50%+ engraved nameplate
    // (only rendered once milestone threshold >= 25% is genuinely reached).
    if (stage.hasLattice) {
      _paintMilestoneLattice(canvas, manifest.maskPath);
    }
    if (stage.hasEngravedPlaque) {
      _paintMilestonePlaque(canvas);
    }

    _paintPart(canvas, 'neck_ribbon');
    _paintTurn(canvas, 'heart_tag', -0.09 * frame.jiggle);
    _paintPart(canvas, 'tag_loop');
    _paintTurn(canvas, 'beads_left', 0.12 * frame.jiggle);
    _paintTurn(canvas, 'beads_right', 0.091 * frame.jiggle);
    _paintTurn(
      canvas,
      'butterfly_left',
      -0.026 * frame.jiggle,
      sx: 1.0 - frame.wingFold,
    );
    _paintTurn(
      canvas,
      'butterfly_right',
      0.024 * frame.jiggle,
      sx: 1.0 - frame.wingFold,
    );
    _paintPart(canvas, 'butterfly_body');

    // 5. 75%+ Milestone fine gold vines & 3 translucent leaves per shoulder.
    if (stage.hasVinesAndLeaves) {
      _paintMilestoneVinesAndLeaves(canvas);
    }

    // 6. Gold cap unscrewing, arcing left, exposing underside, and reseating.
    _paintLid(canvas, showCrystalCrest: stage.hasArchedLidAndCrystal);

    // 7. Final warm golden glow & 3 four-point glints (4900..5500 ms).
    if (showConfirmation && frame.glow > 0.001) {
      final glowAlpha = frame.glow.clamp(0.0, 1.0);
      final glowRect = Rect.fromCircle(
        center: const Offset(268.0, 333.0),
        radius: 139.0,
      );
      canvas.drawOval(
        glowRect,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0x99FFE5A5)
                  .withValues(alpha: (0x99 / 255.0) * glowAlpha),
              const Color(0x00FFCE70),
            ],
          ).createShader(glowRect),
      );
      final glintColor = Colors.white.withValues(alpha: glowAlpha);
      _paintGlint(canvas, 212.0, 324.0, 19.0, glintColor);
      _paintGlint(canvas, 301.0, 304.0, 13.0, glintColor);
      _paintGlint(canvas, 335.0, 347.0, 9.0, glintColor);
    }

    canvas.restore();
  }

  double _stackYAdjustForCount(int restingCount) {
    if (restingCount == 0) return 0.0; // handled via frame.emptyOffset
    final sDrop = GratitudeJarMotionMath.smoothRange(frame.ms, 3820.0, 3960.0);
    if (restingCount == 1) return 32.0 * sDrop;
    if (restingCount == 2) return 16.0 * sDrop;
    if (restingCount == 3) return 0.0; // exact reference preview landing height!
    final extra = math.min(restingCount - 3, maxRenderedRestingScrolls - 3);
    final fillRaise = (extra / (maxRenderedRestingScrolls - 3)) * 104.0;
    return -fillRaise * sDrop;
  }

  void _paintRestingScrolls(Canvas canvas, List<GratitudeNote> restingNotes) {
    final count = restingNotes.length;
    final k = hasMovingNote
        ? GratitudeJarMotionMath.clamp01((frame.ms - 3960.0) / 205.0)
        : 0.0;
    final bounce = hasMovingNote ? math.sin(math.pi * k) : 0.0;
    final shakeEnergy =
        shakeProgress > 0.0 ? math.sin(shakeProgress * math.pi) : 0.0;

    Offset shakeOffset(int seed, int idx) {
      if (shakeEnergy <= 0.001) return Offset.zero;
      final dx =
          math.sin((shakeProgress * 2.4 + (seed % 7)) * math.pi) * 20.0 * shakeEnergy;
      final dy = -(24.0 + (seed % 34)) * shakeEnergy;
      return Offset(dx, dy);
    }

    double shakeRot(int idx) {
      if (shakeEnergy <= 0.001) return 0.0;
      return math.sin((shakeProgress * 3.0 + idx) * math.pi) * 0.45 * shakeEnergy;
    }

    if (count == 1) {
      final sh = shakeOffset(_stableHash(restingNotes[0].id), 0);
      _paintScroll(
        canvas,
        x: 256.0 - 2.0 * k + sh.dx,
        y: 455.0 - 5.0 * bounce + sh.dy,
        width: 162.0,
        angle: -0.11 + 0.04 * k + shakeRot(0),
        tie: 1.0,
        ribbonColor: _resolvedRibbonColor(restingNotes[0].colorCode),
      );
      return;
    }

    if (count == 2) {
      final sh0 = shakeOffset(_stableHash(restingNotes[0].id), 0);
      final sh1 = shakeOffset(_stableHash(restingNotes[1].id), 1);
      _paintScroll(
        canvas,
        x: 209.0 - 4.0 * k + sh0.dx,
        y: 451.0 - 6.0 * bounce + sh0.dy,
        width: 151.0,
        angle: -0.27 + 0.05 * k + shakeRot(0),
        tie: 1.0,
        ribbonColor: _resolvedRibbonColor(restingNotes[0].colorCode),
      );
      _paintScroll(
        canvas,
        x: 337.0 + 2.0 * k + sh1.dx,
        y: 453.0 - 3.0 * bounce + sh1.dy,
        width: 132.0,
        angle: 0.31 + 0.04 * k + shakeRot(1),
        tie: 1.0,
        ribbonColor: _resolvedRibbonColor(restingNotes[1].colorCode),
      );
      return;
    }

    // 3 or more notes: exact preview 3-scroll base matches Motion-Reference.txt
    // lines 180-183 identically when count == 3.
    final sh0 = shakeOffset(_stableHash(restingNotes[0].id), 0);
    final sh1 = shakeOffset(_stableHash(restingNotes[1].id), 1);
    final sh2 = shakeOffset(_stableHash(restingNotes[2].id), 2);
    _paintScroll(
      canvas,
      x: 209.0 - 4.0 * k + sh0.dx,
      y: 451.0 - 6.0 * bounce + sh0.dy,
      width: 151.0,
      angle: -0.27 + 0.05 * k + shakeRot(0),
      tie: 1.0,
      ribbonColor: _resolvedRibbonColor(restingNotes[0].colorCode),
    );
    _paintScroll(
      canvas,
      x: 337.0 + 2.0 * k + sh1.dx,
      y: 453.0 - 3.0 * bounce + sh1.dy,
      width: 132.0,
      angle: 0.31 + 0.04 * k + shakeRot(1),
      tie: 1.0,
      ribbonColor: _resolvedRibbonColor(restingNotes[1].colorCode),
    );
    _paintScroll(
      canvas,
      x: 268.0 + sh2.dx,
      y: 416.0 - 5.0 * bounce + sh2.dy,
      width: 177.0,
      angle: 0.05 - 0.05 * k + shakeRot(2),
      tie: 1.0,
      ribbonColor: _resolvedRibbonColor(restingNotes[2].colorCode),
    );

    if (count <= 3) return;

    // Additional deterministic placements derived from saved note IDs (capped
    // for performance, scaled smoothly toward the real fill fraction).
    final extraCount = math.min(count - 3, maxRenderedRestingScrolls - 3);
    final fillFraction = GratitudeMilestone.computeFillFraction(count, maxNotes);
    final maxPileTopY =
        GratitudeJarMotionMath.lerp(374.0, 212.0, fillFraction).clamp(212.0, 374.0);

    for (var i = 0; i < extraCount; i++) {
      final note = restingNotes[i + 3];
      final placement = _placementForExtraNote(
        note: note,
        index: i,
        totalExtra: extraCount,
        maxPileTopY: maxPileTopY,
      );
      final sh = shakeOffset(_stableHash(note.id), i + 3);
      final impactLift = (i >= extraCount - 3) ? 4.0 * bounce : 1.5 * bounce;
      _paintScroll(
        canvas,
        x: placement.x + sh.dx,
        y: placement.y - impactLift + sh.dy,
        width: placement.width,
        angle: placement.angle + shakeRot(i + 3),
        tie: 1.0,
        ribbonColor: _resolvedRibbonColor(note.colorCode),
      );
    }
  }

  static int _stableHash(String value) {
    var h = 2166136261;
    for (var i = 0; i < value.length; i++) {
      h ^= value.codeUnitAt(i);
      h = (h * 16777619) & 0x7fffffff;
    }
    return h;
  }

  static _RestingScrollPlacement _placementForExtraNote({
    required GratitudeNote note,
    required int index,
    required int totalExtra,
    required double maxPileTopY,
  }) {
    final seed = _stableHash(note.id);
    final lane = index % 3;
    final baseLaneX = switch (lane) {
      0 => 205.0,
      1 => 326.0,
      _ => 266.0,
    };
    final jitterX = (((seed % 100) / 100.0) - 0.5) * 30.0;
    final progress = totalExtra <= 1 ? 0.0 : index / (totalExtra - 1);
    final baseY = GratitudeJarMotionMath.lerp(388.0, maxPileTopY, progress);
    final jitterY = ((((seed ~/ 100) % 100) / 100.0) - 0.5) * 14.0;
    final width = 134.0 + ((seed ~/ 10000) % 36).toDouble();
    final angle = ((((seed ~/ 1000) % 100) / 100.0) - 0.5) * 0.62;

    return _RestingScrollPlacement(
      x: (baseLaneX + jitterX).clamp(184.0, 352.0),
      y: (baseY + jitterY).clamp(206.0, 412.0),
      width: width,
      angle: angle,
    );
  }

  void _paintLid(Canvas canvas, {required bool showCrystalCrest}) {
    final twist = frame.capTwist;
    final out = frame.capAway;

    if (out < 0.55) {
      final shadowAlpha =
          ((1.0 - out * 1.8) * (1.0 - 0.38 * twist)).clamp(0.0, 1.0);
      _paintPart(canvas, 'lid_shadow', opacity: shadowAlpha);
    }

    canvas.save();
    canvas.translate(frame.capX, frame.capY);
    if (frame.capAngle != 0.0) canvas.rotate(frame.capAngle);
    if (frame.capScaleX != 1.0) canvas.scale(frame.capScaleX, 1.0);
    canvas.translate(-268.0, -80.0);

    _paintPart(
      canvas,
      'lid_side',
      shadowBlur: 4.0 + 3.0 * out,
      shadowOffsetY: 3.0 + 6.0 * out,
      shadowOpacity: 0.19,
    );
    _paintPart(canvas, 'lid_top');

    // Moving thread highlight ribs while unscrewing/screwing closed.
    if (twist > 0.0001) {
      final a = twist * 1.75 * math.pi;
      for (var j = 0; j < 9; j++) {
        final p = a + math.pi * 2.0 * j / 9.0;
        final cosP = math.cos(p);
        if (cosP < 0.0) continue;
        final rx = 268.0 + 109.0 * math.sin(p);
        final ry = 60.0 + 20.0 * cosP;
        canvas.drawLine(
          Offset(rx, ry + 2.0),
          Offset(rx, ry + 26.0),
          Paint()
            ..color = const Color(0x98FFF5BB)
            ..strokeWidth = 3.0 * cosP,
        );
      }
    }

    // Exposed metallic underside as cap lifts and arcs left.
    if (out > 0.0001) {
      canvas.save();
      canvas.translate(268.0, 99.0);
      canvas.scale(0.99, 0.75 * out);
      canvas.translate(-268.0, -99.0);
      _paintPart(canvas, 'lid_under', opacity: out.clamp(0.0, 1.0));
      canvas.restore();
    }

    // 50%+ Milestone faceted crystal finial riding cleanly on the gold cap.
    if (showCrystalCrest) {
      _paintCrystalFinial(canvas);
    }

    canvas.restore();
  }

  /// 25%+ Milestone: subtle golden lattice clipped strictly inside the glass
  /// silhouette so rolled notes and glass highlights stay crisp.
  void _paintMilestoneLattice(Canvas canvas, Path maskPath) {
    canvas.save();
    canvas.clipPath(maskPath);

    final gold = Color.lerp(
      const Color(0xFFD4AF37),
      assets.palette.secondary,
      0.18,
    )!;
    final latticePaint = Paint()
      ..color = gold.withValues(alpha: 0.34)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    final hiPaint = Paint()
      ..color = const Color(0xFFFFF4C8).withValues(alpha: 0.24)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;

    const topY = 276.0;
    const bottomY = 492.0;
    canvas.drawLine(const Offset(120, topY), const Offset(418, topY), latticePaint);
    canvas.drawLine(
      const Offset(120, topY - 1.2),
      const Offset(418, topY - 1.2),
      hiPaint,
    );

    const step = 44.0;
    const span = bottomY - topY;
    for (var x = 120.0 - span; x < 420.0 + span; x += step) {
      canvas.drawLine(
        Offset(x, topY),
        Offset(x + span * 0.78, bottomY),
        latticePaint,
      );
      canvas.drawLine(
        Offset(x + span * 0.78, topY),
        Offset(x, bottomY),
        latticePaint,
      );
    }

    canvas.restore();
  }

  /// 50%+ Milestone: engraved golden nameplate nestled below the collar (or
  /// gleaming blank plaque when no permitted display name is present).
  void _paintMilestonePlaque(Canvas canvas) {
    const rect = Rect.fromLTWH(204.0, 206.0, 128.0, 26.0);
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(13.0));

    canvas.drawRRect(
      rrect.shift(const Offset(0, 2.5)),
      Paint()..color = const Color(0x28492516),
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFDF0C4), Color(0xFFD6AE4B), Color(0xFF9C7221)],
        ).createShader(rect),
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = const Color(0xFF7D5615)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    final name = engravedName?.trim();
    if (name != null && name.isNotEmpty) {
      _paintCenteredText(
        canvas,
        name,
        x: 268.0,
        baselineY: 223.5,
        style: const TextStyle(
          fontFamily: 'JarBook',
          fontSize: 13.0,
          fontWeight: FontWeight.w700,
          color: Color(0xFF472C0C),
        ),
        maxWidth: 112.0,
      );
    }
  }

  /// 50%+ Milestone: faceted crystal finial centered on the lid top (rotates &
  /// lifts with the lid; shimmers on the one-time 700 ms 75% crossing flourish).
  void _paintCrystalFinial(Canvas canvas) {
    const cx = 268.0;
    const cy = 40.0;
    final crystal = Path()
      ..moveTo(cx, cy - 16.0)
      ..lineTo(cx + 12.0, cy - 3.0)
      ..lineTo(cx + 8.0, cy + 8.0)
      ..lineTo(cx - 8.0, cy + 8.0)
      ..lineTo(cx - 12.0, cy - 3.0)
      ..close();

    final tint = Color.lerp(Colors.white, assets.palette.primary, 0.25)!;
    canvas.drawPath(
      crystal,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Colors.white, tint, assets.palette.secondary],
        ).createShader(crystal.getBounds()),
    );
    canvas.drawPath(
      crystal,
      Paint()
        ..color = const Color(0xFF8C6220)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    if (crystalHighlightProgress > 0.0 && crystalHighlightProgress < 1.0) {
      final shimmer = math.sin(crystalHighlightProgress * math.pi);
      _paintGlint(
        canvas,
        cx,
        cy - 4.0,
        16.0 * shimmer,
        Colors.white.withValues(alpha: (0.85 * shimmer).clamp(0.0, 1.0)),
      );
    }
  }

  /// 75%+ Milestone (FINAL): two fine gold vines rising from the outer lattice
  /// edges up the jar shoulders, each ending in three theme-tinted translucent
  /// leaves leaving center, engraving, and mouth unobstructed.
  void _paintMilestoneVinesAndLeaves(Canvas canvas) {
    final grow = vineGrowthProgress.clamp(0.0, 1.0);
    if (grow <= 0.01) return;

    final leftVine = Path()
      ..moveTo(126.0, 290.0)
      ..cubicTo(116.0, 246.0, 126.0, 206.0, 166.0, 178.0);
    final rightVine = Path()
      ..moveTo(410.0, 290.0)
      ..cubicTo(420.0, 246.0, 410.0, 206.0, 370.0, 178.0);

    final vinePaint = Paint()
      ..color = const Color(0xFFD4AF37)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;

    for (final fullPath in [leftVine, rightVine]) {
      for (final metric in fullPath.computeMetrics()) {
        final partial = metric.extractPath(0.0, metric.length * grow);
        canvas.drawPath(partial, vinePaint);
      }
    }

    if (grow < 0.65) return;
    final leafScale = ((grow - 0.65) / 0.35).clamp(0.0, 1.0);
    final leafColor = switch (sanctuaryId) {
      SanctuaryThemeId.storybook => const Color(0xAA7FA675),
      SanctuaryThemeId.typewriter => const Color(0xAAD4AF37),
      SanctuaryThemeId.etherealGlass => const Color(0x99A5B4FC),
      SanctuaryThemeId.jadeSerenity => const Color(0xAA80DCC0),
      SanctuaryThemeId.myWorld =>
        (accentOverride ?? assets.palette.secondary).withValues(alpha: 0.65),
      SanctuaryThemeId.classic => assets.palette.secondary.withValues(alpha: 0.55),
    };

    void drawLeafCluster(Offset origin, double dirSign) {
      final angles = [dirSign * -0.9, dirSign * -0.35, dirSign * 0.25];
      final offsets = [
        Offset(dirSign * -8.0, -7.0),
        Offset(dirSign * 2.0, -12.0),
        Offset(dirSign * 10.0, -4.0),
      ];
      for (var i = 0; i < 3; i++) {
        canvas.save();
        canvas.translate(origin.dx + offsets[i].dx, origin.dy + offsets[i].dy);
        canvas.rotate(angles[i]);
        canvas.scale(leafScale, leafScale);
        final leaf = Path()
          ..moveTo(0, 0)
          ..quadraticBezierTo(6, -8, 0, -18)
          ..quadraticBezierTo(-6, -8, 0, 0)
          ..close();
        canvas.drawPath(leaf, Paint()..color = leafColor);
        canvas.drawPath(
          leaf,
          Paint()
            ..color = const Color(0xFF9C7221)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.0,
        );
        canvas.restore();
      }
    }

    drawLeafCluster(const Offset(166.0, 178.0), 1.0);
    drawLeafCluster(const Offset(370.0, 178.0), -1.0);
  }

  void _paintGlint(
    Canvas canvas,
    double x,
    double y,
    double r,
    Color color,
  ) {
    final p = Path()
      ..moveTo(x, y - r)
      ..quadraticBezierTo(x + 0.07 * r, y - 0.1 * r, x + 0.7 * r, y)
      ..quadraticBezierTo(x + 0.07 * r, y + 0.1 * r, x, y + r)
      ..quadraticBezierTo(x - 0.07 * r, y + 0.1 * r, x - 0.7 * r, y)
      ..quadraticBezierTo(x - 0.07 * r, y - 0.1 * r, x, y - r)
      ..close();
    canvas.drawPath(p, Paint()..color = color);
  }

  void _paintHeart(
    Canvas canvas, {
    required double x,
    required double y,
    required double size,
    required Color color,
  }) {
    canvas.save();
    canvas.translate(x, y);
    canvas.scale(size / 10.0, size / 10.0);
    canvas.drawPath(_heartUnitPath, Paint()..color = color);
    canvas.restore();
  }

  void _paintCenteredText(
    Canvas canvas,
    String text, {
    required double x,
    required double baselineY,
    required TextStyle style,
    double? maxWidth,
  }) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
      maxLines: 1,
      ellipsis: maxWidth != null ? '…' : null,
    )..layout(maxWidth: maxWidth ?? double.infinity);
    final baseline = tp.computeDistanceToActualBaseline(TextBaseline.alphabetic);
    tp.paint(canvas, Offset(x - tp.width * 0.5, baselineY - baseline));
    tp.dispose();
  }

  @override
  bool shouldRepaint(covariant GratitudeJarScenePainter old) {
    return old.assets != assets ||
        old.frame.ms != frame.ms ||
        old.notes != notes ||
        old.writtenPaperImage != writtenPaperImage ||
        old.excludedNoteId != excludedNoteId ||
        old.showPaper != showPaper ||
        old.hasMovingNote != hasMovingNote ||
        old.showConfirmation != showConfirmation ||
        old.showHeader != showHeader ||
        old.safePadding != safePadding ||
        old.liteMode != liteMode ||
        old.shakeProgress != shakeProgress ||
        old.shakeSeed != shakeSeed ||
        old.engravedName != engravedName ||
        old.vineGrowthProgress != vineGrowthProgress ||
        old.crystalHighlightProgress != crystalHighlightProgress ||
        old.sanctuaryId != sanctuaryId ||
        old.paperColorCode != paperColorCode ||
        old.restingJarYOffset != restingJarYOffset ||
        old.restingJarScaleMultiplier != restingJarScaleMultiplier ||
        old.accentOverride != accentOverride;
  }
}
