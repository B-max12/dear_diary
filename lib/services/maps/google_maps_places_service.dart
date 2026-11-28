import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

import '../../domain/entities/maps/map_place.dart';
import 'map_config.dart';

/// Official Google Places & Geocoding service with automatic fallback to
/// Photon / OpenStreetMap Nominatim and offline world cities so place search
/// and reverse-geocoding always work even if Google Places billing is inactive.
class GoogleMapsPlacesService {
  GoogleMapsPlacesService({http.Client? client})
      : _client = client ?? http.Client();

  final http.Client _client;

  static const Map<String, (double, double, String)> _offlineCities = {
    'lahore': (31.5204, 74.3587, 'Punjab, Pakistan'),
    'karachi': (24.8607, 67.0011, 'Sindh, Pakistan'),
    'islamabad': (33.6844, 73.0479, 'Islamabad Capital Territory, Pakistan'),
    'rawalpindi': (33.5651, 73.0169, 'Punjab, Pakistan'),
    'peshawar': (34.0151, 71.5249, 'Khyber Pakhtunkhwa, Pakistan'),
    'quetta': (30.1798, 66.9750, 'Balochistan, Pakistan'),
    'multan': (30.1575, 71.5249, 'Punjab, Pakistan'),
    'faisalabad': (31.4504, 73.1350, 'Punjab, Pakistan'),
    'sialkot': (32.4945, 74.5229, 'Punjab, Pakistan'),
    'gujranwala': (32.1877, 74.1945, 'Punjab, Pakistan'),
    'murree': (33.9070, 73.3943, 'Punjab, Pakistan'),
    'hunza': (36.3167, 74.6500, 'Gilgit-Baltistan, Pakistan'),
    'skardu': (35.2971, 75.6333, 'Gilgit-Baltistan, Pakistan'),
    'swat': (35.2227, 72.4258, 'Khyber Pakhtunkhwa, Pakistan'),
    'makkah': (21.3891, 39.8579, 'Saudi Arabia'),
    'medina': (24.5247, 39.5692, 'Saudi Arabia'),
    'dubai': (25.2048, 55.2708, 'United Arab Emirates'),
    'istanbul': (41.0082, 28.9784, 'Turkey'),
    'london': (51.5074, -0.1278, 'United Kingdom'),
    'paris': (48.8566, 2.3522, 'France'),
    'new york': (40.7128, -74.0060, 'United States'),
    'tokyo': (35.6762, 139.6503, 'Japan'),
  };

  /// Searches places using Google Places Text Search API, with automatic
  /// fallback to Photon, Nominatim, and offline cities.
  Future<List<MapPlace>> search(String query, {int limit = 8}) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return [];

    // 1. Try Google Places Text Search API
    final key = MapConfig.apiKey;
    if (key.isNotEmpty) {
      try {
        final uri = Uri.parse(MapConfig.placesTextSearchUrl).replace(
          queryParameters: {
            'query': trimmed,
            'key': key,
          },
        );
        final response = await _client.get(uri).timeout(
              const Duration(seconds: 6),
            );
        if (response.statusCode == 200) {
          final data = jsonDecode(response.body) as Map<String, dynamic>;
          final status = data['status'] as String? ?? '';
          final results = (data['results'] as List<dynamic>? ?? [])
              .take(limit)
              .toList();
          if (status == 'OK' && results.isNotEmpty) {
            return results.map((raw) {
              final item = raw as Map<String, dynamic>;
              final geo = item['geometry'] as Map<String, dynamic>? ?? {};
              final loc = geo['location'] as Map<String, dynamic>? ?? {};
              final types = (item['types'] as List<dynamic>? ?? [])
                  .map((e) => e.toString())
                  .toList();
              return MapPlace(
                name: item['name'] as String? ?? 'Place',
                latitude: (loc['lat'] as num?)?.toDouble() ?? 0.0,
                longitude: (loc['lng'] as num?)?.toDouble() ?? 0.0,
                address: item['formatted_address'] as String?,
                category: types.isNotEmpty ? types.first : null,
                osmId: item['place_id'] as String?,
              );
            }).toList();
          }
        }
      } catch (e) {
        debugPrint('[GoogleMapsPlacesService] Google search fallback: $e');
      }
    }

