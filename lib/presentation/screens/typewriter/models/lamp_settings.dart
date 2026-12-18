/// Discrete reading lamp brightness levels matching the hardware fader readout.
enum LampLightLevel {
  off(label: 'Off', intensity: 0.0, sliderValue: 0.0),
  low(label: 'Low', intensity: 0.56, sliderValue: 1 / 3),
  med(label: 'Med', intensity: 0.78, sliderValue: 2 / 3),
  high(label: 'High', intensity: 1.0, sliderValue: 1.0);

  const LampLightLevel({
    required this.label,
    required this.intensity,
    required this.sliderValue,
  });

  final String label;
  final double intensity;
  final double sliderValue;

  static LampLightLevel fromNormalized(double t) {
    final double clamped = t.clamp(0.0, 1.0);
    if (clamped < 0.165) return LampLightLevel.off;
    if (clamped < 0.50) return LampLightLevel.low;
    if (clamped < 0.835) return LampLightLevel.med;
    return LampLightLevel.high;
  }

  static LampLightLevel fromName(String? name) {
    for (final LampLightLevel level in LampLightLevel.values) {
      if (level.name == name) return level;
    }
    return LampLightLevel.low;
  }
}

/// Persistent lighting & tactile hardware configuration for the typewriter stage.
class LampSettings {
  const LampSettings({
    this.lightLevel = LampLightLevel.low,
    this.spreadDegrees = 128.0,
    this.reachPercent = 110.0,
    this.isDaylightMode = false,
    this.soundEnabled = true,
    this.hapticsEnabled = true,
  });

  static const double minSpreadDegrees = 40.0;
  static const double maxSpreadDegrees = 170.0;

  static const double minReachPercent = 40.0;
  static const double maxReachPercent = 150.0;

  final LampLightLevel lightLevel;
  final double spreadDegrees;
  final double reachPercent;
  final bool isDaylightMode;
  final bool soundEnabled;
  final bool hapticsEnabled;

  double get lightIntensity => lightLevel.intensity;

  bool get isLampOn => lightLevel != LampLightLevel.off;

  double get spreadNormalized =>
      ((spreadDegrees - minSpreadDegrees) /
              (maxSpreadDegrees - minSpreadDegrees))
          .clamp(0.0, 1.0);

  double get reachNormalized =>
      ((reachPercent - minReachPercent) /
              (maxReachPercent - minReachPercent))
          .clamp(0.0, 1.0);

  String get lightReadout => lightLevel.label;
  String get spreadReadout => '${spreadDegrees.round()}°';
  String get reachReadout => '${reachPercent.round()}%';

  LampSettings copyWith({
    LampLightLevel? lightLevel,
    double? spreadDegrees,
    double? reachPercent,
    bool? isDaylightMode,
    bool? soundEnabled,
    bool? hapticsEnabled,
  }) {
    return LampSettings(
      lightLevel: lightLevel ?? this.lightLevel,
      spreadDegrees: (spreadDegrees ?? this.spreadDegrees)
          .clamp(minSpreadDegrees, maxSpreadDegrees),
      reachPercent: (reachPercent ?? this.reachPercent)
          .clamp(minReachPercent, maxReachPercent),
      isDaylightMode: isDaylightMode ?? this.isDaylightMode,
      soundEnabled: soundEnabled ?? this.soundEnabled,
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'lightLevel': lightLevel.name,
      'spreadDegrees': spreadDegrees,
      'reachPercent': reachPercent,
      'isDaylightMode': isDaylightMode,
      'soundEnabled': soundEnabled,
      'hapticsEnabled': hapticsEnabled,
    };
  }

  factory LampSettings.fromJson(Map<String, dynamic> json) {
    return LampSettings(
      lightLevel: LampLightLevel.fromName(json['lightLevel'] as String?),
      spreadDegrees: ((json['spreadDegrees'] as num?)?.toDouble() ?? 128.0)
          .clamp(minSpreadDegrees, maxSpreadDegrees),
      reachPercent: ((json['reachPercent'] as num?)?.toDouble() ?? 110.0)
          .clamp(minReachPercent, maxReachPercent),
      isDaylightMode: (json['isDaylightMode'] as bool?) ?? false,
      soundEnabled: (json['soundEnabled'] as bool?) ?? true,
      hapticsEnabled: (json['hapticsEnabled'] as bool?) ?? true,
    );
  }
}

