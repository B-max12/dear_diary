import 'package:flutter/material.dart';

/// Paper presets (spec §18) + Auto (follows system theme).
enum PaperChoice { auto, classic, oldNotebook, cream, white, darkPaper, custom }

/// Writing ink presets (spec §19). Default = darkBrown (vintage ink).
enum InkChoice { black, darkBrown, blue, red, green, custom }

/// Editor text size — rescales the ruling grid with it.
enum NotebookFontSize { s, m, l }

/// Writing font family choices (StoryPad-inspired typography options).
enum NotebookFontFamily {
  serif('Classic Serif', 'serif'),
  sans('Clean Sans', null),
  mono('Typewriter', 'monospace');

  const NotebookFontFamily(this.label, this.fontFamilyName);
  final String label;
  final String? fontFamilyName;
}

/// Decorative vintage margin and border frame styles.
enum VintageMarginStyle {
  none('Clean Page', 'Plain unbordered writing surface', EdgeInsets.zero),
  parchmentScroll(
    'Scroll Parchment',
    'Antique parchment with rolled top & bottom banners',
    EdgeInsets.symmetric(horizontal: 20, vertical: 24),
  ),
  victorianFiligree(
    'Victorian Filigree',
    'Baroque ornate corner flourishes and double frame',
    EdgeInsets.symmetric(horizontal: 18, vertical: 18),
  ),
  doubleInset(
    'Double Inset',
    'Classic double hairline frame with corner accents',
    EdgeInsets.symmetric(horizontal: 16, vertical: 16),
  ),
  royalFlourish(
    'Royal Flourish',
    'Curved ornamental corner brackets and fine borders',
    EdgeInsets.symmetric(horizontal: 18, vertical: 18),
  ),
  botanicalVine(
    'Botanical Vine',
    'Vintage leaf and delicate vine corner framing',
    EdgeInsets.symmetric(horizontal: 18, vertical: 18),
  );

  const VintageMarginStyle(this.label, this.description, this.insets);
  final String label;
  final String description;
  final EdgeInsets insets;
}

/// StoryPad illustrated & textured page backgrounds extracted from StoryPad.
enum VintagePaperTemplate {
  none('Solid Paper', null),
  spGardenBotanical('Vintage Botanical', 'assets/papers/sp_garden_botanical.jpg'),
  spGardenDaisy('White Daisy Beige', 'assets/papers/sp_garden_daisy.jpg'),
  spGardenBoho('Boho Botanical', 'assets/papers/sp_garden_boho.jpg'),
  spGardenPastel('Pastel Floral', 'assets/papers/sp_garden_pastel.jpg'),
  spGardenWatercolor('Watercolor Floral', 'assets/papers/sp_garden_watercolor.jpg'),
  spGardenEarth('Soft Earth Leaves', 'assets/papers/sp_garden_earth.jpg'),
  spGardenMixedDaisy('Mixed Daisy Meadow', 'assets/papers/sp_garden_mixed_daisy.jpg'),
  spDailyAutumn('Watercolor Autumn', 'assets/papers/sp_dailylife_autumn.jpg'),
  spDailyEarth('Warm Earth Tones', 'assets/papers/sp_dailylife_earth.jpg'),
  spDailyTravel('Travel Journal', 'assets/papers/sp_dailylife_travel.jpg'),
  spCutePuppyPaper('Torn Paper Puppy', 'assets/papers/sp_cute_puppy_paper.jpg'),
  spCuteBear('Cozy Bear Sketch', 'assets/papers/sp_cute_bear.jpg'),
  spCuteCatBalloon('Cat & Balloons', 'assets/papers/sp_cute_cat_balloon.jpg'),
  spSceneryRiver('Mountain River', 'assets/papers/sp_scenery_mountain_river.jpg'),
  spScenerySunset('Sunset Hills', 'assets/papers/sp_scenery_sunset_hills.jpg');

  const VintagePaperTemplate(this.label, this.assetOrUrl);
  final String label;
  final String? assetOrUrl;

  bool get isNetwork =>
      assetOrUrl != null && assetOrUrl!.startsWith('http');
}

/// Per-device notebook appearance settings.
class NotebookSettings {
  const NotebookSettings({
    this.paper = PaperChoice.auto,
    this.ink = InkChoice.darkBrown,
    this.size = NotebookFontSize.m,
    this.fontFamily = NotebookFontFamily.serif,
    this.customPaperHex = '#F7F1E5',
    this.customInkHex = '#3A2E2A',
    this.marginStyle = VintageMarginStyle.none,
    this.paperTemplate = VintagePaperTemplate.none,
  });

