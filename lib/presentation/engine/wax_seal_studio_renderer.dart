import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../domain/entities/wax_seal_snapshot.dart';

// ──────────────────────────────────────────────────────────────────────────────
//  WAX STUDIO HEIGHT-FIELD ENGINE — Native Flutter Port of Wax-Studio-Kit
//
//  Implements Rendering.md & reference/wax.js:
//    • Decodes precomputed straight-RGBA height-fields/<shape>.png maps
//    • Rasterizes exact die-conforming borders + 16 vector motifs + shaped
//      monogram text + user handwritten custom signatures into an alpha mask
//    • Applies dual separable box blurs (fine + broad) into the wax height field
//    • Computes upper-left directional lighting, ambient occlusion, cast shadow,
//      micro-grain, specular gloss, antique patina, and sparse raised-relief
//      metallic leaf dusting (Gold Leaf, Silver Dust, Rose Bronze)
//    • Caches geometry separately from pigment/finish so color switches are fast
// ──────────────────────────────────────────────────────────────────────────────

class WaxVectorStroke {
  const WaxVectorStroke(this.width, this.pathData);

  /// `0` = filled path, `> 0` = stroked path width in `0..100` SVG coordinates.
  final double width;
  final String pathData;
}

/// Exact SVG path geometry & motif/border art ported from `reference/wax.js`.
abstract final class WaxVectorArt {
  static const double _tau = math.pi * 2.0;

  static String _pt(double x, double y) =>
      '${x.toStringAsFixed(2)} ${y.toStringAsFixed(2)}';

  static String _star(double x, double y, double w, [double? hOpt]) {
    final h = hOpt ?? w;
    return 'M${_pt(x, y - h)}'
        'Q${_pt(x + w * 0.12, y - h * 0.14)} ${_pt(x + w, y)}'
        'Q${_pt(x + w * 0.12, y + h * 0.14)} ${_pt(x, y + h)}'
        'Q${_pt(x - w * 0.12, y + h * 0.14)} ${_pt(x - w, y)}'
        'Q${_pt(x - w * 0.12, y - h * 0.14)} ${_pt(x, y - h)}Z';
  }

  static String _dot(double x, double y, double r) =>
      'M${_pt(x - r, y)}a$r $r 0 1 0 ${r * 2} 0a$r $r 0 1 0 -${r * 2} 0Z';

  static String _repeats(int n, String Function(int i, double t) fn) {
    final buf = StringBuffer();
    for (var i = 0; i < n; i++) {
      if (i > 0) buf.write(' ');
      buf.write(fn(i, i / n * _tau));
    }
    return buf.toString();
  }

  static String _rotpath(
    double a,
    String d, [
    double ox = 50,
    double oy = 50,
  ]) {
    final ca = math.cos(a);
    final sa = math.sin(a);
    return d.replaceAllMapped(RegExp(r'(-?[\d.]+) (-?[\d.]+)'), (m) {
      final x = double.parse(m.group(1)!);
      final y = double.parse(m.group(2)!);
      return _pt(
        ox + (x - ox) * ca - (y - oy) * sa,
        oy + (x - ox) * sa + (y - oy) * ca,
      );
    });
  }

