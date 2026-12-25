import 'dart:convert';

import 'package:flutter/foundation.dart';

/// A single saved handwritten signature created on the Wax Studio signature pad.
///
/// Strokes are stored in normalized `[0.0 .. 1.0]` coordinates so they scale
/// cleanly onto any seal die contour without touching the engraved border.
@immutable
class SavedCustomSignature {
  const SavedCustomSignature({
    required this.id,
    required this.name,
    required this.strokes,
    required this.createdAt,
  });

  final String id;
  final String name;

  /// List of strokes; each stroke is a list of `[x, y]` points in `0..1`.
  final List<List<List<double>>> strokes;
  final DateTime createdAt;

  bool get isEmpty => strokes.every((s) => s.length < 2);

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'strokes': strokes,
        'createdAt': createdAt.toIso8601String(),
      };

  static List<List<List<double>>> parseStrokes(Object? raw) {
    if (raw is! List) return const [];
    final out = <List<List<double>>>[];
    for (final stroke in raw) {
      if (stroke is! List) continue;
      final pts = <List<double>>[];
      for (final pt in stroke) {
        if (pt is List && pt.length >= 2) {
          final x = (pt[0] as num?)?.toDouble();
          final y = (pt[1] as num?)?.toDouble();
          if (x != null && y != null && x.isFinite && y.isFinite) {
            pts.add(<double>[x.clamp(0.0, 1.0), y.clamp(0.0, 1.0)]);
          }
        }
      }
      if (pts.isNotEmpty) out.add(List<List<double>>.unmodifiable(pts));
    }
    return List<List<List<double>>>.unmodifiable(out);
  }

  factory SavedCustomSignature.fromJson(Map<String, dynamic> json) {
    return SavedCustomSignature(
      id: (json['id'] as String?) ?? '',
      name: (json['name'] as String?) ?? 'My Sign',
      strokes: parseStrokes(json['strokes']),
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}

/// Presentation-independent, immutable snapshot of a forged wax seal design.
///
/// Stored verbatim inside every newly stamped entry or letter so later edits to
/// the user's default Wax Studio design never alter historical sealed records.
/// Preserves the exact JSON field names of `seal-designs.json` and `SealDesign`.
@immutable
class WaxSealSnapshot {
  const WaxSealSnapshot({
    this.shape = 'circle',
    this.motif = 'quillInk',
    this.border = 'ropeTwist',
    this.waxColorName = 'Crimson',
    this.initialsText = 'DD',
    this.dusting = 'none',
    this.underlay = 'none',
    this.patinaIntensity = 0.0,
    this.customSignatureStrokes = const [],
    this.customSignatureId,
    this.rendererVersion = currentRendererVersion,
    this.pourSeed = defaultPourSeed,
  });

  static const int currentRendererVersion = 1;
  static const int defaultPourSeed = 743;

  static const WaxSealSnapshot defaultDesign = WaxSealSnapshot();

  static const Map<String, String> colorHexByName = <String, String>{
    'Crimson': '#8B2519',
    'Forest Green': '#2D5A1E',
    'Royal Purple': '#5A1E6E',
    'Midnight Blue': '#1E3A6E',
    'Antique Gold': '#8B7328',
    'Obsidian Black': '#2A2A2A',
    'Copper Rose': '#A45A49',
    'Emerald Jade': '#14532D',
    'Pearl Ivory': '#D6CFC2',
  };

  static const List<String> validShapes = <String>[
    'circle',
    'oval',
    'shield',
    'octagon',
    'heart',
  ];

  static const List<String> validBorders = <String>[
    'ropeTwist',
    'laurelWreath',
    'greekKey',
    'plainBead',
    'doubleRing',
  ];

  static const List<String> validDustings = <String>[
    'none',
    'goldLeaf',
    'antiqueSilver',
    'roseBronze',
  ];

  static const List<String> validUnderlays = <String>[
    'none',
    'satinRibbon',
    'pressedLavender',
    'vintageTwine',
  ];

  static const List<String> validMotifs = <String>[
    'quillInk',
    'initials',
    'customSignature',
    'botanicalBranch',
    'crescentStar',
    'royalCrown',
    'compass',
    'laurelWreath',
    'geometricPattern',
    'roseBlossom',
    'skeletonKey',
    'wiseOwl',
    'monarchButterfly',
    'treeOfLife',
    'zodiacAries',
    'zodiacTaurus',
    'zodiacGemini',
    'zodiacCancer',
  ];

  final String shape;
  final String motif;
  final String border;
  final String waxColorName;
  final String initialsText;
  final String dusting;
  final String underlay;
  final double patinaIntensity;
  final List<List<List<double>>> customSignatureStrokes;
  final String? customSignatureId;
  final int rendererVersion;
  final int pourSeed;

  bool get hasCustomSignature =>
      customSignatureStrokes.any((stroke) => stroke.length >= 2);

  /// Normalizes any legacy or case-variant wax color name to canonical form.
  static String normalizeWaxColorName(String? raw) {
    final trimmed = (raw ?? '').trim();
    if (trimmed.isEmpty) return 'Crimson';
    for (final name in colorHexByName.keys) {
      if (name.toLowerCase() == trimmed.toLowerCase()) return name;
    }
    final compact = trimmed.toLowerCase().replaceAll(RegExp(r'[\s_-]+'), '');
    return switch (compact) {
      'crimson' || 'red' => 'Crimson',
      'forestgreen' || 'forest' || 'green' => 'Forest Green',
      'royalpurple' || 'purple' => 'Royal Purple',
      'midnightblue' || 'midnight' || 'blue' => 'Midnight Blue',
      'antiquegold' || 'gold' => 'Antique Gold',
      'obsidianblack' || 'obsidian' || 'onyx' || 'black' => 'Obsidian Black',
      'copperrose' || 'rose' || 'copper' => 'Copper Rose',
      'emeraldjade' || 'jade' || 'emerald' => 'Emerald Jade',
      'pearlivory' || 'pearlwhite' || 'ivory' || 'white' => 'Pearl Ivory',
      _ => 'Crimson',
    };
  }

  static String _normalizeEnum(
    String? raw,
    List<String> valid,
    String fallback,
  ) {
    final v = (raw ?? '').trim();
    if (valid.contains(v)) return v;
    for (final item in valid) {
      if (item.toLowerCase() == v.toLowerCase()) return item;
    }
    return fallback;
  }

  /// Legacy fallback constructor for older stamped records that stored only
  /// `motif`, `waxColor`, and `initials`.
  factory WaxSealSnapshot.fromLegacy({
    required String motif,
    required String waxColor,
    required String initials,
  }) {
    return WaxSealSnapshot(
      shape: 'circle',
      motif: _normalizeEnum(motif, validMotifs, 'quillInk'),
      border: 'ropeTwist',
      waxColorName: normalizeWaxColorName(waxColor),
      initialsText: initials.trim().isEmpty ? 'DD' : initials.trim(),
      dusting: 'none',
      underlay: 'none',
      patinaIntensity: 0.0,
      rendererVersion: currentRendererVersion,
      pourSeed: defaultPourSeed,
    );
  }

  factory WaxSealSnapshot.fromJson(Map<String, dynamic> json) {
    final rawColor =
        (json['waxColorName'] as String?) ?? (json['waxColor'] as String?);
    final rawInitials =
        (json['initialsText'] as String?) ?? (json['initials'] as String?);
    final patina = ((json['patinaIntensity'] as num?)?.toDouble() ?? 0.0)
        .clamp(0.0, 1.0);
    return WaxSealSnapshot(
      shape: _normalizeEnum(json['shape'] as String?, validShapes, 'circle'),
      motif: _normalizeEnum(json['motif'] as String?, validMotifs, 'quillInk'),
      border:
          _normalizeEnum(json['border'] as String?, validBorders, 'ropeTwist'),
      waxColorName: normalizeWaxColorName(rawColor),
      initialsText:
          (rawInitials == null || rawInitials.trim().isEmpty)
              ? 'DD'
              : rawInitials.trim(),
      dusting:
          _normalizeEnum(json['dusting'] as String?, validDustings, 'none'),
      underlay:
          _normalizeEnum(json['underlay'] as String?, validUnderlays, 'none'),
      patinaIntensity: patina,
      customSignatureStrokes: SavedCustomSignature.parseStrokes(
        json['customSignatureStrokes'],
      ),
      customSignatureId: json['customSignatureId'] as String?,
      rendererVersion: (json['rendererVersion'] as num?)?.toInt() ??
          currentRendererVersion,
      pourSeed: (json['pourSeed'] as num?)?.toInt() ?? defaultPourSeed,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'shape': shape,
        'motif': motif,
        'border': border,
        'waxColorName': waxColorName,
        'initialsText': initialsText,
        'dusting': dusting,
        'underlay': underlay,
        'patinaIntensity': patinaIntensity,
        if (customSignatureStrokes.isNotEmpty)
          'customSignatureStrokes': customSignatureStrokes,
        if (customSignatureId != null && customSignatureId!.isNotEmpty)
          'customSignatureId': customSignatureId,
        'rendererVersion': rendererVersion,
        'pourSeed': pourSeed,
      };

  WaxSealSnapshot copyWith({
    String? shape,
    String? motif,
    String? border,
    String? waxColorName,
    String? initialsText,
    String? dusting,
    String? underlay,
    double? patinaIntensity,
    List<List<List<double>>>? customSignatureStrokes,
    String? customSignatureId,
    bool clearCustomSignatureId = false,
    int? rendererVersion,
    int? pourSeed,
  }) {
    return WaxSealSnapshot(
      shape: shape ?? this.shape,
      motif: motif ?? this.motif,
      border: border ?? this.border,
      waxColorName: waxColorName ?? this.waxColorName,
      initialsText: initialsText ?? this.initialsText,
      dusting: dusting ?? this.dusting,
      underlay: underlay ?? this.underlay,
      patinaIntensity: patinaIntensity ?? this.patinaIntensity,
      customSignatureStrokes:
          customSignatureStrokes ?? this.customSignatureStrokes,
      customSignatureId: clearCustomSignatureId
          ? null
          : (customSignatureId ?? this.customSignatureId),
      rendererVersion: rendererVersion ?? this.rendererVersion,
      pourSeed: pourSeed ?? this.pourSeed,
    );
  }

  /// Key for height-field geometry caching (invariant across wax color/finish).
  String geometryCacheKey(int rasterSize) {
    final sigKey = motif == 'customSignature'
        ? jsonEncode(customSignatureStrokes)
        : '';
    final initKey = motif == 'initials' ? initialsText : '';
    return 'v$rendererVersion|s$pourSeed|$rasterSize|$shape|$border|$motif|$initKey|${sigKey.hashCode}';
  }

  /// Full render cache key for the shaded wax seal raster.
  String renderCacheKey(int rasterSize) {
    final patinaKey = (patinaIntensity * 100).round();
    return '${geometryCacheKey(rasterSize)}|$waxColorName|$dusting|$patinaKey';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! WaxSealSnapshot) return false;
    return shape == other.shape &&
        motif == other.motif &&
        border == other.border &&
        waxColorName == other.waxColorName &&
        initialsText == other.initialsText &&
        dusting == other.dusting &&
        underlay == other.underlay &&
        (patinaIntensity - other.patinaIntensity).abs() < 0.0001 &&
        customSignatureId == other.customSignatureId &&
        rendererVersion == other.rendererVersion &&
        pourSeed == other.pourSeed &&
        jsonEncode(customSignatureStrokes) ==
            jsonEncode(other.customSignatureStrokes);
  }

  @override
  int get hashCode => Object.hash(
        shape,
        motif,
        border,
        waxColorName,
        initialsText,
        dusting,
        underlay,
        (patinaIntensity * 1000).round(),
        customSignatureId,
        rendererVersion,
        pourSeed,
        jsonEncode(customSignatureStrokes),
      );
}
