import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import '../../domain/entities/maps/navigation_step.dart';
import '../../domain/entities/maps/route_result.dart';
import 'google_routes_service.dart';
import 'voice_nav_service.dart';

enum NavigationStatus {
  idle,
  navigating,
  rerouting,
  arrived,
}

class NavigationState {
  const NavigationState({
    required this.status,
    this.currentPosition,
    this.route,
    this.currentStepIndex = 0,
    this.distanceToNextStepMeters = 0,
    this.remainingDistanceMeters = 0,
    this.remainingDurationSeconds = 0,
    this.currentHeading = 0,
  });

  final NavigationStatus status;
  final Position? currentPosition;
  final RouteResult? route;
  final int currentStepIndex;
  final double distanceToNextStepMeters;
  final double remainingDistanceMeters;
  final double remainingDurationSeconds;
  final double currentHeading;

  NavigationStep? get currentStep {
    if (route == null || route!.steps.isEmpty) return null;
    if (currentStepIndex >= 0 && currentStepIndex < route!.steps.length) {
      return route!.steps[currentStepIndex];
    }
    return null;
  }

  NavigationStep? get nextStep {
    if (route == null) return null;
    final nextIdx = currentStepIndex + 1;
    if (nextIdx < route!.steps.length) {
      return route!.steps[nextIdx];
    }
    return null;
  }
}

class NavigationEngine extends ChangeNotifier {
  NavigationEngine({GoogleRoutesService? routingService})
      : _routingService = routingService ?? GoogleRoutesService();

  final GoogleRoutesService _routingService;
  StreamSubscription<Position>? _positionSub;

  NavigationState _state = const NavigationState(status: NavigationStatus.idle);
  NavigationState get state => _state;

  DateTime? _lastRerouteTime;

  /// Start turn-by-turn navigation on a calculated route
  Future<void> startNavigation(RouteResult route) async {
    _state = NavigationState(
      status: NavigationStatus.navigating,
      route: route,
      remainingDistanceMeters: route.distanceMeters,
      remainingDurationSeconds: route.durationSeconds,
    );
    notifyListeners();

    // Voice announcement for departure
    final firstStep = route.steps.firstOrNull;
    if (firstStep != null) {
      VoiceNavService.instance.speak(firstStep.instruction);
    }

    _startLocationUpdates();
  }

  void _startLocationUpdates() {
    _positionSub?.cancel();
    _positionSub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.bestForNavigation,
        distanceFilter: 5,
      ),
    ).listen(_onPositionUpdate, onError: (err) {
      debugPrint('[NavigationEngine] GPS stream error: $err');
    });
  }

  void _onPositionUpdate(Position position) {
    if (_state.status != NavigationStatus.navigating &&
        _state.status != NavigationStatus.rerouting) {
      return;
    }

    final route = _state.route;
    if (route == null) return;

    final userLat = position.latitude;
    final userLon = position.longitude;

    // Check arrival (within 35 meters of destination)
    final destination = route.coordinates.lastOrNull;
    if (destination != null) {
      final distToDest = _distanceBetween(
        userLat,
        userLon,
        destination.latitude,
        destination.longitude,
      );

      if (distToDest < 35) {
        _state = NavigationState(
          status: NavigationStatus.arrived,
          currentPosition: position,
          route: route,
          currentStepIndex: route.steps.length - 1,
          distanceToNextStepMeters: 0,
          remainingDistanceMeters: 0,
          remainingDurationSeconds: 0,
          currentHeading: position.heading,
        );
        notifyListeners();
        VoiceNavService.instance.speak('You have arrived at your destination.');
        stopNavigation();
        return;
      }
    }

    // Step progression
    int stepIdx = _state.currentStepIndex;
    final currentStep = _state.currentStep;

    double distToNext = 0;
    if (currentStep?.latitude != null && currentStep?.longitude != null) {
      distToNext = _distanceBetween(
        userLat,
        userLon,
        currentStep!.latitude!,
        currentStep.longitude!,
      );

      // Approaching next turn
      if (distToNext < 25 && stepIdx < route.steps.length - 1) {
        stepIdx++;
        final nextManeuver = route.steps[stepIdx];
        VoiceNavService.instance.speak(nextManeuver.instruction);
      }
    }

    // Check for off-route deviation (> 60 meters from nearest route polyline)
    final minDistanceToRoute = _minDistanceToPolyline(
      userLat,
      userLon,
      route.coordinates,
    );

    if (minDistanceToRoute > 60) {
      _triggerReroute(userLat, userLon, route);
      return;
    }

    _state = NavigationState(
      status: NavigationStatus.navigating,
      currentPosition: position,
      route: route,
      currentStepIndex: stepIdx,
      distanceToNextStepMeters: distToNext,
      remainingDistanceMeters: math.max(0, _state.remainingDistanceMeters - 5),
      remainingDurationSeconds: math.max(0, _state.remainingDurationSeconds - 1),
      currentHeading: position.heading,
    );
    notifyListeners();
  }

  Future<void> _triggerReroute(
    double currentLat,
    double currentLon,
    RouteResult oldRoute,
  ) async {
    final now = DateTime.now();
    if (_lastRerouteTime != null &&
        now.difference(_lastRerouteTime!) < const Duration(seconds: 12)) {
      return;
    }
    _lastRerouteTime = now;

    _state = NavigationState(
      status: NavigationStatus.rerouting,
      currentPosition: _state.currentPosition,
      route: oldRoute,
      currentStepIndex: _state.currentStepIndex,
    );
    notifyListeners();

    VoiceNavService.instance.speak('Rerouting, please continue straight.');

    final dest = oldRoute.coordinates.last;
    final newRoute = await _routingService.getRoute(
      originLat: currentLat,
      originLng: currentLon,
      destLat: dest.latitude,
      destLng: dest.longitude,
      mode: oldRoute.mode,
    );

    if (newRoute != null) {
      _state = NavigationState(
        status: NavigationStatus.navigating,
        currentPosition: _state.currentPosition,
        route: newRoute,
        remainingDistanceMeters: newRoute.distanceMeters,
        remainingDurationSeconds: newRoute.durationSeconds,
      );
      notifyListeners();

      final firstStep = newRoute.steps.firstOrNull;
      if (firstStep != null) {
        VoiceNavService.instance.speak(firstStep.instruction);
      }
    }
  }

  void stopNavigation() {
    _positionSub?.cancel();
    _positionSub = null;
    VoiceNavService.instance.stop();
    _state = const NavigationState(status: NavigationStatus.idle);
    notifyListeners();
  }

  /// Calculates geodesic distance between two points in meters (Haversine)
  double _distanceBetween(double lat1, double lon1, double lat2, double lon2) {
    const earthRadius = 6371000.0;
    final dLat = (lat2 - lat1) * math.pi / 180.0;
    final dLon = (lon2 - lon1) * math.pi / 180.0;
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1 * math.pi / 180.0) *
            math.cos(lat2 * math.pi / 180.0) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadius * c;
  }

  /// Finds minimum distance from point to polyline vertices in meters
  double _minDistanceToPolyline(
    double lat,
    double lon,
    List<MapCoordinate> polyline,
  ) {
    if (polyline.isEmpty) return double.infinity;
    double minD = double.infinity;
    for (final coord in polyline) {
      final d = _distanceBetween(lat, lon, coord.latitude, coord.longitude);
      if (d < minD) minD = d;
    }
    return minD;
  }

  @override
  void dispose() {
    _positionSub?.cancel();
    super.dispose();
  }
}