  static final Map<String, List<WaxVectorStroke>> _motifStrokes = {
    'quillInk': [
      const WaxVectorStroke(
        0,
        'M22 83 C25 72 30 58 43 43 Q58 26 77 17 C57 30 42 46 34 60 Q27 74 26 82 Z',
      ),
      const WaxVectorStroke(
        0,
        'M31 53 Q31 40 40 29 L39 37 Q45 21 56 17 L50 25 Q63 13 85 12 Q47 28 31 53Z '
        'M36 58 Q52 32 84 14 Q80 28 69 36 L60 37 L67 40 Q58 47 47 49 L55 50 Q48 55 36 58Z',
      ),
      const WaxVectorStroke(
        2.7,
        'M26 84 C36 77 45 77 43 82 C41 88 34 87 38 82 Q42 77 53 80',
      ),
      const WaxVectorStroke(
        3.4,
        'M62 59 H77 V65 H62 Z M65 65 Q65 68 59 71 Q56 74 57 81 Q70 85 82 81 Q83 74 80 71 Q74 68 74 65',
      ),
      WaxVectorStroke(
        0,
        'M60 76 Q65 73 70 75 Q76 77 79 75 L79 79 Q70 81 60 79Z '
        '${_star(20, 43, 5.7, 8)}${_star(26, 30, 2.8, 3.8)}${_star(84, 47, 4, 5.6)}',
      ),
    ],
    'initials': const [
      WaxVectorStroke(
        3.0,
        'M15 29V72H24C47 72 47 29 24 29H15ZM55 29V72H64C87 72 87 29 64 29H55Z',
      ),
    ],
    'customSignature': const [
      WaxVectorStroke(
        3.4,
        'M16 68 Q28 28 40 58 Q47 73 56 42 Q64 19 72 52 Q78 66 86 48',
      ),
      WaxVectorStroke(
        2.2,
        'M20 79 Q50 72 84 78',
      ),
    ],
    'botanicalBranch': [
      const WaxVectorStroke(3.6, 'M22 89 Q38 49 75 21'),
      WaxVectorStroke(
        0,
        'M60 33 Q62 15 85 11 Q82 30 60 33Z M51 40 Q32 29 46 10 Q56 25 51 40Z '
        'M39 56 Q17 51 21 31 Q38 38 39 56Z M29 74 Q9 73 9 54 Q24 57 29 74Z '
        'M53 43 Q72 31 88 44 Q71 55 53 43Z M40 60 Q60 49 74 63 Q57 73 40 60Z '
        'M30 78 Q45 68 59 82 Q41 90 30 78Z ${_dot(30, 26, 3.6)}${_dot(83, 57, 3.5)}',
      ),
    ],
    'crescentStar': [
      WaxVectorStroke(
        0,
        'M58 9 A41 41 0 1 0 90 57 A32 32 0 1 1 58 9Z '
        'M65 20L69 32L82 33L72 41L75 54L65 46L54 54L58 41L48 33L61 32Z '
        '${_star(45, 21, 4.4, 6)}${_star(47, 55, 4, 5)}${_star(83, 19, 3)}',
      ),
    ],
    'royalCrown': [
      const WaxVectorStroke(
        4.0,
        'M14 33L25 66H75L86 33L65 47L50 21L35 47Z M26 75Q50 79 74 75',
      ),
      WaxVectorStroke(
        0,
        '${_dot(14, 30, 4.5)}${_dot(86, 30, 4.5)}${_dot(50, 18, 5)}'
        '${_star(50, 49, 8, 10)}${_dot(31, 57, 3)}${_dot(69, 57, 3)}',
      ),
    ],
    'compass': [
      WaxVectorStroke(
        2.8,
        '${_dot(50, 50, 32)}${_repeats(8, (i, t) => _rotpath(t, 'M50 9L57 33L50 38L43 33Z'))}',
      ),
      WaxVectorStroke(
        0,
        '${_repeats(8, (i, t) => _rotpath(t, 'M50 9L57 33L50 38Z'))}${_dot(50, 50, 7)}',
      ),
    ],
    'laurelWreath': [
      const WaxVectorStroke(
        2.8,
        'M60 89 C18 72 7 44 35 16 M40 89 C82 72 93 44 65 16',
      ),
      WaxVectorStroke(
        0,
        '${_repeats(7, (i, _) {
          final a = -0.9 + i * 0.325;
          return '${_rotpath(a, 'M19 48Q13 41 22 33Q24 42 19 48Z M16 50Q4 47 5 35Q12 38 16 50Z', 53, 46)}'
              '${_rotpath(-a, 'M81 48Q87 41 78 33Q76 42 81 48Z M84 50Q96 47 95 35Q88 38 84 50Z', 47, 46)}';
        })}${_star(50, 42, 11, 15)}',
      ),
    ],
    'geometricPattern': [
      WaxVectorStroke(
        3.1,
        _repeats(8, (i, t) => _rotpath(t, 'M50 10Q72 30 50 51Q28 30 50 10Z')),
      ),
      WaxVectorStroke(
        0,
        '${_dot(50, 50, 5)}${_repeats(8, (i, t) => _dot(50 + 39 * math.sin(t + math.pi / 8), 50 + 39 * math.cos(t + math.pi / 8), 2.2))}',
      ),
    ],
    'roseBlossom': const [
      WaxVectorStroke(
        3.1,
        'M33 54 Q24 36 46 27 Q66 20 75 38 Q82 53 60 62 Q41 72 35 56 Q25 43 15 45 '
        'Q15 65 33 69 Q41 80 56 71 Q67 74 76 63 Q91 56 81 38 Q80 19 62 20 Q46 6 33 24 '
        'Q13 24 18 43 M36 43 Q42 26 58 36 Q72 43 56 54 Q47 59 42 51 Q37 44 50 41 Q57 41 52 47 '
        'M51 75Q45 82 50 92',
      ),
      WaxVectorStroke(
        0,
        'M43 79 Q26 72 21 76 Q27 90 43 79 M55 83 Q64 74 76 76 Q67 91 55 83',
      ),
    ],
    'skeletonKey': [
      const WaxVectorStroke(
        4.2,
        'M52 48Q44 45 46 35Q46 26 56 25Q55 13 68 14Q81 13 80 26Q90 35 80 43Q74 49 68 45'
        'Q64 54 56 52 L24 84L16 78L18 74L13 69L19 63L26 69L30 65L25 59L31 53L38 59Z M43 48L57 62',
      ),
      WaxVectorStroke(3.0, _dot(65, 33, 7)),
      WaxVectorStroke(0, '${_star(34, 26, 6, 9)}${_star(70, 72, 5, 8)}'),
    ],
    'wiseOwl': [
      const WaxVectorStroke(
        3.6,
        'M23 39L17 18Q36 21 43 27Q50 25 57 27Q64 21 83 18L77 39Q94 75 50 87Q6 75 23 39Z '
        'M22 42Q24 24 43 35Q50 40 50 52Q32 66 22 42 M78 42Q76 24 57 35Q50 40 50 52Q68 66 78 42 '
        'M33 62L40 68L46 62 M54 62L60 68L67 62 M44 73L50 78L56 73',
      ),
      WaxVectorStroke(
        0,
        '${_dot(36, 44, 5)}${_dot(64, 44, 5)}M45 53L55 53L50 61Z',
      ),
    ],
    'monarchButterfly': [
      const WaxVectorStroke(
        3.4,
        'M50 42Q47 28 38 20M50 42Q53 28 62 20 M50 40V75',
      ),
      const WaxVectorStroke(
        3.7,
        'M45 44Q28 20 13 23Q6 46 23 54Q12 62 23 76Q36 88 45 65Z'
        'M55 44Q72 20 87 23Q94 46 77 54Q88 62 77 76Q64 88 55 65Z '
        'M23 54L43 54L23 38M77 54L57 54L77 38 M44 54L30 69 M56 54L70 69',
      ),
      WaxVectorStroke(0, '${_dot(38, 20, 3)}${_dot(62, 20, 3)}'),
    ],
    'treeOfLife': const [
      WaxVectorStroke(
        3.8,
        'M28 85Q52 82 49 61Q47 49 36 40 L35 30 M49 62Q55 46 66 41L68 32'
        'M51 66Q54 83 72 85M50 80L44 88M53 81L58 87M50 52V26 '
        'M39 45Q30 49 19 41M60 46Q72 46 80 40 M47 67Q37 57 30 60 M54 67Q66 58 71 60',
      ),
      WaxVectorStroke(
        0,
        'M50 28Q38 18 50 7Q62 18 50 28M35 32Q21 29 25 17Q37 18 35 32'
        'M66 32Q66 17 78 17Q79 32 66 32M23 41Q7 43 11 30Q20 30 23 41 '
        'M76 41Q79 30 89 30Q93 42 76 41 M29 58Q16 67 11 52Q21 49 29 58'
        'M71 58Q84 67 89 52Q79 49 71 58',
      ),
    ],
    'zodiacAries': const [
      WaxVectorStroke(
        5.6,
        'M23 49C4 27 26 14 39 30Q50 42 50 85Q50 42 61 30C74 14 96 27 77 49',
      ),
    ],
    'zodiacTaurus': [
      WaxVectorStroke(5.5, '${_dot(50, 58, 25)}M13 17Q50 51 87 17'),
    ],
    'zodiacGemini': const [
      WaxVectorStroke(
        5.5,
        'M23 17Q50 28 77 17M23 83Q50 72 77 83M34 22V78M66 22V78',
      ),
    ],
    'zodiacCancer': [
      WaxVectorStroke(
        5.0,
        '${_dot(31, 44, 13)}${_dot(69, 56, 13)}M20 37Q40 10 81 27M80 63Q60 90 19 73',
      ),
    ],
  };

  static final Map<String, ({double length, List<Offset> points})>
      _contourCache = {};
  static final Map<String, List<WaxVectorStroke>> _borderCache = {};
  static final Map<String, Path> _parsedPathCache = {};

  static List<WaxVectorStroke> motifStrokes(String motifId) =>
      _motifStrokes[motifId] ?? _motifStrokes['quillInk']!;

  /// Exact arc-length resampled contour from `reference/wax.js` `contour(id)`.
  static ({double length, List<Offset> points}) contour(String shapeId) {
    final cached = _contourCache[shapeId];
    if (cached != null) return cached;

    final raw = <Offset>[];
    void cubic(
      double x1,
      double y1,
      double x2,
      double y2,
      double x3,
      double y3,
    ) {
      final p0 = raw.last;
      for (var i = 1; i <= 80; i++) {
        final t = i / 80.0;
        final q = 1.0 - t;
        final x = q * q * q * p0.dx +
            3 * q * q * t * x1 +
            3 * q * t * t * x2 +
            t * t * t * x3;
        final y = q * q * q * p0.dy +
            3 * q * q * t * y1 +
            3 * q * t * t * y2 +
            t * t * t * y3;
        raw.add(Offset(x, y));
      }
    }

    if (shapeId == 'heart') {
      raw.add(const Offset(0, -0.41));
      cubic(0.21, -0.75, 0.72, -0.65, 0.72, -0.205);
      cubic(0.72, 0.14, 0.32, 0.455, 0, 0.695);
      cubic(-0.32, 0.455, -0.72, 0.14, -0.72, -0.205);
      cubic(-0.72, -0.65, -0.21, -0.75, 0, -0.41);
    } else if (shapeId == 'shield') {
      raw.add(const Offset(0, -0.70));
      cubic(0.22, -0.563, 0.45, -0.565, 0.59, -0.56);
      cubic(0.602, 0.07, 0.547, 0.46, 0, 0.73);
      cubic(-0.547, 0.46, -0.602, 0.07, -0.59, -0.56);
      cubic(-0.45, -0.565, -0.22, -0.563, 0, -0.70);
    } else if (shapeId == 'octagon') {
      final pts = <Offset>[];
      for (var i = 0; i <= 8; i++) {
        final a = math.pi / 8.0 - i * math.pi / 4.0;
        pts.add(Offset(0.7 * math.sin(a), -0.7 * math.cos(a)));
      }
      raw.addAll(pts.reversed);
    } else {
      for (var i = 0; i <= 480; i++) {
        final a = i * _tau / 480.0;
        raw.add(
          shapeId == 'oval'
              ? Offset(0.541 * math.sin(a), -0.717 * math.cos(a))
              : Offset(0.661 * math.sin(a), -0.661 * math.cos(a)),
        );
      }
    }

    final lens = <double>[0.0];
    for (var i = 1; i < raw.length; i++) {
      lens.add(lens.last + (raw[i] - raw[i - 1]).distance);
    }
    final total = lens.last;
    final out = <Offset>[];
    var j = 0;
    for (var i = 0; i < 1024; i++) {
      final v = total * i / 1024.0;
      while (j + 1 < lens.length - 1 && lens[j + 1] < v) {
        j++;
      }
      final seg = lens[j + 1] - lens[j];
      final t = seg > 0 ? (v - lens[j]) / seg : 0.0;
      out.add(
        Offset(
          raw[j].dx + (raw[j + 1].dx - raw[j].dx) * t,
          raw[j].dy + (raw[j + 1].dy - raw[j].dy) * t,
        ),
      );
    }
    final res = (length: total, points: List<Offset>.unmodifiable(out));
    _contourCache[shapeId] = res;
    return res;
  }

  static Path contourPath(String shapeId, [double k = 1.0]) {
    final pts = contour(shapeId).points;
    final p = Path();
    for (var i = 0; i < pts.length; i += 8) {
      final x = 50.0 + pts[i].dx * 50.0 * k;
      final y = 50.0 + pts[i].dy * 50.0 * k;
      if (i == 0) {
        p.moveTo(x, y);
      } else {
        p.lineTo(x, y);
      }
    }
    p.close();
    return p;
  }

  static String _contourPathData(String shapeId, [double k = 1.0]) {
    final pts = contour(shapeId).points;
    final buf = StringBuffer();
    for (var i = 0; i < pts.length; i += 8) {
      final x = 50.0 + pts[i].dx * 50.0 * k;
      final y = 50.0 + pts[i].dy * 50.0 * k;
      buf.write(i == 0 ? 'M' : 'L');
      buf.write(_pt(x, y));
    }
    buf.write('Z');
    return buf.toString();
  }

  /// Exact die-conforming border geometry ported from `borderArt(id, name)`.
  static List<WaxVectorStroke> borderArt(String shapeId, String borderName) {
    final key = '$shapeId|$borderName';
    final cached = _borderCache[key];
    if (cached != null) return cached;

    final c = contour(shapeId);
    final total = c.length;
    final out = c.points;
    final paths = <WaxVectorStroke>[];
    void ring(double k, double w) =>
        paths.add(WaxVectorStroke(w, _contourPathData(shapeId, k)));

    ring(0.941, 0.53);
    if (borderName == 'doubleRing') {
      ring(0.893, 1.42);
      ring(0.839, 0.47);
      _borderCache[key] = paths;
      return paths;
    }

    const ratio = 0.869;
    final units = switch (borderName) {
      'greekKey' => 0.138,
      'laurelWreath' => 0.142,
      'ropeTwist' => 0.061,
      _ => 0.077,
    };
    final count = (total * ratio / units).round().clamp(12, 240);

    Offset pointAt(int i, double x, double y) {
      final p = ((i + x) * 1024.0 / count + 1024.0) % 1024.0;
      final k = p.floor() % 1024;
      final frac = p - p.floor();
      final v = out[k];
      final u = out[(k + 1) % 1024];
      final a = out[(k + 1020) % 1024];
      final b = out[(k + 4) % 1024];
      final len = math.max(1e-6, (b - a).distance);
      final bx = v.dx + (u.dx - v.dx) * frac;
      final by = v.dy + (u.dy - v.dy) * frac;
      return Offset(
        50.0 + 50.0 * ratio * bx - (b.dy - a.dy) * y / len,
        50.0 + 50.0 * ratio * by + (b.dx - a.dx) * y / len,
      );
    }

    String ptAt(int i, double x, double y) {
      final o = pointAt(i, x, y);
      return _pt(o.dx, o.dy);
    }

    if (borderName == 'ropeTwist') {
      ring(0.80, 0.44);
      final d = _repeats(
        count,
        (i, _) =>
            'M${ptAt(i, -0.27, 1.12)}Q${ptAt(i, -0.23, -0.13)} ${ptAt(i, 0.27, -1.12)}',
      );
      paths.add(WaxVectorStroke(1.84, d));
    } else if (borderName == 'plainBead') {
      ring(0.802, 0.52);
      final d = _repeats(count, (i, _) {
        final o = pointAt(i, 0, 0);
        return _dot(o.dx, o.dy, 1.29);
      });
      paths.add(WaxVectorStroke(0, d));
    } else if (borderName == 'greekKey') {
      ring(0.79, 0.55);
      final d = _repeats(count, (i, _) {
        const pts = [
          [0.0, 1.58],
          [0.0, -1.64],
          [0.745, -1.64],
          [0.745, 0.06],
          [0.46, 0.06],
          [0.46, -0.38],
        ];
        final poly = pts.map((p) => ptAt(i, p[0], p[1])).join('L');
        return 'M${poly}M${ptAt(i, 0.23, 1.58)}L${ptAt(i, 1.0, 1.58)}';
      });
      paths.add(WaxVectorStroke(0.83, d));
    } else {
      // laurelWreath
      ring(0.869, 0.6);
      final d = _repeats(count, (i, _) {
        final buf = StringBuffer();
        for (final dir in const [-1.0, 1.0]) {
          buf.write(
            'M${ptAt(i, 0, 0)}Q${ptAt(i, 0.11, 2.3 * dir)} ${ptAt(i, 0.76, 2.28 * dir)}'
            'Q${ptAt(i, 0.5, 0.3 * dir)} ${ptAt(i, 0, 0)}Z ',
          );
        }
        return buf.toString();
      });
      paths.add(WaxVectorStroke(0, d));
    }

    _borderCache[key] = paths;
    return paths;
  }

  /// Exact motif scale & vertical offset from `placeMotif(shape, id)`.
  static ({double size, double dy}) placeMotif(String shape, String motifId) {
    var (size, dy) = switch (shape) {
      'oval' => (0.84, 0.0),
      'heart' => (0.68, -0.011),
      'shield' => (0.84, -0.086),
      'octagon' => (0.951, 0.0),
      _ => (0.972, 0.0),
    };
    if (motifId == 'quillInk' || motifId == 'skeletonKey') {
      size *= shape == 'heart' ? 0.89 : 0.936;
      dy -= 0.006;
    } else if (motifId == 'laurelWreath' && shape == 'shield') {
      size *= 0.88;
    } else if (motifId == 'initials') {
      size *= 1.11;
    } else if (motifId == 'customSignature') {
      size *= shape == 'heart' ? 0.92 : 0.96;
    }
    return (size: size, dy: dy);
  }

  /// Parses an SVG path `d` string (`M/m/L/l/H/h/V/v/C/c/Q/q/A/a/Z/z`) into a
  /// cached Flutter [Path].
  static Path parsePath(String d) {
    final cached = _parsedPathCache[d];
    if (cached != null) return cached;

    final path = Path();
    final tokens = RegExp(
      r'[MmLlHhVvCcQqAaZz]|[-+]?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?',
    ).allMatches(d).map((m) => m.group(0)!).toList();

    var idx = 0;
    var cmd = '';
    var cx = 0.0;
    var cy = 0.0;
    var sx = 0.0;
    var sy = 0.0;

    bool isCommand(String s) =>
        s.length == 1 && RegExp(r'[MmLlHhVvCcQqAaZz]').hasMatch(s);
    double nextNum() => double.parse(tokens[idx++]);

    while (idx < tokens.length) {
      if (isCommand(tokens[idx])) {
        cmd = tokens[idx++];
      }
      if (cmd == 'Z' || cmd == 'z') {
        path.close();
        cx = sx;
        cy = sy;
        cmd = '';
        continue;
      }
      if (idx >= tokens.length) break;

      switch (cmd) {
        case 'M':
          cx = nextNum();
          cy = nextNum();
          sx = cx;
          sy = cy;
          path.moveTo(cx, cy);
          cmd = 'L';
        case 'm':
          cx += nextNum();
          cy += nextNum();
          sx = cx;
          sy = cy;
          path.moveTo(cx, cy);
          cmd = 'l';
        case 'L':
          cx = nextNum();
          cy = nextNum();
          path.lineTo(cx, cy);
        case 'l':
          cx += nextNum();
          cy += nextNum();
          path.lineTo(cx, cy);
        case 'H':
          cx = nextNum();
          path.lineTo(cx, cy);
        case 'h':
          cx += nextNum();
          path.lineTo(cx, cy);
        case 'V':
          cy = nextNum();
          path.lineTo(cx, cy);
        case 'v':
          cy += nextNum();
          path.lineTo(cx, cy);
        case 'C':
          final x1 = nextNum();
          final y1 = nextNum();
          final x2 = nextNum();
          final y2 = nextNum();
          cx = nextNum();
          cy = nextNum();
          path.cubicTo(x1, y1, x2, y2, cx, cy);
        case 'c':
          final x1 = cx + nextNum();
          final y1 = cy + nextNum();
          final x2 = cx + nextNum();
          final y2 = cy + nextNum();
          cx += nextNum();
          cy += nextNum();
          path.cubicTo(x1, y1, x2, y2, cx, cy);
        case 'Q':
          final x1 = nextNum();
          final y1 = nextNum();
          cx = nextNum();
          cy = nextNum();
          path.quadraticBezierTo(x1, y1, cx, cy);
        case 'q':
          final x1 = cx + nextNum();
          final y1 = cy + nextNum();
          cx += nextNum();
          cy += nextNum();
          path.quadraticBezierTo(x1, y1, cx, cy);
        case 'A':
        case 'a':
          final rx = nextNum();
          final ry = nextNum();
          final rot = nextNum();
          final largeArc = nextNum() != 0;
          final sweep = nextNum() != 0;
          var ex = nextNum();
          var ey = nextNum();
          if (cmd == 'a') {
            ex += cx;
            ey += cy;
          }
          path.arcToPoint(
            Offset(ex, ey),
            radius: Radius.elliptical(rx, ry),
            rotation: rot,
            largeArc: largeArc,
            clockwise: sweep,
          );
          cx = ex;
          cy = ey;
        default:
          idx++;
      }
    }

    if (_parsedPathCache.length > 200) {
      _parsedPathCache.clear();
    }
    _parsedPathCache[d] = path;
    return path;
  }

  /// Paints a motif (16 glyphs, live shaped monogram, or handwritten custom
  /// signature) in `0..100` SVG coordinates using [color].
  static void paintMotif(
    Canvas canvas, {
    required String motifId,
    required Color color,
    String initialsText = 'DD',
    List<List<List<double>>> customSignatureStrokes = const [],
    double strokeScale = 1.0,
  }) {
    final fillPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    if (motifId == 'initials') {
      final raw = initialsText.trim().isEmpty ? 'DD' : initialsText.trim();
      final isRtl = RegExp(
        r'[\u0600-\u06FF\u0750-\u077F\uFB50-\uFDFF\uFE70-\uFEFF]',
      ).hasMatch(raw);
      final tp = TextPainter(
        text: TextSpan(
          text: raw,
          style: TextStyle(
            fontFamily: 'WaxLora',
            fontFamilyFallback: const ['serif'],
            fontSize: raw.runes.length <= 2 ? 49 : 39,
            fontWeight: FontWeight.w700,
            color: color,
            height: 1.0,
          ),
        ),
        textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
        textAlign: TextAlign.center,
        maxLines: 1,
      )..layout(maxWidth: 88);
      final scaleX = tp.width > 82 ? 82 / tp.width : 1.0;
      canvas.save();
      canvas.translate(50, 52);
      canvas.scale(scaleX, 1.0);
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
      return;
    }

    if (motifId == 'customSignature' &&
        customSignatureStrokes.any((s) => s.length >= 2)) {
      final strokePaint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.6 * strokeScale
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..isAntiAlias = true;

      // Map normalized [0..1] signature box safely inside [12..88] so strokes
      // never touch the die border on any contour (including Heart & Shield).
      const margin = 12.0;
      const span = 76.0;
      for (final stroke in customSignatureStrokes) {
        if (stroke.length < 2) continue;
        final path = Path();
        final p0 = Offset(
          margin + stroke[0][0] * span,
          margin + stroke[0][1] * span,
        );
        path.moveTo(p0.dx, p0.dy);
        if (stroke.length == 2) {
          path.lineTo(
            margin + stroke[1][0] * span,
            margin + stroke[1][1] * span,
          );
        } else {
          for (var i = 1; i < stroke.length - 1; i++) {
            final curr = Offset(
              margin + stroke[i][0] * span,
              margin + stroke[i][1] * span,
            );
            final next = Offset(
              margin + stroke[i + 1][0] * span,
              margin + stroke[i + 1][1] * span,
            );
            final mid = Offset(
              (curr.dx + next.dx) * 0.5,
              (curr.dy + next.dy) * 0.5,
            );
            path.quadraticBezierTo(curr.dx, curr.dy, mid.dx, mid.dy);
          }
          final last = stroke.last;
          path.lineTo(margin + last[0] * span, margin + last[1] * span);
        }
        canvas.drawPath(path, strokePaint);
      }
      return;
    }

    for (final s in motifStrokes(motifId)) {
      final path = parsePath(s.pathData);
      if (s.width > 0) {
        canvas.drawPath(
          path,
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = s.width * strokeScale
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..isAntiAlias = true,
        );
      } else {
        canvas.drawPath(path, fillPaint);
      }
    }
  }

  static void paintBorder(
    Canvas canvas, {
    required String shapeId,
    required String borderName,
    required Color color,
    double extraStroke = 0.0,
  }) {
    final fillPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    for (final s in borderArt(shapeId, borderName)) {
      final path = parsePath(s.pathData);
      if (s.width > 0) {
        canvas.drawPath(
          path,
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = s.width + extraStroke
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..isAntiAlias = true,
        );
      } else {
        canvas.drawPath(path, fillPaint);
      }
    }
  }
}

