import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart';

/// Segment definition from `assets/gratitude_jar/timeline.json`.
class GratitudeJarSegment {
  const GratitudeJarSegment({
    required this.id,
    required this.startMs,
    required this.endMs,
  });

  final String id;
  final double startMs;
  final double endMs;

  factory GratitudeJarSegment.fromJson(Map<String, dynamic> json) {
    return GratitudeJarSegment(
      id: json['id'] as String,
      startMs: (json['start'] as num).toDouble(),
      endMs: (json['end'] as num).toDouble(),
    );
  }
}

/// World metrics from `assets/gratitude_jar/timeline.json`.
class GratitudeJarWorld {
  const GratitudeJarWorld({
    required this.stageWidth,
    required this.stageHeight,
    required this.jarScale,
    required this.jarAnchorX,
    required this.jarAnchorY,
    required this.scrollWidth,
    required this.lipY,
    required this.bodyFloorY,
  });

  static const GratitudeJarWorld defaults = GratitudeJarWorld(
    stageWidth: 450.0,
    stageHeight: 800.0,
    jarScale: 0.63,
    jarAnchorX: 225.0,
    jarAnchorY: 366.0,
    scrollWidth: 204.0,
    lipY: 81.0,
    bodyFloorY: 494.0,
  );

  final double stageWidth;
  final double stageHeight;
  final double jarScale;
  final double jarAnchorX;
  final double jarAnchorY;
  final double scrollWidth;
  final double lipY;
  final double bodyFloorY;

  factory GratitudeJarWorld.fromJson(Map<String, dynamic> json) {
    final preview = json['preview'] as List<dynamic>;
    final anchor = json['jarAnchor'] as List<dynamic>;
    return GratitudeJarWorld(
      stageWidth: (preview[0] as num).toDouble(),
      stageHeight: (preview[1] as num).toDouble(),
      jarScale: (json['jarScale'] as num).toDouble(),
      jarAnchorX: (anchor[0] as num).toDouble(),
      jarAnchorY: (anchor[1] as num).toDouble(),
      scrollWidth: (json['scrollWidth'] as num).toDouble(),
      lipY: (json['lipY'] as num).toDouble(),
      bodyFloorY: (json['bodyFloorY'] as num).toDouble(),
    );
  }
}

/// Timeline metadata from `assets/gratitude_jar/timeline.json`.
class GratitudeJarTimeline {
  const GratitudeJarTimeline({
    required this.durationMs,
    required this.segments,
    required this.cues,
    required this.world,
  });

  static const String assetPath = 'assets/gratitude_jar/timeline.json';

  /// Approved forward sequence duration in milliseconds (5,500 ms).
  static const int totalDurationMs = 5500;

  /// Approved reverse retrieval playback rate from `Jar-Preview.html` (`1.42x`).
  static const double reversePlaybackRate = 1.42;

  /// Reverse retrieval duration (`5500 / 1.42 ≈ 3873 ms`).
  static const int reverseDurationMs = 3873;

  final double durationMs;
  final Map<String, GratitudeJarSegment> segments;
  final Map<String, double> cues;
  final GratitudeJarWorld world;

  factory GratitudeJarTimeline.fromJson(Map<String, dynamic> json) {
    final segList = (json['segments'] as List<dynamic>)
        .whereType<Map<String, dynamic>>()
        .map(GratitudeJarSegment.fromJson);
    final segMap = {for (final seg in segList) seg.id: seg};
    final cueRaw = json['cues'] as Map<String, dynamic>? ?? const {};
    final cueMap = {
      for (final entry in cueRaw.entries)
        entry.key: (entry.value as num).toDouble(),
    };
    return GratitudeJarTimeline(
      durationMs: (json['duration'] as num).toDouble(),
      segments: segMap,
      cues: cueMap,
      world: GratitudeJarWorld.fromJson(
        json['world'] as Map<String, dynamic>,
      ),
    );
  }

  double segmentProgress(String id, double ms) {
    final seg = segments[id];
    if (seg == null) return 0.0;
    return GratitudeJarMotionMath.smoothRange(ms, seg.startMs, seg.endMs);
  }

  static Future<GratitudeJarTimeline> load({AssetBundle? bundle}) async {
    final b = bundle ?? rootBundle;
    final raw = await b.loadString(assetPath);
    return GratitudeJarTimeline.fromJson(
      jsonDecode(raw) as Map<String, dynamic>,
    );
  }
}

