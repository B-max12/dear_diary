import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'gratitude_jar_theme.dart';

/// Single cropped PNG sprite entry parsed from `assets/gratitude_jar/sprites.json`.
///
/// Both [dest] and [pivot] are already in preview design local units with trim
/// offsets included — draw the full PNG into [dest] directly via `drawImageRect`
/// with zero re-centering or extra +22 Y shift.
class GratitudeJarSpriteSpec {
  const GratitudeJarSpriteSpec({
    required this.id,
    required this.file,
    required this.dest,
    required this.pivot,
  });

  final String id;
  final String file;
  final Rect dest;
  final Offset pivot;

  String get assetPath => 'assets/gratitude_jar/$file';

  factory GratitudeJarSpriteSpec.fromJson(
    String id,
    Map<String, dynamic> json,
  ) {
    final d = json['dest'] as List<dynamic>;
    final p = json['pivot'] as List<dynamic>;
    return GratitudeJarSpriteSpec(
      id: id,
      file: json['file'] as String,
      dest: Rect.fromLTWH(
        (d[0] as num).toDouble(),
        (d[1] as num).toDouble(),
        (d[2] as num).toDouble(),
        (d[3] as num).toDouble(),
      ),
      pivot: Offset(
        (p[0] as num).toDouble(),
        (p[1] as num).toDouble(),
      ),
    );
  }
}

/// Complete manifest parsed from `assets/gratitude_jar/sprites.json`.
class GratitudeJarSpriteManifest {
  GratitudeJarSpriteManifest({
    required this.stageSize,
    required this.mouth,
    required this.openingWidth,
    required this.scrollCenter,
    required this.capCenter,
    required this.maskCommands,
    required this.maskHeadroomRect,
    required this.rearOrder,
    required this.overlayOrder,
    required this.lidOrder,
    required this.scrollOrder,
    required this.shared,
    required this.variants,
  })  : maskPath = _buildMaskPath(maskCommands),
        entryMaskPath = _buildEntryMaskPath(maskCommands, maskHeadroomRect);

  static const String assetPath = 'assets/gratitude_jar/sprites.json';
  static const String deskAssetPath = 'assets/gratitude_jar/writing-desk.png';

  final Size stageSize;
  final Offset mouth;
  final double openingWidth;
  final Offset scrollCenter;
  final Offset capCenter;
  final List<List<dynamic>> maskCommands;
  final Rect maskHeadroomRect;
  final List<String> rearOrder;
  final List<String> overlayOrder;
  final List<String> lidOrder;
  final List<String> scrollOrder;
  final Map<String, GratitudeJarSpriteSpec> shared;
  final Map<String, Map<String, GratitudeJarSpriteSpec>> variants;

  /// Local interior jar clipping path built from `maskCommands`.
  final Path maskPath;

  /// Non-zero union of [maskPath] and [maskHeadroomRect] used during entry
  /// (`t >= 3550 ms`) so the upper half of the falling scroll remains visible
  /// above the rim while the lower half passes cleanly behind the front glass.
  final Path entryMaskPath;

  /// Combines the 13 shared parts with the 13 palette-specific parts = 26 parts.
  Map<String, GratitudeJarSpriteSpec> partsForPalette(String paletteId) {
    final variant =
        variants[paletteId] ?? variants[GratitudeJarThemeCatalog.cosmicBloomId]!;
    return <String, GratitudeJarSpriteSpec>{
      ...shared,
      ...variant,
    };
  }

  static Path _buildMaskPath(List<List<dynamic>> commands) {
    final path = Path()..fillType = PathFillType.nonZero;
    for (final cmd in commands) {
      if (cmd.isEmpty) continue;
      final op = cmd[0] as String;
      switch (op) {
        case 'M':
          path.moveTo(
            (cmd[1] as num).toDouble(),
            (cmd[2] as num).toDouble(),
          );
        case 'L':
          path.lineTo(
            (cmd[1] as num).toDouble(),
            (cmd[2] as num).toDouble(),
          );
        case 'Q':
          path.quadraticBezierTo(
            (cmd[1] as num).toDouble(),
            (cmd[2] as num).toDouble(),
            (cmd[3] as num).toDouble(),
            (cmd[4] as num).toDouble(),
          );
        case 'Z':
          path.close();
      }
    }
    return path;
  }

