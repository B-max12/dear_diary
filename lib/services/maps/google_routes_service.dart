import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../domain/entities/maps/navigation_step.dart';
import '../../domain/entities/maps/route_result.dart';
import 'map_config.dart';

/// Official Google Routes API v2 service (`computeRoutes`) with automatic
/// fallback to OSRM and geodesic path estimation so route preview never fails.
class GoogleRoutesService {
  GoogleRoutesService({http.Client? client})
      : _client = client ?? http.Client();

  final http.Client _client;

  Future<RouteResult?> getRoute({
    required double originLat,
    required double originLng,
    required double destLat,
    required double destLng,
    TransportMode mode = TransportMode.driving,
  }) async {
    // 1. Try Google Routes API v2 first
    final key = MapConfig.apiKey;
    if (key.isNotEmpty) {
      try {
        final travelMode = switch (mode) {
          TransportMode.driving => 'DRIVE',
          TransportMode.walking => 'WALK',
          TransportMode.cycling => 'BICYCLE',
        };

        final body = jsonEncode({
          'origin': {
            'location': {
              'latLng': {'latitude': originLat, 'longitude': originLng},
            },
          },
          'destination': {
            'location': {
              'latLng': {'latitude': destLat, 'longitude': destLng},
            },
          },
          'travelMode': travelMode,
          'computeAlternativeRoutes': false,
          'languageCode': 'en-US',
          'units': 'METRIC',
        });

        final response = await _client
            .post(
              Uri.parse(MapConfig.routesComputeUrl),
              headers: {
                'Content-Type': 'application/json',
                'X-Goog-Api-Key': key,
                'X-Goog-FieldMask':
                    'routes.duration,routes.distanceMeters,routes.polyline.encodedPolyline,routes.legs.steps',
              },
              body: body,
            )
            .timeout(const Duration(seconds: 7));

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body) as Map<String, dynamic>;
          final routes = data['routes'] as List<dynamic>? ?? const [];
          if (routes.isNotEmpty) {
            final route = routes.first as Map<String, dynamic>;
            final distanceMeters =
                (route['distanceMeters'] as num?)?.toDouble() ?? 0.0;
            final durationSeconds = _parseDurationSeconds(route['duration']);

            final encodedPolyline =
                (route['polyline'] as Map<String, dynamic>?)?['encodedPolyline']
                    as String?;
            final coordinates =
                encodedPolyline != null && encodedPolyline.isNotEmpty
                    ? decodePolyline(encodedPolyline)
                    : <MapCoordinate>[
                        MapCoordinate(originLat, originLng),
                        MapCoordinate(destLat, destLng),
                      ];

            final steps = <NavigationStep>[];
            final legs = route['legs'] as List<dynamic>? ?? const [];
            for (final rawLeg in legs) {
              final leg = rawLeg as Map<String, dynamic>;
              final legSteps = leg['steps'] as List<dynamic>? ?? const [];
              for (final rawStep in legSteps) {
                final step = rawStep as Map<String, dynamic>;
                final navInst =
                    step['navigationInstruction'] as Map<String, dynamic>? ??
                        {};
                final startLoc = (step['startLocation']
                        as Map<String, dynamic>?)?['latLng']
                    as Map<String, dynamic>?;
                final maneuverStr = navInst['maneuver'] as String? ?? '';
                final instruction =
                    navInst['instructions'] as String? ?? 'Continue straight';

                steps.add(
                  NavigationStep(
                    instruction: instruction,
                    distanceMeters:
                        (step['distanceMeters'] as num?)?.toDouble() ?? 0.0,
                    durationSeconds:
                        _parseDurationSeconds(step['staticDuration']),
                    type: _mapManeuver(maneuverStr),
                    latitude: (startLoc?['latitude'] as num?)?.toDouble(),
                    longitude: (startLoc?['longitude'] as num?)?.toDouble(),
                  ),
                );
              }
            }

            return RouteResult(
              coordinates: coordinates,
              distanceMeters: distanceMeters,
              durationSeconds: durationSeconds,
              steps: steps,
              mode: mode,
            );
          }
        }
      } catch (e) {
        debugPrint('[GoogleRoutesService] Google Routes v2 fallback: $e');
      }
    }

    // 2. Automatic Fallback: OSRM Routing Engine
    try {
      final profile = mode.profile;
      final coords = '$originLng,$originLat;$destLng,$destLat';
      final url =
          'https://router.project-osrm.org/route/v1/$profile/$coords?overview=full&geometries=geojson&steps=true';
      final resp = await _client.get(Uri.parse(url)).timeout(
            const Duration(seconds: 8),
          );
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final routes = data['routes'] as List<dynamic>? ?? const [];
        if (routes.isNotEmpty) {
          final r = routes.first as Map<String, dynamic>;
          final distance = (r['distance'] as num?)?.toDouble() ?? 0.0;
          final duration = (r['duration'] as num?)?.toDouble() ?? 0.0;
          final geom = r['geometry'] as Map<String, dynamic>? ?? {};
          final rawCoords = geom['coordinates'] as List<dynamic>? ?? const [];
          final points = rawCoords.map((c) {
            final pair = c as List<dynamic>;
            return MapCoordinate(
              (pair[1] as num).toDouble(),
              (pair[0] as num).toDouble(),
            );
          }).toList();

          final steps = <NavigationStep>[];
          final legs = r['legs'] as List<dynamic>? ?? const [];
          for (final rawLeg in legs) {
            final leg = rawLeg as Map<String, dynamic>;
            final legSteps = leg['steps'] as List<dynamic>? ?? const [];
            for (final s in legSteps) {
              if (s is Map<String, dynamic>) {
                steps.add(NavigationStep.fromOsrmStep(s));
              }
            }
          }

          return RouteResult(
            coordinates: points.isNotEmpty
                ? points
                : [
                    MapCoordinate(originLat, originLng),
                    MapCoordinate(destLat, destLng),
                  ],
            distanceMeters: distance,
            durationSeconds: duration,
            steps: steps,
            mode: mode,
          );
        }
      }
    } catch (_) {}

    // 3. Offline Geodesic Direct Route Fallback (never fails)
    final distMeters = _haversineMeters(originLat, originLng, destLat, destLng) * 1.25;
    final speedMps = switch (mode) {
      TransportMode.driving => 11.1, // ~40 km/h city average
      TransportMode.cycling => 4.2,  // ~15 km/h
      TransportMode.walking => 1.35, // ~4.8 km/h
    };
    final durationSec = (distMeters / speedMps).clamp(60.0, 86400.0);

    final interpolated = <MapCoordinate>[];
    const segments = 24;
    for (int i = 0; i <= segments; i++) {
      final t = i / segments;
      final arc = math.sin(t * math.pi) * 0.0025;
      interpolated.add(
        MapCoordinate(
          originLat + (destLat - originLat) * t + arc,
          originLng + (destLng - originLng) * t - arc,
        ),
      );
    }

    return RouteResult(
      coordinates: interpolated,
      distanceMeters: distMeters,
      durationSeconds: durationSec,
      steps: [
        NavigationStep(
          instruction: 'Head toward destination',
          distanceMeters: distMeters,
          durationSeconds: durationSec,
          type: ManeuverType.depart,
          latitude: originLat,
          longitude: originLng,
        ),
        NavigationStep(
          instruction: 'Arrive at destination',
          distanceMeters: 0,
          durationSeconds: 0,
          type: ManeuverType.arrive,
          latitude: destLat,
          longitude: destLng,
        ),
      ],
      mode: mode,
    );
  }

  static double _haversineMeters(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const r = 6371000.0;
    final dLat = (lat2 - lat1) * math.pi / 180.0;
    final dLon = (lon2 - lon1) * math.pi / 180.0;
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1 * math.pi / 180.0) *
            math.cos(lat2 * math.pi / 180.0) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return r * c;
  }

  /// Decodes a Google encoded polyline string into [MapCoordinate]s.
  static List<MapCoordinate> decodePolyline(String encoded) {
    final points = <MapCoordinate>[];
    int index = 0;
    int lat = 0;
    int lng = 0;

    while (index < encoded.length) {
      int b;
      int shift = 0;
      int result = 0;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20 && index < encoded.length);
      final dlat = (result & 1) != 0 ? ~(result >> 1) : (result >> 1);
      lat += dlat;

      shift = 0;
      result = 0;
      while (index < encoded.length) {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
        if (b < 0x20) break;
      }
      final dlng = (result & 1) != 0 ? ~(result >> 1) : (result >> 1);
      lng += dlng;

      points.add(MapCoordinate(lat / 1e5, lng / 1e5));
    }
    return points;
  }

  static double _parseDurationSeconds(dynamic raw) {
    if (raw is num) return raw.toDouble();
    if (raw is String && raw.endsWith('s')) {
      return double.tryParse(raw.substring(0, raw.length - 1)) ?? 0.0;
    }
    return 0.0;
  }

  static ManeuverType _mapManeuver(String maneuver) {
    switch (maneuver.toUpperCase()) {
      case 'DEPART':
        return ManeuverType.depart;
      case 'DESTINATION':
      case 'ARRIVE':
        return ManeuverType.arrive;
      case 'TURN_LEFT':
        return ManeuverType.turnLeft;
      case 'TURN_RIGHT':
        return ManeuverType.turnRight;
      case 'TURN_SLIGHT_LEFT':
        return ManeuverType.turnSlightLeft;
      case 'TURN_SLIGHT_RIGHT':
        return ManeuverType.turnSlightRight;
      case 'TURN_SHARP_LEFT':
        return ManeuverType.turnSharpLeft;
      case 'TURN_SHARP_RIGHT':
        return ManeuverType.turnSharpRight;
      case 'ROUNDABOUT_LEFT':
      case 'ROUNDABOUT_RIGHT':
        return ManeuverType.roundabout;
      case 'UTURN_LEFT':
      case 'UTURN_RIGHT':
        return ManeuverType.uTurn;
      case 'FORK_LEFT':
      case 'FORK_RIGHT':
        return ManeuverType.fork;
      case 'MERGE':
        return ManeuverType.merge;
      case 'STRAIGHT':
        return ManeuverType.continueStraight;
      default:
        return ManeuverType.unknown;
    }
  }
}
