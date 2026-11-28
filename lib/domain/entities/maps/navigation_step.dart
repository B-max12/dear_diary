enum ManeuverType {
  depart,
  arrive,
  turnLeft,
  turnRight,
  turnSlightLeft,
  turnSlightRight,
  turnSharpLeft,
  turnSharpRight,
  continueStraight,
  roundabout,
  uTurn,
  fork,
  endOfRoad,
  merge,
  unknown,
}

class NavigationStep {
  const NavigationStep({
    required this.instruction,
    required this.distanceMeters,
    required this.durationSeconds,
    required this.type,
    this.name,
    this.modifier,
    this.latitude,
    this.longitude,
  });

  final String instruction;
  final double distanceMeters;
  final double durationSeconds;
  final ManeuverType type;
  final String? name;
  final String? modifier;
  final double? latitude;
  final double? longitude;

  String get formattedDistance {
    if (distanceMeters < 1000) {
      return '${distanceMeters.round()} m';
    }
    return '${(distanceMeters / 1000).toStringAsFixed(1)} km';
  }

  factory NavigationStep.fromOsrmStep(Map<String, dynamic> step) {
    final maneuver = step['maneuver'] as Map<String, dynamic>? ?? {};
    final typeStr = maneuver['type'] as String? ?? '';
    final modifierStr = maneuver['modifier'] as String? ?? '';
    final distance = (step['distance'] as num?)?.toDouble() ?? 0.0;
    final duration = (step['duration'] as num?)?.toDouble() ?? 0.0;
    final name = step['name'] as String? ?? '';
    final location = (maneuver['location'] as List<dynamic>?) ?? [];

    ManeuverType maneuverType = ManeuverType.continueStraight;
    if (typeStr == 'depart') {
      maneuverType = ManeuverType.depart;
    } else if (typeStr == 'arrive') {
      maneuverType = ManeuverType.arrive;
    } else if (typeStr == 'roundabout' || typeStr == 'rotary') {
      maneuverType = ManeuverType.roundabout;
    } else if (modifierStr.contains('slight right')) {
      maneuverType = ManeuverType.turnSlightRight;
    } else if (modifierStr.contains('slight left')) {
      maneuverType = ManeuverType.turnSlightLeft;
    } else if (modifierStr.contains('sharp right')) {
      maneuverType = ManeuverType.turnSharpRight;
    } else if (modifierStr.contains('sharp left')) {
      maneuverType = ManeuverType.turnSharpLeft;
    } else if (modifierStr.contains('right')) {
      maneuverType = ManeuverType.turnRight;
    } else if (modifierStr.contains('left')) {
      maneuverType = ManeuverType.turnLeft;
    } else if (modifierStr.contains('uturn')) {
      maneuverType = ManeuverType.uTurn;
    }

    String instruction = '';
    if (maneuverType == ManeuverType.depart) {
      instruction = name.isNotEmpty ? 'Head out on $name' : 'Start heading out';
    } else if (maneuverType == ManeuverType.arrive) {
      instruction = 'You have arrived at your destination';
    } else {
      final action = modifierStr.isNotEmpty ? 'Turn $modifierStr' : 'Continue';
      instruction = name.isNotEmpty ? '$action onto $name' : action;
    }

    return NavigationStep(
      instruction: instruction,
      distanceMeters: distance,
      durationSeconds: duration,
      type: maneuverType,
      name: name,
      modifier: modifierStr,
      longitude: location.isNotEmpty ? (location[0] as num).toDouble() : null,
      latitude: location.length > 1 ? (location[1] as num).toDouble() : null,
    );
  }
}
