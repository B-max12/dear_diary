import 'package:flutter_test/flutter_test.dart';
import 'package:dear_diary/domain/entities/maps/map_place.dart';
import 'package:dear_diary/domain/entities/maps/navigation_step.dart';
import 'package:dear_diary/domain/entities/maps/route_result.dart';
import 'package:dear_diary/services/maps/map_config.dart';

void main() {
  group('MapConfig', () {
    test('contains official Google Maps and Routes API endpoints', () {
      expect(MapConfig.placesTextSearchUrl, contains('maps.googleapis.com'));
      expect(MapConfig.geocodingUrl, contains('maps.googleapis.com'));
      expect(MapConfig.routesComputeUrl, contains('routes.googleapis.com'));
    });
  });

  group('MapPlace', () {
    test('serializes and deserializes correctly', () {
      const place = MapPlace(
        name: 'Lahore Fort',
        latitude: 31.5880,
        longitude: 74.3155,
        city: 'Lahore',
        country: 'Pakistan',
        category: 'monument',
      );

      final map = place.toMap();
      final restored = MapPlace.fromMap(map);

      expect(restored.name, 'Lahore Fort');
      expect(restored.latitude, 31.5880);
      expect(restored.longitude, 74.3155);
      expect(restored.city, 'Lahore');
      expect(restored.country, 'Pakistan');
      expect(restored.displayName, 'Lahore Fort');
      expect(restored.subtitle, 'Lahore, Pakistan');
    });
  });

  group('NavigationStep', () {
    test('parses OSRM maneuver step correctly', () {
      final osrmStep = {
        'distance': 450.5,
        'duration': 35.0,
        'name': 'Mall Road',
        'maneuver': {
          'type': 'turn',
          'modifier': 'right',
          'location': [74.3587, 31.5204],
        },
      };

      final step = NavigationStep.fromOsrmStep(osrmStep);

      expect(step.distanceMeters, 450.5);
      expect(step.durationSeconds, 35.0);
      expect(step.type, ManeuverType.turnRight);
      expect(step.name, 'Mall Road');
      expect(step.instruction, contains('Turn right onto Mall Road'));
      expect(step.formattedDistance, '451 m');
      expect(step.longitude, 74.3587);
      expect(step.latitude, 31.5204);
    });
  });

  group('RouteResult', () {
    test('formats distance and duration nicely', () {
      const route = RouteResult(
        coordinates: [
          MapCoordinate(31.5204, 74.3587),
          MapCoordinate(31.5880, 74.3155),
        ],
        distanceMeters: 8500,
        durationSeconds: 1260, // 21 mins
        steps: [],
        mode: TransportMode.driving,
      );

      expect(route.formattedDistance, '8.5 km');
      expect(route.formattedDuration, '21 min');
      expect(route.mode, TransportMode.driving);
      expect(route.coordinates.length, 2);
    });
  });
}