class _BaseHeightField {
  _BaseHeightField({
    required this.n,
    required this.baseH,
    required this.tint,
    required this.grain,
    required this.alpha,
  });

  final int n;
  final Float32List baseH;
  final Float32List tint;
  final Float32List grain;
  final Float32List alpha;
}

class _CachedGeometry {
  _CachedGeometry({
    required this.n,
    required this.h,
    required this.avg,
    required this.alpha,
    required this.grain,
    required this.tint,
    required this.relief,
    required this.broad,
  });

  final int n;
  final Float32List h;
  final Float32List avg;
  final Float32List alpha;
  final Float32List grain;
  final Float32List tint;
  final Float32List relief;
  final Float32List broad;
}

/// Asynchronous height-field wax seal renderer with separated geometry & image
/// LRU caching so wax color/finish changes reuse geometry cleanly.
class WaxStudioRenderer {
  WaxStudioRenderer._();
  static final WaxStudioRenderer instance = WaxStudioRenderer._();

  static const int _maxImageCache = 24;
  static const int _maxGeomCache = 12;

  final Map<String, _BaseHeightField> _baseFields = {};
  final LinkedHashMap<String, _CachedGeometry> _geomCache = LinkedHashMap();
  final LinkedHashMap<String, ui.Image> _imageCache = LinkedHashMap();
  final LinkedHashMap<String, ui.Image> _liquidCache = LinkedHashMap();
  final Map<String, Future<ui.Image?>> _inFlight = {};