  static Path _buildEntryMaskPath(
    List<List<dynamic>> commands,
    Rect headroomRect,
  ) {
    final base = _buildMaskPath(commands);
    final headroom = Path()
      ..fillType = PathFillType.nonZero
      ..addRect(headroomRect);
    final combined = Path.combine(PathOperation.union, base, headroom);
    combined.fillType = PathFillType.nonZero;
    return combined;
  }

  factory GratitudeJarSpriteManifest.fromJson(Map<String, dynamic> json) {
    final stage = json['stage'] as List<dynamic>;
    final mouth = json['mouth'] as List<dynamic>;
    final scrollCenter = json['scrollCenter'] as List<dynamic>;
    final capCenter = json['capCenter'] as List<dynamic>;
    final headroom = json['maskHeadroomRect'] as List<dynamic>;

    Map<String, GratitudeJarSpriteSpec> parseGroup(Map<String, dynamic> raw) {
      return {
        for (final entry in raw.entries)
          entry.key: GratitudeJarSpriteSpec.fromJson(
            entry.key,
            entry.value as Map<String, dynamic>,
          ),
      };
    }

    final rawVariants = json['variants'] as Map<String, dynamic>;
    final variants = <String, Map<String, GratitudeJarSpriteSpec>>{
      for (final entry in rawVariants.entries)
        entry.key: parseGroup(entry.value as Map<String, dynamic>),
    };

    return GratitudeJarSpriteManifest(
      stageSize: Size(
        (stage[0] as num).toDouble(),
        (stage[1] as num).toDouble(),
      ),
      mouth: Offset((mouth[0] as num).toDouble(), (mouth[1] as num).toDouble()),
      openingWidth: (json['openingWidth'] as num).toDouble(),
      scrollCenter: Offset(
        (scrollCenter[0] as num).toDouble(),
        (scrollCenter[1] as num).toDouble(),
      ),
      capCenter: Offset(
        (capCenter[0] as num).toDouble(),
        (capCenter[1] as num).toDouble(),
      ),
      maskCommands: (json['maskCommands'] as List<dynamic>)
          .map((e) => List<dynamic>.from(e as List<dynamic>))
          .toList(growable: false),
      maskHeadroomRect: Rect.fromLTWH(
        (headroom[0] as num).toDouble(),
        (headroom[1] as num).toDouble(),
        (headroom[2] as num).toDouble(),
        (headroom[3] as num).toDouble(),
      ),
      rearOrder: (json['rear'] as List<dynamic>).cast<String>().toList(),
      overlayOrder: (json['overlay'] as List<dynamic>).cast<String>().toList(),
      lidOrder: (json['lid'] as List<dynamic>).cast<String>().toList(),
      scrollOrder: (json['scroll'] as List<dynamic>).cast<String>().toList(),
      shared: parseGroup(json['shared'] as Map<String, dynamic>),
      variants: variants,
    );
  }

  static Future<GratitudeJarSpriteManifest> load({AssetBundle? bundle}) async {
    final b = bundle ?? rootBundle;
    final raw = await b.loadString(assetPath);
    return GratitudeJarSpriteManifest.fromJson(
      jsonDecode(raw) as Map<String, dynamic>,
    );
  }
}

/// Decoded sprite cache holding ONLY the shared sprites + desk + active palette
/// sprites (26 parts + desk + blank paper) so memory stays lean and painting
/// never decodes images per frame.
class GratitudeJarLoadedAssets {
  GratitudeJarLoadedAssets({
    required this.manifest,
    required this.palette,
    required this.writingDesk,
    required this.blankPaper,
    required this.sharedImages,
    required this.variantImages,
    required this.parts,
  });

  final GratitudeJarSpriteManifest manifest;
  final GratitudeJarPalette palette;
  final ui.Image writingDesk;
  final ui.Image blankPaper;
  final Map<String, ui.Image> sharedImages;
  final Map<String, ui.Image> variantImages;
  final Map<String, GratitudeJarSpriteSpec> parts;

  ui.Image? imageFor(String partId) =>
      variantImages[partId] ?? sharedImages[partId];