/// Sampled kinematic state at a continuous timestamp in `[0, 5500]` ms.
class GratitudeJarMotionFrame {
  const GratitudeJarMotionFrame({
    required this.ms,
    required this.lift,
    required this.roll,
    required this.pageY,
    required this.pageAngle,
    required this.pageScale,
    required this.pageVisibleHeight,
    required this.rollRadius,
    required this.scrollX,
    required this.scrollY,
    required this.scrollWidth,
    required this.scrollAngle,
    required this.tie,
    required this.tailLag,
    required this.jarScale,
    required this.jarY,
    required this.jiggle,
    required this.wingFold,
    required this.capTwist,
    required this.capAway,
    required this.capX,
    required this.capY,
    required this.capAngle,
    required this.capScaleX,
    required this.glow,
    required this.confirmation,
    required this.emptyOffset,
  });

  final double ms;
  final double lift;
  final double roll;
  final double pageY;
  final double pageAngle;
  final double pageScale;
  final double pageVisibleHeight;
  final double rollRadius;
  final double scrollX;
  final double scrollY;
  final double scrollWidth;
  final double scrollAngle;
  final double tie;
  final double tailLag;
  final double jarScale;
  final double jarY;
  final double jiggle;
  final double wingFold;
  final double capTwist;
  final double capAway;
  final double capX;
  final double capY;
  final double capAngle;
  final double capScaleX;
  final double glow;
  final double confirmation;
  final double emptyOffset;
}

/// Exact analytical helpers ported directly from `reference/Motion-Reference.txt`.
class GratitudeJarMotionMath {
  const GratitudeJarMotionMath._();

  static double clamp01(double x) {
    if (x <= 0.0) return 0.0;
    if (x >= 1.0) return 1.0;
    return x;
  }

  static double ease(double x) => x * x * (3.0 - 2.0 * x);

  static double smoothRange(double x, double a, double b) {
    if (b == a) return x >= b ? 1.0 : 0.0;
    return ease(clamp01((x - a) / (b - a)));
  }

  static double lerp(double a, double b, double k) => a + (b - a) * k;

  /// Exact `position(t)` from `Motion-Reference.txt` lines 139-147 for high
  /// impact precision around `3,960 ms` and sub-frame bounce fidelity.
  static ({
    double x,
    double y,
    double width,
    double angle,
    double tie,
    double tailLag,
  }) scrollPosition(
    double t, {
    GratitudeJarWorld world = GratitudeJarWorld.defaults,
  }) {
    final n = smoothRange(t, 3100.0, 3550.0);
    final f = clamp01((t - 3550.0) / 410.0);
    final hit = f * f;
    final fly = smoothRange(t, 2000.0, 3200.0);
    final settle = clamp01((t - 3960.0) / 240.0);
    final bounce = math.sin(settle * math.pi * 1.8) * (1.0 - settle);

    final y = lerp(236.0, 211.0, fly) + 86.0 * n + 291.0 * hit - 12.0 * bounce;
    final x = 225.0 +
        21.0 * math.sin(math.pi * fly) -
        3.0 * n -
        11.0 * math.sin(math.pi * hit) +
        2.0 * hit;
    final rot = -0.13 * fly +
        (1.38 + 0.13) * n -
        0.14 * hit -
        0.92 * smoothRange(hit, 0.55, 1.0) -
        0.5 * ease(settle) +
        0.07 * bounce;
    final width = lerp(246.0, world.scrollWidth * world.jarScale, fly);
    final tie = smoothRange(t, 1150.0, 2000.0);
    final tailLag = 0.27 *
        math.sin(t / 80.0) *
        math.sin(math.pi * clamp01((t - 3100.0) / 1100.0));

    return (
      x: x,
      y: y,
      width: width,
      angle: rot,
      tie: tie,
      tailLag: tailLag,
    );
  }

  /// Exact impulse-train jiggle at `2160`, `3960`, and `4550 ms`.
  static double jiggle(double t) {
    double pulse(double time) {
      final a = math.max(0.0, t - time) / 1000.0;
      return math.sin(22.0 * a) * math.exp(-4.5 * a);
    }

    return pulse(2160.0) + 0.6 * pulse(3960.0) + 0.85 * pulse(4550.0);
  }