  /// Clears cached GPU textures cleanly (safe to call on low memory / tests).
  void clearCache() {
    for (final img in _imageCache.values) {
      img.dispose();
    }
    for (final img in _liquidCache.values) {
      img.dispose();
    }
    _imageCache.clear();
    _liquidCache.clear();
    _geomCache.clear();
    _inFlight.clear();
  }

  /// Returns an already-cached rendered wax seal [ui.Image] synchronously if ready.
  ui.Image? getCachedSeal(WaxSealSnapshot snapshot, {int rasterSize = 320}) {
    final key = snapshot.renderCacheKey(rasterSize);
    final img = _imageCache.remove(key);
    if (img != null) {
      _imageCache[key] = img;
    }
    return img;
  }

  /// Renders (or retrieves from cache) a photorealistic height-field shaded wax
  /// seal [ui.Image] matching `Rendering.md` and `reference/wax.js`.
  Future<ui.Image?> renderSeal(
    WaxSealSnapshot snapshot, {
    int rasterSize = 320,
  }) async {
    final key = snapshot.renderCacheKey(rasterSize);
    final hit = getCachedSeal(snapshot, rasterSize: rasterSize);
    if (hit != null) return hit;

    final pending = _inFlight[key];
    if (pending != null) return pending;

    final future = _renderSealUncached(snapshot, rasterSize, key);
    _inFlight[key] = future;
    try {
      return await future;
    } finally {
      _inFlight.remove(key);
    }
  }