  GratitudeJarSpriteSpec? specFor(String partId) => parts[partId];

  bool _variantDisposed = false;
  bool _allDisposed = false;

  /// Disposes ONLY the palette-specific images (used when switching themes while
  /// keeping [writingDesk] and [sharedImages] alive).
  void disposeVariantOnly() {
    if (_variantDisposed || _allDisposed) return;
    _variantDisposed = true;
    blankPaper.dispose();
    for (final img in variantImages.values) {
      img.dispose();
    }
  }

  /// Disposes all decoded GPU images owned by this bundle.
  void disposeAll() {
    if (_allDisposed) return;
    _allDisposed = true;
    writingDesk.dispose();
    if (!_variantDisposed) {
      _variantDisposed = true;
      blankPaper.dispose();
      for (final img in variantImages.values) {
        img.dispose();
      }
    }
    for (final img in sharedImages.values) {
      img.dispose();
    }
  }
}

/// Loader that decodes only the shared sprites once and swaps only the active
/// palette's 13 variant sprites + blank paper on theme switch.
class GratitudeJarAssetLoader {
  GratitudeJarAssetLoader({AssetBundle? bundle})
      : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;

  GratitudeJarSpriteManifest? _manifest;
  ui.Image? _writingDesk;
  Map<String, ui.Image>? _sharedImages;
  GratitudeJarLoadedAssets? _current;
  bool _disposed = false;

  GratitudeJarLoadedAssets? get current => _current;

  Future<ui.Image> _decodeImage(String assetPath) async {
    final data = await _bundle.load(assetPath);
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    final frame = await codec.getNextFrame();
    codec.dispose();
    return frame.image;
  }

  /// Loads shared assets (once) and the requested [palette]'s 13 sprites + paper.
  Future<GratitudeJarLoadedAssets> loadForPalette(
    GratitudeJarPalette palette,
  ) async {
    if (_disposed) {
      throw StateError('GratitudeJarAssetLoader has been disposed.');
    }
    if (_current != null && _current!.palette.id == palette.id) {
      return _current!;
    }

    _manifest ??= await GratitudeJarSpriteManifest.load(bundle: _bundle);
    final manifest = _manifest!;

    _writingDesk ??=
        await _decodeImage(GratitudeJarSpriteManifest.deskAssetPath);

    if (_sharedImages == null) {
      final entries = await Future.wait(
        manifest.shared.entries.map((e) async {
          final img = await _decodeImage(e.value.assetPath);
          return MapEntry(e.key, img);
        }),
      );
      _sharedImages = Map<String, ui.Image>.fromEntries(entries);
    }

    final variantSpecs = manifest.variants[palette.id] ??
        manifest.variants[GratitudeJarThemeCatalog.cosmicBloomId]!;

    final paperFuture = _decodeImage(palette.paperAssetPath);
    final variantEntriesFuture = Future.wait(
      variantSpecs.entries.map((e) async {
        final img = await _decodeImage(e.value.assetPath);
        return MapEntry(e.key, img);
      }),
    );

    final blankPaper = await paperFuture;
    final variantEntries = await variantEntriesFuture;

    if (_disposed) {
      blankPaper.dispose();
      for (final e in variantEntries) {
        e.value.dispose();
      }
      throw StateError('GratitudeJarAssetLoader was disposed while loading.');
    }

    final previous = _current;
    final loaded = GratitudeJarLoadedAssets(
      manifest: manifest,
      palette: palette,
      writingDesk: _writingDesk!,
      blankPaper: blankPaper,
      sharedImages: _sharedImages!,
      variantImages: Map<String, ui.Image>.fromEntries(variantEntries),
      parts: manifest.partsForPalette(palette.id),
    );
    _current = loaded;

    // Schedule disposal of old variant sprites on a microtask/post-frame only
    // after the caller swaps state, or dispose cleanly if replacing.
    if (previous != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        previous.disposeVariantOnly();
      });
    }

    return loaded;
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    final cur = _current;
    _current = null;
    if (cur != null) {
      cur.disposeAll();
    } else {
      _writingDesk?.dispose();
      if (_sharedImages != null) {
        for (final img in _sharedImages!.values) {
          img.dispose();
        }
      }
    }
    _writingDesk = null;
    _sharedImages = null;
  }
}