  /// Exact local interior scroll coordinates when `t >= 3550 ms`.
  static ({double x, double y, double width}) toLocalScroll(
    GratitudeJarMotionFrame frame, {
    required bool isEmptyJar,
    double stackYAdjust = 0.0,
    GratitudeJarWorld world = GratitudeJarWorld.defaults,
  }) {
    final extraY = isEmptyJar ? frame.emptyOffset : stackYAdjust;
    return (
      x: 268.0 + (frame.scrollX - world.jarAnchorX) / world.jarScale,
      y: 22.0 + (frame.scrollY - world.jarAnchorY) / world.jarScale + extraY,
      width: frame.scrollWidth / world.jarScale,
    );
  }

  /// Analytical fallback frame when `motion-60.json` has not finished loading.
  static GratitudeJarMotionFrame analyticalFrame(
    double rawMs, {
    GratitudeJarWorld world = GratitudeJarWorld.defaults,
  }) {
    final t = rawMs.clamp(0.0, GratitudeJarTimeline.totalDurationMs.toDouble());
    final lift = smoothRange(t, 0.0, 250.0);
    final roll = smoothRange(t, 250.0, 1150.0);
    final pageY = 243.0 - 10.0 * lift + 3.0 * roll;
    final pageAngle = -0.025 * lift * (1.0 - roll);
    final pageScale = lerp(1.0, 0.72, roll);
    final pageVisibleHeight = 204.0 * (1.0 - roll);
    final rollRadius = 35.408 * math.sqrt(roll);

    final pos = scrollPosition(t, world: world);
    final prep = smoothRange(t, 2000.0, 2350.0);
    final zoomDone = smoothRange(t, 4750.0, 5500.0);
    final jarScale = world.jarScale + 0.10 * zoomDone;
    final jarY =
        world.jarAnchorY - 5.0 * math.sin(math.pi * prep) - 139.0 * zoomDone;
    final jig = jiggle(t);
    final wingFold = 0.13 * math.sin(math.pi * prep);

    final capTwist =
        smoothRange(t, 2350.0, 2700.0) - smoothRange(t, 4540.0, 4900.0);
    final capAway =
        smoothRange(t, 2660.0, 3100.0) - smoothRange(t, 4200.0, 4580.0);
    final capFloat = math.sin(capAway * math.pi);
    final capX = 268.0 - 235.0 * capAway;
    final capY = 80.0 - 16.0 * capTwist - 53.0 * capAway - 55.0 * capFloat;
    final capAngle = -0.30 * capAway;
    final capScaleX = 1.0 - 0.11 * capAway;

    final confirmation = smoothRange(t, 4900.0, 5500.0);
    final glow = math.sin(math.pi * confirmation);
    final emptyOffset = 62.0 * smoothRange(t, 3820.0, 3960.0);

    return GratitudeJarMotionFrame(
      ms: t,
      lift: lift,
      roll: roll,
      pageY: pageY,
      pageAngle: pageAngle,
      pageScale: pageScale,
      pageVisibleHeight: pageVisibleHeight,
      rollRadius: rollRadius,
      scrollX: pos.x,
      scrollY: pos.y,
      scrollWidth: pos.width,
      scrollAngle: pos.angle,
      tie: pos.tie,
      tailLag: pos.tailLag,
      jarScale: jarScale,
      jarY: jarY,
      jiggle: jig,
      wingFold: wingFold,
      capTwist: capTwist,
      capAway: capAway,
      capX: capX,
      capY: capY,
      capAngle: capAngle,
      capScaleX: capScaleX,
      glow: glow,
      confirmation: confirmation,
      emptyOffset: emptyOffset,
    );
  }
}

/// Measured 60 fps motion table parsed from `assets/gratitude_jar/motion-60.json`
/// (331 samples including both endpoints `0 ms` and `5500 ms`).
class GratitudeJarMotionTable {
  GratitudeJarMotionTable({
    required this.fps,
    required this.durationMs,
    required this.columns,
    required this.frames,
    this.world = GratitudeJarWorld.defaults,
  }) : _colIndex = {
          for (var i = 0; i < columns.length; i++) columns[i]: i,
        };

  static const String assetPath = 'assets/gratitude_jar/motion-60.json';

  final double fps;
  final double durationMs;
  final List<String> columns;
  final List<List<double>> frames;
  final GratitudeJarWorld world;
  final Map<String, int> _colIndex;

  int get sampleCount => frames.length;