  /// Renders a fresh molten wax pool (`liquid()` in `wax.js`) for press animation.
  Future<ui.Image?> renderLiquidPool(
    WaxSealSnapshot snapshot, {
    int rasterSize = 240,
  }) async {
    final key = '${snapshot.shape}|${snapshot.waxColorName}|$rasterSize';
    final cached = _liquidCache[key];
    if (cached != null) return cached;

    try {
      final base = await _loadBaseField(snapshot.shape, rasterSize);
      final n = base.n;
      final len = n * n;
      final edge = Float32List.fromList(base.alpha);
      _boxBlur(edge, n, math.max(1, (0.021 * n).round()), 3);

      final w = Float32List(len);
      final alpha = Float32List(len);
      final tint = Float32List.fromList(base.tint);
      final zeros = Float32List(len);

      for (var y = 0, i = 0; y < n; y++) {
        final v = (y + 0.5) * 2.0 / n - 1.0;
        for (var x = 0; x < n; x++, i++) {
          final u = (x + 0.5) * 2.0 / n - 1.0;
          final r2 = u * u + v * v;
          final surface = (0.151 - 0.11 * r2).clamp(0.0, 0.25);
          w[i] = surface * math.sqrt(_smooth(0.11, 0.96, edge[i]));
          alpha[i] = _smooth(0.20, 0.29, edge[i]);
          tint[i] += 0.053;
        }
      }

      final avg = Float32List.fromList(w);
      _boxBlur(avg, n, math.max(1, (0.012 * n).round()), 2);
      final geom = _CachedGeometry(
        n: n,
        h: w,
        avg: avg,
        alpha: alpha,
        grain: base.grain,
        tint: tint,
        relief: zeros,
        broad: zeros,
      );
      final img = await _shadeToImage(
        geom,
        snapshot.copyWith(dusting: 'none', patinaIntensity: 0.0),
      );
      if (_liquidCache.length >= 10) {
        final oldest = _liquidCache.keys.first;
        _liquidCache.remove(oldest)?.dispose();
      }
      _liquidCache[key] = img;
      return img;
    } catch (_) {
      return null;
    }
  }

  /// Exports a transparent PNG byte buffer of the seal (without UI shadow).
  Future<Uint8List?> exportSealPngBytes(
    WaxSealSnapshot snapshot, {
    int size = 512,
  }) async {
    final img = await renderSeal(snapshot, rasterSize: size);
    if (img == null) return null;
    final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
    return byteData?.buffer.asUint8List();
  }

  Future<ui.Image?> _renderSealUncached(
    WaxSealSnapshot snapshot,
    int rasterSize,
    String fullKey,
  ) async {
    try {
      final geom = await _getOrBuildGeometry(snapshot, rasterSize);
      final img = await _shadeToImage(geom, snapshot);
      if (_imageCache.length >= _maxImageCache) {
        final oldest = _imageCache.keys.first;
        _imageCache.remove(oldest)?.dispose();
      }
      _imageCache[fullKey] = img;
      return img;
    } catch (e) {
      debugPrint('[WaxStudioRenderer] render fallback: $e');
      return null;
    }
  }

  Future<_CachedGeometry> _getOrBuildGeometry(
    WaxSealSnapshot snapshot,
    int rasterSize,
  ) async {
    final gKey = snapshot.geometryCacheKey(rasterSize);
    final hit = _geomCache.remove(gKey);
    if (hit != null) {
      _geomCache[gKey] = hit;
      return hit;
    }

    final base = await _loadBaseField(snapshot.shape, rasterSize);
    final n = base.n;
    final marks = await _rasterizeMarksMask(snapshot, n);

    final broad = Float32List.fromList(marks);
    _boxBlur(broad, n, math.max(1, (n * 0.0078).round()), 3);

    final relief = marks;
    _boxBlur(relief, n, math.max(1, (n * 0.0029).round()), 2);

    final len = n * n;
    final h = Float32List(len);
    for (var i = 0; i < len; i++) {
      final cov = base.alpha[i];
      if (cov <= 0) continue;
      final pressed = relief[i] * 0.0128 + broad[i] * 0.0205;
      h[i] = math.max(0.0, base.baseH[i] + pressed * cov);
    }

    final avg = Float32List.fromList(h);
    _boxBlur(avg, n, math.max(1, (0.012 * n).round()), 2);

    final geom = _CachedGeometry(
      n: n,
      h: h,
      avg: avg,
      alpha: base.alpha,
      grain: base.grain,
      tint: base.tint,
      relief: relief,
      broad: broad,
    );
    if (_geomCache.length >= _maxGeomCache) {
      _geomCache.remove(_geomCache.keys.first);
    }
    _geomCache[gKey] = geom;
    return geom;
  }

  /// Decodes `assets/wax_studio/height-fields/<shape>.png` as straight 8-bit
  /// RGBA following `Rendering.md` step 1 (`H = R/1024`, `tint = (G-128)/480`,
  /// `grain = (B-128)/130`, `coverage = A/255`).
  Future<_BaseHeightField> _loadBaseField(String shape, int targetSize) async {
    final key = '$shape|$targetSize';
    final cached = _baseFields[key];
    if (cached != null) return cached;

    final safeShape = WaxSealSnapshot.validShapes.contains(shape)
        ? shape
        : 'circle';
    final data = await rootBundle
        .load('assets/wax_studio/height-fields/$safeShape.png');
    final codec = await ui.instantiateImageCodec(
      data.buffer.asUint8List(),
      targetWidth: targetSize,
      targetHeight: targetSize,
    );
    final frame = await codec.getNextFrame();
    final image = frame.image;
    final raw = await image.toByteData(
      format: ui.ImageByteFormat.rawStraightRgba,
    );
    final n = image.width;
    image.dispose();
    codec.dispose();

    if (raw == null) {
      throw StateError('Failed to decode height-field for $safeShape');
    }

    final bytes = raw.buffer.asUint8List();
    final len = n * n;
    final baseH = Float32List(len);
    final tint = Float32List(len);
    final grain = Float32List(len);
    final alpha = Float32List(len);

    for (var i = 0; i < len; i++) {
      final p = i * 4;
      final a = bytes[p + 3];
      if (a == 0) continue;
      alpha[i] = a / 255.0;
      baseH[i] = bytes[p] / 1024.0;
      tint[i] = (bytes[p + 1] - 128.0) / 480.0;
      grain[i] = (bytes[p + 2] - 128.0) / 130.0;
    }

    final field = _BaseHeightField(
      n: n,
      baseH: baseH,
      tint: tint,
      grain: grain,
      alpha: alpha,
    );
    _baseFields[key] = field;
    return field;
  }