    // 2. Fallback: Photon Geocoding API
    try {
      final photonUri = Uri.parse('https://photon.komoot.io/api/').replace(
        queryParameters: {
          'q': trimmed,
          'limit': limit.toString(),
        },
      );
      final resp = await _client.get(photonUri).timeout(
            const Duration(seconds: 6),
          );
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final features = data['features'] as List<dynamic>? ?? [];
        if (features.isNotEmpty) {
          return features.map((f) {
            final map = f as Map<String, dynamic>;
            final props = map['properties'] as Map<String, dynamic>? ?? {};
            final geom = map['geometry'] as Map<String, dynamic>? ?? {};
            final coords = geom['coordinates'] as List<dynamic>? ?? [0.0, 0.0];
            final lon = (coords[0] as num).toDouble();
            final lat = (coords[1] as num).toDouble();
            final name = (props['name'] ??
                    props['city'] ??
                    props['street'] ??
                    trimmed)
                .toString();
            return MapPlace(
              name: name,
              latitude: lat,
              longitude: lon,
              address: props['street'] as String?,
              city: (props['city'] ?? props['state']) as String?,
              country: props['country'] as String?,
              category: props['osm_value'] as String?,
            );
          }).toList();
        }
      }
    } catch (_) {}

    // 3. Fallback: Nominatim OpenStreetMap Search
    try {
      final nomUri =
          Uri.parse('https://nominatim.openstreetmap.org/search').replace(
        queryParameters: {
          'q': trimmed,
          'format': 'json',
          'addressdetails': '1',
          'limit': limit.toString(),
        },
      );
      final resp = await _client.get(
        nomUri,
        headers: {'User-Agent': 'DearDiaryApp/2.0'},
      ).timeout(const Duration(seconds: 6));
      if (resp.statusCode == 200) {
        final list = jsonDecode(resp.body) as List<dynamic>;
        if (list.isNotEmpty) {
          return list.map((raw) {
            final item = raw as Map<String, dynamic>;
            final display = item['display_name'] as String? ?? trimmed;
            return MapPlace(
              name: display.split(',').first.trim(),
              latitude: double.tryParse(item['lat'].toString()) ?? 0.0,
              longitude: double.tryParse(item['lon'].toString()) ?? 0.0,
              address: display,
            );
          }).toList();
        }
      }
    } catch (_) {}

    // 4. Offline World City Database fallback
    final lower = trimmed.toLowerCase();
    final matches = <MapPlace>[];
    for (final entry in _offlineCities.entries) {
      if (entry.key.contains(lower) || lower.contains(entry.key)) {
        final title =
            entry.key[0].toUpperCase() + entry.key.substring(1);
        matches.add(
          MapPlace(
            name: title,
            latitude: entry.value.$1,
            longitude: entry.value.$2,
            address: entry.value.$3,
            country: entry.value.$3,
          ),
        );
      }
    }
    return matches;
  }

  /// Reverse-geocodes [latitude] and [longitude] via Google Geocoding API
  /// with automatic fallback to Nominatim.
  Future<MapPlace?> reverseGeocode(double latitude, double longitude) async {
    final key = MapConfig.apiKey;
    if (key.isNotEmpty) {
      try {
        final uri = Uri.parse(MapConfig.geocodingUrl).replace(
          queryParameters: {
            'latlng': '$latitude,$longitude',
            'key': key,
          },
        );
        final response = await _client.get(uri).timeout(
              const Duration(seconds: 6),
            );
        if (response.statusCode == 200) {
          final data = jsonDecode(response.body) as Map<String, dynamic>;
          final results = data['results'] as List<dynamic>? ?? [];
          if (results.isNotEmpty) {
            final first = results.first as Map<String, dynamic>;
            final formatted = first['formatted_address'] as String? ?? '';
            return MapPlace(
              name: formatted.isNotEmpty
                  ? formatted.split(',').first.trim()
                  : 'Pinned Location',
              latitude: latitude,
              longitude: longitude,
              address: formatted,
            );
          }
        }
      } catch (_) {}
    }

    // Fallback to Nominatim reverse geocoding
    try {
      final nomUri =
          Uri.parse('https://nominatim.openstreetmap.org/reverse').replace(
        queryParameters: {
          'lat': latitude.toString(),
          'lon': longitude.toString(),
          'format': 'json',
        },
      );
      final resp = await _client.get(
        nomUri,
        headers: {'User-Agent': 'DearDiaryApp/2.0'},
      ).timeout(const Duration(seconds: 6));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final display = data['display_name'] as String? ?? '';
        if (display.isNotEmpty) {
          return MapPlace(
            name: display.split(',').first.trim(),
            latitude: latitude,
            longitude: longitude,
            address: display,
          );
        }
      }
    } catch (_) {}

    return MapPlace(
      name: '${latitude.toStringAsFixed(4)}, ${longitude.toStringAsFixed(4)}',
      latitude: latitude,
      longitude: longitude,
      address: '${latitude.toStringAsFixed(5)}, ${longitude.toStringAsFixed(5)}',
    );
  }

  /// Fetches live GPS coordinates and resolves a readable address.
  Future<({Position position, MapPlace place})?>
      getCurrentLocationWithAddress() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return null;

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) return null;
      }
      if (permission == LocationPermission.deniedForever) return null;

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 12),
        ),
      );
      final place =
          await reverseGeocode(position.latitude, position.longitude) ??
              MapPlace(
                name: 'Current Location',
                latitude: position.latitude,
                longitude: position.longitude,
              );
      return (position: position, place: place);
    } catch (e) {
      debugPrint('[GoogleMapsPlacesService] getCurrentLocation error: $e');
      return null;
    }
  }
}