/// Script & paragraph direction helpers for Latin (`JarHand`) + connected Urdu
/// (`Noto Naskh Arabic` / `Noto Nastaliq Urdu` / emoji fallback).
class GratitudeJarTypography {
  const GratitudeJarTypography._();

  static final RegExp _rtlScriptPattern = RegExp(
    r'[\u0600-\u06FF\u0750-\u077F\u08A0-\u08FF\uFB50-\uFDFF\uFE70-\uFEFF]',
  );
  static final RegExp _ltrStrongPattern = RegExp(r'[A-Za-z\u00C0-\u024F]');

  static bool containsUrduOrArabic(String text) =>
      _rtlScriptPattern.hasMatch(text);

  /// Determines paragraph direction from the first strong directional letter,
  /// defaulting to LTR when neutral (matches HTML `dir="auto"`).
  static TextDirection detectParagraphDirection(String text) {
    for (final rune in text.runes) {
      final ch = String.fromCharCode(rune);
      if (_rtlScriptPattern.hasMatch(ch)) return TextDirection.rtl;
      if (_ltrStrongPattern.hasMatch(ch)) return TextDirection.ltr;
    }
    return TextDirection.ltr;
  }

  static TextStyle noteTextStyle({
    required String text,
    required double fontSize,
    Color color = const Color(0xFF42293A),
    double height = 1.32,
  }) {
    final isUrdu = containsUrduOrArabic(text);
    return TextStyle(
      fontFamily: isUrdu ? 'Noto Naskh Arabic' : 'JarHand',
      fontFamilyFallback: isUrdu
          ? const [
              'Noto Nastaliq Urdu',
              'JarHand',
              'Noto Color Emoji',
              'serif',
              'sans-serif',
            ]
          : const [
              'Noto Naskh Arabic',
              'Noto Nastaliq Urdu',
              'Noto Color Emoji',
              'serif',
              'sans-serif',
            ],
      fontSize: fontSize,
      height: height,
      color: color,
    );
  }
}

/// Renders the live written note onto an in-memory `1026 x 612` `ui.Image`
/// backed by the supplied `<palette>_paper.png` (`342 x 204` design units @ 3x).
///
/// The returned `ui.Image` lives strictly in RAM and MUST be disposed once the
/// motion sequence ends, skips, or the app locks/backgrounds.
class GratitudeJarPaperRenderer {
  const GratitudeJarPaperRenderer._();

  static const int imageWidth = 1026;
  static const int imageHeight = 612;
  static const double designWidth = 342.0;
  static const double designHeight = 204.0;
  static const double pixelScale = 3.0;

  /// Default Antique Scroll color code (matches `<palette>_paper.png` with zero
  /// extra tint so reference comparisons match pixel-for-pixel).
  static const int defaultPaperColorCode = 0xFFE5A93C;

  /// Paper remains clean warm parchment across all ribbon color selections;
  /// `GratitudeNote.colorCode` styles the satin scroll ribbon & bow instead.
  static Color? toneWashForCode(int colorCode) => null;

  /// Renders the paper snapshot matching `preparePage()` in `Motion-Reference.txt`
  /// without any demo-only `"Preview only"` caption.
  static Future<ui.Image> renderToImage({
    required ui.Image blankPaper,
    required String noteText,
    int paperColorCode = defaultPaperColorCode,
  }) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(
      recorder,
      const Rect.fromLTWH(0, 0, 1026, 612),
    );
    canvas.scale(pixelScale, pixelScale);

    // 1. Supplied blank paper artwork (includes warm gradient, grain, double
    //    gold border, flanking gold rules, and palette heart).
    canvas.drawImageRect(
      blankPaper,
      Rect.fromLTWH(
        0,
        0,
        blankPaper.width.toDouble(),
        blankPaper.height.toDouble(),
      ),
      const Rect.fromLTWH(0, 0, designWidth, designHeight),
      Paint()..filterQuality = FilterQuality.medium,
    );

    // 2. Optional subtle stationery tone wash when user selects a non-default tone.
    final wash = toneWashForCode(paperColorCode);
    if (wash != null) {
      canvas.drawRect(
        const Rect.fromLTWH(10.5, 10.5, designWidth - 21.0, designHeight - 21.0),
        Paint()..color = wash,
      );
    }