  /// Rasterizes the combined contour-specific border + motif/monogram/signature
  /// alpha mask into an N×N Float32List (`Rendering.md` step 2).
  Future<Float32List> _rasterizeMarksMask(
    WaxSealSnapshot snapshot,
    int n,
  ) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(
      recorder,
      Rect.fromLTWH(0, 0, n.toDouble(), n.toDouble()),
    );
    canvas.scale(n / 100.0, n / 100.0);

    WaxVectorArt.paintBorder(
      canvas,
      shapeId: snapshot.shape,
      borderName: snapshot.border,
      color: Colors.white,
    );

    final placement = WaxVectorArt.placeMotif(snapshot.shape, snapshot.motif);
    canvas.save();
    canvas.translate(
      50.0 - 25.0 * placement.size,
      50.0 - 25.0 * placement.size + 50.0 * placement.dy,
    );
    canvas.scale(0.5 * placement.size, 0.5 * placement.size);
    WaxVectorArt.paintMotif(
      canvas,
      motifId: snapshot.motif,
      color: Colors.white,
      initialsText: snapshot.initialsText,
      customSignatureStrokes: snapshot.customSignatureStrokes,
    );
    canvas.restore();

    final picture = recorder.endRecording();
    final img = await picture.toImage(n, n);
    picture.dispose();
    final raw = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
    img.dispose();

    final mask = Float32List(n * n);
    if (raw == null) return mask;
    final bytes = raw.buffer.asUint8List();
    for (var i = 0; i < mask.length; i++) {
      mask[i] = bytes[i * 4 + 3] / 255.0;
    }
    return mask;
  }

  /// Exact shading kernel ported from `reference/wax.js` `shade(mesh, d)`.
  Future<ui.Image> _shadeToImage(
    _CachedGeometry geom,
    WaxSealSnapshot snapshot,
  ) {
    final n = geom.n;
    final h = geom.h;
    final avg = geom.avg;
    final alpha = geom.alpha;
    final grain = geom.grain;
    final tint = geom.tint;
    final relief = geom.relief;
    final broad = geom.broad;

    final hex = WaxSealSnapshot.colorHexByName[snapshot.waxColorName] ??
        '#8B2519';
    final rgb0 = int.parse(hex.substring(1, 3), radix: 16).toDouble();
    final rgb1 = int.parse(hex.substring(3, 5), radix: 16).toDouble();
    final rgb2 = int.parse(hex.substring(5, 7), radix: 16).toDouble();
    final ivoryDim = rgb0 >= 209 ? 0.9 : 1.0;

    final List<double>? metal = switch (snapshot.dusting) {
      'goldLeaf' => const [227.0, 171.0, 73.0],
      'antiqueSilver' => const [187.0, 192.0, 204.0],
      'roseBronze' => const [216.0, 133.0, 93.0],
      _ => null,
    };

    const az = 3.99;
    final lx = math.cos(az) * 0.843;
    final ly = math.sin(az) * 0.843;
    const lz = 0.538;
    final invH = 1.0 / math.sqrt(lx * lx + ly * ly + (1.0 + lz) * (1.0 + lz));
    final hx = lx * invH;
    final hy = ly * invH;
    final hz = (lz + 1.0) * invH;

    final offY = (0.012 * n).round();
    final offX = (0.008 * n).round();
    final offs = offY * n + offX;
    final patinaAmount = snapshot.patinaIntensity.clamp(0.0, 1.0);
    final pixels = Uint8List(n * n * 4);
    final scaleGrad = n * 0.25;

    for (var i = n + 1; i < n * n - n - 1; i++) {
      final a = alpha[i];
      if (a <= 0.0) continue;

      final dx = (h[i - 1] - h[i + 1]) * scaleGrad;
      final dy = (h[i - n] - h[i + n]) * scaleGrad;
      final iz = 1.0 / math.sqrt(dx * dx + dy * dy + 1.0);
      final nx = dx * iz;
      final ny = dy * iz;
      final nz = iz;

      final sun = (lx * nx + ly * ny + lz * nz).clamp(0.0, 1.0);
      final gloss = (nx * hx + ny * hy + nz * hz).clamp(0.0, 1.0);
      final contact = ((avg[i] - h[i]) * 31.0).clamp(0.0, 1.0);
      final shadowIdx = (i - offs).clamp(0, n * n - 1);
      final shadow = ((h[shadowIdx] - h[i] - 0.004) * 35.0).clamp(0.0, 1.0);
      final raised = ((h[i] - avg[i]) * 21.0).clamp(0.0, 1.0);
      final ao = (1.0 - 0.57 * contact - 0.28 * shadow).clamp(0.0, 1.0);

      final polish = gloss * gloss;
      final sp = math.pow(polish, 8).toDouble();
      final sp5 = sp * sp * sp * sp * sp;
      final rimTerm = math.max(0.0, ny * 0.86 + nx * 0.18 + nz * 0.5);
      final speck = grain[i];
      final spec = (sp * 35.0 +
              sp5 * 134.0 +
              math.pow(rimTerm, 24).toDouble() * 32.0 +
              raised * 17.0) *
          (1.05 + 0.42 * speck);
      final diff = 0.344 +
          1.105 * sun +
          tint[i] +
          0.031 * speck +
          0.118 * relief[i] +
          0.14 * raised;
      final gold = metal != null
          ? ((0.62 * relief[i] + 0.4 * broad[i] - 0.32 + 0.17 * speck) * 2.45)
              .clamp(0.0, 1.0)
          : 0.0;
      final patina = (1.0 - patinaAmount * (0.29 * contact + 0.1 + 0.24 * speck))
          .clamp(0.0, 1.0);
      final shadeFactor = ao * patina;

      var r = rgb0 * diff * ivoryDim + spec;
      var g = rgb1 * diff * ivoryDim + spec * 0.823;
      var b = rgb2 * diff * ivoryDim + spec * 0.731;

      if (gold > 0 && metal != null) {
        final mLight = 0.45 + sun * 0.88 + speck * 0.2;
        final mSpec = spec * 1.5 + 20.0;
        r = r + (metal[0] * mLight + mSpec - r) * gold;
        g = g + (metal[1] * mLight + mSpec - g) * gold;
        b = b + (metal[2] * mLight + mSpec - b) * gold;
      }

      // Premultiply RGB by alpha for ui.PixelFormat.rgba8888
      final p = i * 4;
      pixels[p] = (r * shadeFactor * a).clamp(0.0, 255.0).round();
      pixels[p + 1] = (g * shadeFactor * a).clamp(0.0, 255.0).round();
      pixels[p + 2] = (b * shadeFactor * a).clamp(0.0, 255.0).round();
      pixels[p + 3] = (255.0 * a).clamp(0.0, 255.0).round();
    }

    final completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      pixels,
      n,
      n,
      ui.PixelFormat.rgba8888,
      completer.complete,
    );
    return completer.future;
  }

  static double _smooth(double a, double b, double x) {
    final t = ((x - a) / (b - a)).clamp(0.0, 1.0);
    return t * t * (3.0 - 2.0 * t);
  }

  /// Separable box blur matching `reference/wax.js` `blur(a, n, r, times)`.
  static void _boxBlur(Float32List a, int n, int r, int times) {
    if (r <= 0) return;
    final b = Float32List(a.length);
    final sz = (2 * r + 1).toDouble();
    for (var pass = 0; pass < times * 2; pass++) {
      final src = pass.isOdd ? b : a;
      final dest = pass.isOdd ? a : b;
      for (var y = 0, i = 0; y < n; y++, i += n) {
        var sum = 0.0;
        for (var x = 0; x < r && x < n; x++) {
          sum += src[i + x];
        }
        for (var x = 0; x < n; x++) {
          if (x + r < n) sum += src[i + x + r];
          if (x - r > 0) sum -= src[i + x - r - 1];
          dest[x * n + y] = sum / sz;
        }
      }
    }
  }
}