  final PaperChoice paper;
  final InkChoice ink;
  final NotebookFontSize size;
  final NotebookFontFamily fontFamily;
  final String customPaperHex;
  final String customInkHex;
  final VintageMarginStyle marginStyle;
  final VintagePaperTemplate paperTemplate;

  /// Editor body font size (logical px).
  double get fontSize => switch (size) {
        NotebookFontSize.s => 14,
        NotebookFontSize.m => 16,
        NotebookFontSize.l => 18,
      };

  /// ONE ruling slot = exactly ONE body line box (TextStyle height 2.0).
  /// Every editor block height is quantized to whole multiples of this,
  /// so the ruling grid never loses phase (spec §17).
  double get lineGap => fontSize * 2.0;

  NotebookSettings copyWith({
    PaperChoice? paper,
    InkChoice? ink,
    NotebookFontSize? size,
    NotebookFontFamily? fontFamily,
    String? customPaperHex,
    String? customInkHex,
    VintageMarginStyle? marginStyle,
    VintagePaperTemplate? paperTemplate,
  }) {
    return NotebookSettings(
      paper: paper ?? this.paper,
      ink: ink ?? this.ink,
      size: size ?? this.size,
      fontFamily: fontFamily ?? this.fontFamily,
      customPaperHex: customPaperHex ?? this.customPaperHex,
      customInkHex: customInkHex ?? this.customInkHex,
      marginStyle: marginStyle ?? this.marginStyle,
      paperTemplate: paperTemplate ?? this.paperTemplate,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is NotebookSettings &&
      other.paper == paper &&
      other.ink == ink &&
      other.size == size &&
      other.fontFamily == fontFamily &&
      other.customPaperHex == customPaperHex &&
      other.customInkHex == customInkHex &&
      other.marginStyle == marginStyle &&
      other.paperTemplate == paperTemplate;

  @override
  int get hashCode => Object.hash(
        paper,
        ink,
        size,
        fontFamily,
        customPaperHex,
        customInkHex,
        marginStyle,
        paperTemplate,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'v': 1,
        'paper': paper.name,
        'ink': ink.name,
        'size': size.name,
        'fontFamily': fontFamily.name,
        'customPaperHex': customPaperHex,
        'customInkHex': customInkHex,
        'marginStyle': marginStyle.name,
        'paperTemplate': paperTemplate.name,
      };

  /// Defensive: any invalid field falls back to its default.
  factory NotebookSettings.fromJson(Map<String, dynamic> json) {
    PaperChoice? paper;
    InkChoice? ink;
    NotebookFontSize? size;
    NotebookFontFamily? fontFamily;
    VintageMarginStyle? marginStyle;
    VintagePaperTemplate? paperTemplate;
    try {
      paper = PaperChoice.values.byName(json['paper'] as String);
    } catch (_) {}
    try {
      ink = InkChoice.values.byName(json['ink'] as String);
    } catch (_) {}
    try {
      size = NotebookFontSize.values.byName(json['size'] as String);
    } catch (_) {}
    try {
      if (json['fontFamily'] != null) {
        fontFamily = NotebookFontFamily.values.byName(json['fontFamily'] as String);
      }
    } catch (_) {}
    try {
      if (json['marginStyle'] != null) {
        marginStyle = VintageMarginStyle.values.byName(json['marginStyle'] as String);
      }
    } catch (_) {}
    try {
      if (json['paperTemplate'] != null) {
        paperTemplate = VintagePaperTemplate.values.byName(json['paperTemplate'] as String);
      }
    } catch (_) {}
    final paperHex = json['customPaperHex'];
    final inkHex = json['customInkHex'];
    return NotebookSettings(
      paper: paper ?? PaperChoice.auto,
      ink: ink ?? InkChoice.darkBrown,
      size: size ?? NotebookFontSize.m,
      fontFamily: fontFamily ?? NotebookFontFamily.serif,
      customPaperHex:
          paperHex is String && paperHex.isNotEmpty ? paperHex : '#F7F1E5',
      customInkHex:
          inkHex is String && inkHex.isNotEmpty ? inkHex : '#3A2E2A',
      marginStyle: marginStyle ?? VintageMarginStyle.none,
      paperTemplate: paperTemplate ?? VintagePaperTemplate.none,
    );
  }
}

/// A fully-resolved paper palette.
class NotebookPaperColors {
  const NotebookPaperColors({
    required this.page,
    required this.line,
    required this.margin,
  });

  final Color page;
  final Color line;
  final Color margin;

  @override
  bool operator ==(Object other) =>
      other is NotebookPaperColors &&
      other.page == page &&
      other.line == line &&
      other.margin == margin;

  @override
  int get hashCode => Object.hash(page, line, margin);
}

const NotebookPaperColors _classic = NotebookPaperColors(
  page: Color(0xFFF7F1E5),
  line: Color(0xFFDCD0BC),
  margin: Color(0xFFC9908A),
);

const NotebookPaperColors _oldNotebook = NotebookPaperColors(
  page: Color(0xFFF0E4C8),
  line: Color(0xFFD6C39E),
  margin: Color(0xFFB08968),
);

const NotebookPaperColors _cream = NotebookPaperColors(
  page: Color(0xFFFCF6E8),
  line: Color(0xFFE6DCC6),
  margin: Color(0xFFD8A7A0),
);

const NotebookPaperColors _white = NotebookPaperColors(
  page: Color(0xFFFFFFFF),
  line: Color(0xFFE3E3E3),
  margin: Color(0xFFEFADA8),
);

const NotebookPaperColors _darkPaper = NotebookPaperColors(
  page: Color(0xFF241F1A),
  line: Color(0xFF3B362F),
  margin: Color(0xFF6E564A),
);

/// Resolves the paper palette for the current settings + brightness.
NotebookPaperColors resolvePaper(
  NotebookSettings settings,
  Brightness brightness,
) {
  switch (settings.paper) {
    case PaperChoice.auto:
      return brightness == Brightness.dark ? _darkPaper : _classic;
    case PaperChoice.classic:
      return _classic;
    case PaperChoice.oldNotebook:
      return _oldNotebook;
    case PaperChoice.cream:
      return _cream;
    case PaperChoice.white:
      return _white;
    case PaperChoice.darkPaper:
      return _darkPaper;
    case PaperChoice.custom:
      final page = tryParseHexColor(settings.customPaperHex) ?? _classic.page;
      return NotebookPaperColors(
        page: page,
        line: Color.lerp(page, const Color(0xFF000000), 0.16)!,
        margin: Color.lerp(page, const Color(0xFF9C4A3C), 0.42)!,
      );
  }
}

/// Resolves the default writing ink (inline color formatting from the
/// Task 08 toolbar can still override it per span).
Color resolveInk(NotebookSettings settings) {
  switch (settings.ink) {
    case InkChoice.black:
      return const Color(0xFF1A1A1A);
    case InkChoice.darkBrown:
      return const Color(0xFF3A2E2A);
    case InkChoice.blue:
      return const Color(0xFF2F4B7C);
    case InkChoice.red:
      return const Color(0xFF8C2F2F);
    case InkChoice.green:
      return const Color(0xFF3F5D3A);
    case InkChoice.custom:
      return tryParseHexColor(settings.customInkHex) ??
          const Color(0xFF3A2E2A);
  }
}

/// Computes WCAG 2.1 contrast ratio between two opaque colors (1.0 to 21.0).
double contrastRatio(Color foreground, Color background) {
  final l1 = foreground.computeLuminance();
  final l2 = background.computeLuminance();
  final light = l1 >= l2 ? l1 : l2;
  final dark = l1 >= l2 ? l2 : l1;
  return (light + 0.05) / (dark + 0.05);
}

/// Resolves a display-only accessible writing ink against [pageColor] while
/// never mutating saved [NotebookSettings] or custom spans.
///
/// Guarantees at least 4.5:1 contrast for normal body text (e.g. warm ivory
/// `#F0DECA` on dark paper `#241F1A` yields ~12.45:1 instead of 1.25:1).
Color resolveAccessibleInk(NotebookSettings settings, Color pageColor) {
  final preferred = resolveInk(settings);
  if (contrastRatio(preferred, pageColor) >= 4.5) {
    return preferred;
  }
  const warmIvory = Color(0xFFF0DECA);
  const deepEspresso = Color(0xFF2D241E);
  return contrastRatio(warmIvory, pageColor) >=
          contrastRatio(deepEspresso, pageColor)
      ? warmIvory
      : deepEspresso;
}

/// Parses '#RRGGBB', 'RRGGBB', '#RGB' or 'RGB' (case-insensitive).
Color? tryParseHexColor(String value) {
  var hex = value.trim();
  if (hex.startsWith('#')) hex = hex.substring(1);
  if (hex.length == 3) {
    hex = hex.split('').map((c) => c + c).join();
  }
  if (hex.length != 6) return null;
  final parsed = int.tryParse(hex, radix: 16);
  if (parsed == null) return null;
  return Color(0xFF000000 | parsed);
}

/// Normalizes any valid input to '#RRGGBB' (uppercase).
String normalizeHex(String value) {
  var hex = value.trim();
  if (hex.startsWith('#')) hex = hex.substring(1);
  if (hex.length == 3) {
    hex = hex.split('').map((c) => c + c).join();
  }
  return '#${hex.toUpperCase()}';
}