    // 3. 'A LITTLE MEMORY' subtitle matching baseline y = 57 in design units.
    final labelPainter = TextPainter(
      text: const TextSpan(
        text: 'A LITTLE MEMORY',
        style: TextStyle(
          fontFamily: 'sans-serif',
          fontSize: 9.5,
          fontWeight: FontWeight.w600,
          letterSpacing: 1.9,
          color: Color(0xFF8D5841),
        ),
      ),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
    )..layout();
    final labelBaseline =
        labelPainter.computeDistanceToActualBaseline(TextBaseline.alphabetic);
    labelPainter.paint(
      canvas,
      Offset(171.0 - labelPainter.width / 2.0, 57.0 - labelBaseline),
    );
    labelPainter.dispose();

    // 4. Live wrapped handwriting + ruled lines (matches preparePage() lines 55-77).
    final cleaned = noteText.trim();
    if (cleaned.isNotEmpty) {
      final isUrdu = GratitudeJarTypography.containsUrduOrArabic(cleaned);
      final direction = GratitudeJarTypography.detectParagraphDirection(cleaned);
      double fontSize = isUrdu ? 24.0 : 28.0;

      List<String> wrapLines(double size) {
        final style = GratitudeJarTypography.noteTextStyle(
          text: cleaned,
          fontSize: size,
          height: 1.0,
        );
        final result = <String>[];
        for (final block in cleaned.split('\n')) {
          final words = block.split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
          if (words.isEmpty) {
            result.add('');
            continue;
          }
          String row = '';
          for (final word in words) {
            final cand = row.isEmpty ? word : '$row $word';
            final tp = TextPainter(
              text: TextSpan(text: cand, style: style),
              textDirection: direction,
              maxLines: 1,
            )..layout();
            final w = tp.width;
            tp.dispose();
            if (w > 294.0 && row.isNotEmpty) {
              result.add(row);
              row = word;
            } else {
              row = cand;
            }
          }
          if (row.isNotEmpty) {
            result.add(row);
          }
        }
        return result.isEmpty ? <String>[cleaned] : result;
      }

      var lines = wrapLines(fontSize);
      while (lines.length * fontSize * 1.32 > 101.0 && fontSize > 15.0) {
        fontSize -= 1.0;
        lines = wrapLines(fontSize);
      }
      if (lines.length > 5) {
        lines = lines.sublist(0, 5);
        lines[4] = '${lines[4]}…';
      }

      final dy = fontSize * 1.32;
      final rulePaint = Paint()..color = const Color(0x77CBB58B);
      final style = GratitudeJarTypography.noteTextStyle(
        text: cleaned,
        fontSize: fontSize,
        color: const Color(0xFF42293A),
        height: 1.0,
      );

      for (var i = 0; i < lines.length; i++) {
        final baselineY =
            120.0 + (i - (lines.length - 1) / 2.0) * dy + fontSize * 0.23;
        canvas.drawRect(
          Rect.fromLTWH(25.0, baselineY + fontSize * 0.33, 292.0, 0.58),
          rulePaint,
        );

        final lineStr = lines[i];
        if (lineStr.isEmpty) continue;
        final lineDir = GratitudeJarTypography.detectParagraphDirection(lineStr);
        final tp = TextPainter(
          text: TextSpan(text: lineStr, style: style),
          textDirection: lineDir,
          textAlign: TextAlign.center,
          maxLines: 1,
        )..layout();
        final baseline =
            tp.computeDistanceToActualBaseline(TextBaseline.alphabetic);
        if (tp.width > 293.0) {
          canvas.save();
          canvas.translate(171.0, baselineY);
          canvas.scale(293.0 / tp.width, 1.0);
          tp.paint(canvas, Offset(-tp.width / 2.0, -baseline));
          canvas.restore();
        } else {
          tp.paint(
            canvas,
            Offset(171.0 - tp.width / 2.0, baselineY - baseline),
          );
        }
        tp.dispose();
      }
    }

    final picture = recorder.endRecording();
    final image = await picture.toImage(imageWidth, imageHeight);
    picture.dispose();
    return image;
  }
}