/// Reusable Wax Studio visual widget used in the Workshop, Saved Collection,
/// and sealed diary entries/letters.
///
/// Renders the optional underlay PNG at exact `Rendering.md` proportions
/// (`1.55×` for twine, `1.2245×` for silk ribbon & lavender), a subtle contact
/// shadow, and the cached height-field shaded wax seal (with a fast vector
/// fallback while decoding or when [liteMode] is enabled).
class WaxSealVisual extends StatefulWidget {
  const WaxSealVisual({
    super.key,
    required this.snapshot,
    this.size = 136,
    this.showShadow = true,
    this.showUnderlay = true,
    this.liteMode = false,
    this.rasterSize,
  });

  final WaxSealSnapshot snapshot;
  final double size;
  final bool showShadow;
  final bool showUnderlay;
  final bool liteMode;
  final int? rasterSize;

  @override
  State<WaxSealVisual> createState() => _WaxSealVisualState();
}

class _WaxSealVisualState extends State<WaxSealVisual> {
  ui.Image? _rendered;
  int _generation = 0;

  int get _targetRasterSize =>
      widget.rasterSize ?? (widget.size >= 160 ? 320 : 200);

  @override
  void initState() {
    super.initState();
    _loadRender();
  }

  @override
  void didUpdateWidget(WaxSealVisual oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.snapshot != widget.snapshot ||
        oldWidget.liteMode != widget.liteMode ||
        oldWidget.rasterSize != widget.rasterSize) {
      _loadRender();
    }
  }

  Future<void> _loadRender() async {
    if (widget.liteMode) {
      if (_rendered != null && mounted) {
        setState(() => _rendered = null);
      }
      return;
    }

    final cached = WaxStudioRenderer.instance.getCachedSeal(
      widget.snapshot,
      rasterSize: _targetRasterSize,
    );
    if (cached != null) {
      if (_rendered != cached && mounted) {
        setState(() => _rendered = cached);
      }
      return;
    }

    final gen = ++_generation;
    final img = await WaxStudioRenderer.instance.renderSeal(
      widget.snapshot,
      rasterSize: _targetRasterSize,
    );
    if (!mounted || gen != _generation) return;
    if (img != null) {
      setState(() => _rendered = img);
    }
  }

  String? _underlayAsset(String underlay) => switch (underlay) {
        'satinRibbon' => 'assets/wax_studio/underlays/satinRibbon.png',
        'pressedLavender' => 'assets/wax_studio/underlays/pressedLavender.png',
        'vintageTwine' => 'assets/wax_studio/underlays/vintageTwine.png',
        _ => null,
      };

  @override
  Widget build(BuildContext context) {
    final underlayPath =
        widget.showUnderlay ? _underlayAsset(widget.snapshot.underlay) : null;
    final underlayScale =
        widget.snapshot.underlay == 'vintageTwine' ? 1.55 : 1.2245;
    final boxSide =
        underlayPath != null ? widget.size * underlayScale : widget.size;

    return SizedBox(
      width: boxSide,
      height: boxSide,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          if (underlayPath != null)
            SizedBox(
              width: widget.size * underlayScale,
              height: widget.size * underlayScale,
              child: Image.asset(
                underlayPath,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.medium,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
          SizedBox(
            width: widget.size,
            height: widget.size,
            child: _rendered != null
                ? CustomPaint(
                    painter: _RasterSealPainter(
                      image: _rendered!,
                      showShadow: widget.showShadow,
                    ),
                  )
                : CustomPaint(
                    painter: WaxSealVectorFallbackPainter(
                      snapshot: widget.snapshot,
                      showShadow: widget.showShadow,
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _RasterSealPainter extends CustomPainter {
  const _RasterSealPainter({
    required this.image,
    required this.showShadow,
  });

  final ui.Image image;
  final bool showShadow;

  @override
  void paint(Canvas canvas, Size size) {
    final dst = Offset.zero & size;
    final src = Rect.fromLTWH(
      0,
      0,
      image.width.toDouble(),
      image.height.toDouble(),
    );

    if (showShadow) {
      final k = size.width / 200.0;
      canvas.save();
      canvas.translate(3.0 * k, 5.0 * k);
      canvas.drawImageRect(
        image,
        src,
        dst,
        Paint()
          ..colorFilter = const ColorFilter.mode(
            Color(0x96250F00),
            BlendMode.srcIn,
          )
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 5.5 * k),
      );
      canvas.restore();
    }

    canvas.drawImageRect(
      image,
      src,
      dst,
      Paint()..filterQuality = FilterQuality.high,
    );
  }

  @override
  bool shouldRepaint(_RasterSealPainter oldDelegate) =>
      oldDelegate.image != image || oldDelegate.showShadow != showShadow;
}

/// Instant low-cost vector relief fallback (used in Lite/Performance mode and
/// while the async height-field image decodes — NEVER renders system emojis).
class WaxSealVectorFallbackPainter extends CustomPainter {
  const WaxSealVectorFallbackPainter({
    required this.snapshot,
    this.showShadow = true,
  });

  final WaxSealSnapshot snapshot;
  final bool showShadow;

  Color _parseColor(String name) {
    final hex = WaxSealSnapshot.colorHexByName[name] ?? '#8B2519';
    return Color(0xFF000000 | int.parse(hex.substring(1), radix: 16));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final base = _parseColor(snapshot.waxColorName);
    final hsl = HSLColor.fromColor(base);
    final highlight =
        hsl.withLightness((hsl.lightness + 0.16).clamp(0.0, 0.95)).toColor();
    final shadow =
        hsl.withLightness((hsl.lightness - 0.14).clamp(0.04, 1.0)).toColor();
    final metalColor = switch (snapshot.dusting) {
      'goldLeaf' => const Color(0xFFE3AB49),
      'antiqueSilver' => const Color(0xFFBBC0CC),
      'roseBronze' => const Color(0xFFD8855D),
      _ => null,
    };

    canvas.save();
    canvas.scale(size.width / 100.0, size.height / 100.0);

    final outerPath = WaxVectorArt.contourPath(snapshot.shape, 1.18);
    final diePath = WaxVectorArt.contourPath(snapshot.shape, 0.96);

    if (showShadow) {
      canvas.drawShadow(outerPath, const Color(0x99200C00), 4.0, true);
    }

    canvas.drawPath(
      outerPath,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.35, -0.35),
          radius: 1.0,
          colors: [highlight, base, shadow],
          stops: const [0.0, 0.62, 1.0],
        ).createShader(const Rect.fromLTWH(0, 0, 100, 100)),
    );

    // Subtle recessed die face
    canvas.drawPath(
      diePath,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.2, -0.2),
          radius: 0.9,
          colors: [base, shadow.withValues(alpha: 0.9)],
        ).createShader(const Rect.fromLTWH(0, 0, 100, 100)),
    );

    final reliefInk = metalColor ?? highlight.withValues(alpha: 0.88);
    // Emboss shadow + highlight for border
    canvas.save();
    canvas.translate(0.7, 0.9);
    WaxVectorArt.paintBorder(
      canvas,
      shapeId: snapshot.shape,
      borderName: snapshot.border,
      color: shadow.withValues(alpha: 0.72),
    );
    canvas.restore();
    WaxVectorArt.paintBorder(
      canvas,
      shapeId: snapshot.shape,
      borderName: snapshot.border,
      color: reliefInk,
    );

    // Emboss shadow + highlight for central motif / monogram / custom signature
    final placement = WaxVectorArt.placeMotif(snapshot.shape, snapshot.motif);
    for (final pass in const [true, false]) {
      canvas.save();
      if (pass) canvas.translate(0.8, 1.0);
      canvas.translate(
        50.0 - 25.0 * placement.size,
        50.0 - 25.0 * placement.size + 50.0 * placement.dy,
      );
      canvas.scale(0.5 * placement.size, 0.5 * placement.size);
      WaxVectorArt.paintMotif(
        canvas,
        motifId: snapshot.motif,
        color: pass ? shadow.withValues(alpha: 0.78) : reliefInk,
        initialsText: snapshot.initialsText,
        customSignatureStrokes: snapshot.customSignatureStrokes,
      );
      canvas.restore();
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(WaxSealVectorFallbackPainter oldDelegate) =>
      oldDelegate.snapshot != snapshot || oldDelegate.showShadow != showShadow;
}

/// 3D Brass Die & Turned Rosewood Handle painter for the Press Seal animation
/// (ported from `reference/studio.js` `brass()`).
class WaxBrassStampPainter extends CustomPainter {
  const WaxBrassStampPainter({
    required this.shape,
    required this.air,
  });

  final String shape;
  final double air;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final r = size.width * 0.44;
    final scale = r / 100.0;

    canvas.save();
    canvas.translate(cx, cy);
    canvas.scale(scale, scale);

    final die = WaxVectorArt.contourPath(shape, 1.0);
    final edgeShader = const LinearGradient(
      colors: [
        Color(0xFF542610),
        Color(0xFFAF5A12),
        Color(0xFFFFE3A1),
        Color(0xFFB2752D),
        Color(0xFF522C0C),
        Color(0xFF87501C),
        Color(0xFFF8BD5C),
        Color(0xFF512503),
      ],
    ).createShader(const Rect.fromLTWH(-70, -70, 140, 140));

    final topShader = const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color(0xFF823E0B),
        Color(0xFFE19F45),
        Color(0xFFFFE4A0),
        Color(0xFFB67627),
        Color(0xFFFFE39C),
        Color(0xFF9D4D19),
        Color(0xFF612908),
      ],
    ).createShader(const Rect.fromLTWH(-12, 4, 127, 83));

    // Drop shadow beneath brass die
    canvas.save();
    canvas.translate(-50 + 3 + 9 * air, -50 + 3 + 21 * air);
    canvas.scale(1.0, 1.0);
    canvas.drawPath(
      die,
      Paint()
        ..color = Color.fromRGBO(35, 7, 0, (0.65 - 0.46 * air).clamp(0.1, 0.7))
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 5 + 14 * air),
    );
    canvas.restore();

    // Extruded brass cylinder wall
    canvas.save();
    canvas.translate(-50, -50);
    final edgePaint = Paint()..shader = edgeShader;
    for (var i = 0; i < 12; i++) {
      canvas.drawPath(die, edgePaint);
      canvas.translate(-0.2, -1.0);
    }
    canvas.drawPath(die, Paint()..shader = topShader);
    canvas.drawPath(
      die,
      Paint()
        ..color = const Color(0xFFE7AC55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
    canvas.restore();

    // Brass ferrule collar rings
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(0, -9), width: 68, height: 62),
      Paint()..color = const Color(0x91371702),
    );
    const collarRadii = [34.0, 29.0, 27.0, 29.0];
    for (var i = 0; i < collarRadii.length; i++) {
      final cr = collarRadii[i];
      final py = -15.0 - i * 5.0;
      canvas.drawOval(
        Rect.fromCenter(center: Offset(-4, py), width: cr * 2, height: cr * 1.76),
        Paint()..shader = edgeShader,
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(-4, py - 2),
          width: (cr - 1) * 2,
          height: (cr - 1) * 1.70,
        ),
        Paint()..shader = topShader,
      );
    }

    // Turned rosewood handle
    final woodPath = WaxVectorArt.parsePath(
      'M-25 -21Q-21 -36 -35 -56Q-49 -75 -36 -93Q-9 -118 21 -97Q42 -77 25 -53Q13 -38 15 -21Q-4 -2 -25 -21Z',
    );
    canvas.drawPath(
      woodPath,
      Paint()
        ..shader = const LinearGradient(
          colors: [
            Color(0xFF250F07),
            Color(0xFF5A2A18),
            Color(0xFFBB6C39),
            Color(0xFF703819),
            Color(0xFF4D2010),
            Color(0xFF290E06),
            Color(0xFF120906),
            Color(0xFF3F2011),
          ],
        ).createShader(const Rect.fromLTWH(-42, -118, 75, 118)),
    );

    canvas.drawOval(
      Rect.fromCenter(center: const Offset(-6, -77), width: 76, height: 68),
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.45, -0.4),
          radius: 1.0,
          colors: [
            Color(0xFFFFDCB0),
            Color(0xFFBB6C37),
            Color(0xFF75371E),
            Color(0xFF492311),
            Color(0xFF2C1007),
            Color(0xFF170702),
          ],
        ).createShader(
          Rect.fromCenter(center: const Offset(-6, -77), width: 76, height: 68),
        ),
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(-22, -93), width: 14, height: 7.4),
      Paint()..color = const Color(0x9AFFF2C3),
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(WaxBrassStampPainter oldDelegate) =>
      oldDelegate.shape != shape || (oldDelegate.air - air).abs() > 0.002;
}

