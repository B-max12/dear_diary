import 'navigation_step.dart';

enum TransportMode {
  driving('driving', 'Car'),
  walking('foot', 'Walk'),
  cycling('bike', 'Bicycle');

  const TransportMode(this.profile, this.label);
  final String profile;
  final String label;
}

class MapCoordinate {
  const MapCoordinate(this.latitude, this.longitude);
  final double latitude;
  final double longitude;
}

class RouteResult {
  const RouteResult({
    required this.coordinates,
    required this.distanceMeters,
    required this.durationSeconds,
    required this.steps,
    required this.mode,
  });

  final List<MapCoordinate> coordinates;
  final double distanceMeters;
  final double durationSeconds;
  final List<NavigationStep> steps;
  final TransportMode mode;

  String get formattedDistance {
    if (distanceMeters < 1000) {
      return '${distanceMeters.round()} m';
    }
    return '${(distanceMeters / 1000).toStringAsFixed(1)} km';
  }

  String get formattedDuration {
    final minutes = (durationSeconds / 60).round();
    if (minutes < 60) {
      return '$minutes min';
    }
    final hours = minutes ~/ 60;
    final remainingMinutes = minutes % 60;
    return '${hours}h ${remainingMinutes}m';
  }

  DateTime get estimatedArrivalTime {
    return DateTime.now().add(Duration(seconds: durationSeconds.round()));
  }
}