  factory GratitudeJarMotionTable.fromJson(
    Map<String, dynamic> json, {
    GratitudeJarWorld world = GratitudeJarWorld.defaults,
  }) {
    final cols = (json['columns'] as List<dynamic>)
        .map((e) => e.toString())
        .toList(growable: false);
    final rawFrames = json['frames'] as List<dynamic>;
    final parsed = <List<double>>[];
    for (final row in rawFrames) {
      final list = row as List<dynamic>;
      parsed.add(
        List<double>.generate(
          list.length,
          (i) => (list[i] as num).toDouble(),
          growable: false,
        ),
      );
    }
    return GratitudeJarMotionTable(
      fps: (json['fps'] as num).toDouble(),
      durationMs: (json['durationMs'] as num).toDouble(),
      columns: cols,
      frames: parsed,
      world: world,
    );
  }

  static Future<GratitudeJarMotionTable> load({
    AssetBundle? bundle,
    GratitudeJarWorld world = GratitudeJarWorld.defaults,
  }) async {
    final b = bundle ?? rootBundle;
    final raw = await b.loadString(assetPath);
    return GratitudeJarMotionTable.fromJson(
      jsonDecode(raw) as Map<String, dynamic>,
      world: world,
    );
  }

  int _idx(String name) {
    final i = _colIndex[name];
    if (i == null) {
      throw StateError('Missing motion-60.json column "$name"');
    }
    return i;
  }

  /// Samples the motion table at continuous elapsed time [rawMs] using linear
  /// interpolation between neighboring rows (clamped at `[0, durationMs]`, no
  /// extra easing curve). When [exactScrollPosition] is true (default), uses
  /// analytical `position(t)` from the reference for razor-sharp impact at
  /// `3,960 ms` and bounce fidelity.
  GratitudeJarMotionFrame sample(
    double rawMs, {
    bool exactScrollPosition = true,
  }) {
    if (frames.isEmpty) {
      return GratitudeJarMotionMath.analyticalFrame(rawMs, world: world);
    }
    final t = rawMs.clamp(0.0, durationMs);
    final msCol = _idx('ms');

    int lo = 0;
    int hi = frames.length - 1;
    if (t <= frames.first[msCol]) {
      hi = 0;
    } else if (t >= frames.last[msCol]) {
      lo = hi;
    } else {
      // Binary search for bracketing rows.
      while (lo + 1 < hi) {
        final mid = (lo + hi) >> 1;
        if (frames[mid][msCol] <= t) {
          lo = mid;
        } else {
          hi = mid;
        }
      }
    }

    final rowA = frames[lo];
    final rowB = frames[hi];
    final span = rowB[msCol] - rowA[msCol];
    final frac = span > 0.0 ? ((t - rowA[msCol]) / span).clamp(0.0, 1.0) : 0.0;

    double val(String col) {
      final i = _idx(col);
      return rowA[i] + (rowB[i] - rowA[i]) * frac;
    }

    final pos = exactScrollPosition
        ? GratitudeJarMotionMath.scrollPosition(t, world: world)
        : null;

    return GratitudeJarMotionFrame(
      ms: t,
      lift: val('lift'),
      roll: val('roll'),
      pageY: val('pageY'),
      pageAngle: val('pageAngle'),
      pageScale: val('pageScale'),
      pageVisibleHeight: val('pageVisibleHeight'),
      rollRadius: val('rollRadius'),
      scrollX: pos?.x ?? val('scrollX'),
      scrollY: pos?.y ?? val('scrollY'),
      scrollWidth: pos?.width ?? val('scrollWidth'),
      scrollAngle: pos?.angle ?? val('scrollAngle'),
      tie: pos?.tie ?? val('tie'),
      tailLag: pos?.tailLag ?? val('tailLag'),
      jarScale: val('jarScale'),
      jarY: val('jarY'),
      jiggle: val('jiggle'),
      wingFold: val('wingFold'),
      capTwist: val('capTwist'),
      capAway: val('capAway'),
      capX: val('capX'),
      capY: val('capY'),
      capAngle: val('capAngle'),
      capScaleX: val('capScaleX'),
      glow: val('glow'),
      confirmation: val('confirmation'),
      emptyOffset: exactScrollPosition
          ? 62.0 * GratitudeJarMotionMath.smoothRange(t, 3820.0, 3960.0)
          : val('emptyOffset'),
    );
  }
}