/// Crisp vector thumbnail painters for the Wax Studio tabs (ZERO emojis).
class WaxShapeThumbPainter extends CustomPainter {
  const WaxShapeThumbPainter({required this.shapeId, required this.color});
  final String shapeId;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100.0, size.height / 100.0);
    final p = WaxVectorArt.contourPath(shapeId, 1.0);
    canvas.drawPath(p, Paint()..color = color.withValues(alpha: 0.14));
    canvas.drawPath(
      p,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.8
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(WaxShapeThumbPainter old) =>
      old.shapeId != shapeId || old.color != color;
}

class WaxBorderThumbPainter extends CustomPainter {
  const WaxBorderThumbPainter({required this.borderName, required this.color});
  final String borderName;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100.0, size.height / 100.0);
    canvas.translate(50, 50);
    canvas.scale(1.24, 1.24);
    canvas.translate(-50, -50);
    WaxVectorArt.paintBorder(
      canvas,
      shapeId: 'circle',
      borderName: borderName,
      color: color,
      extraStroke: 0.45,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(WaxBorderThumbPainter old) =>
      old.borderName != borderName || old.color != color;
}

class WaxMotifThumbPainter extends CustomPainter {
  const WaxMotifThumbPainter({
    required this.motifId,
    required this.color,
    this.initialsText = 'DD',
    this.customSignatureStrokes = const [],
  });

  final String motifId;
  final Color color;
  final String initialsText;
  final List<List<List<double>>> customSignatureStrokes;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100.0, size.height / 100.0);
    WaxVectorArt.paintMotif(
      canvas,
      motifId: motifId,
      color: color,
      initialsText: initialsText,
      customSignatureStrokes: customSignatureStrokes,
      strokeScale: 1.08,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(WaxMotifThumbPainter old) =>
      old.motifId != motifId ||
      old.color != color ||
      old.initialsText != initialsText ||
      old.customSignatureStrokes != customSignatureStrokes;
}
