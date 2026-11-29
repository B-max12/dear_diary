import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LocationPickResult {
  final double latitude;
  final double longitude;
  final String placeName;

  const LocationPickResult({
    required this.latitude,
    required this.longitude,
    required this.placeName,
  });
}

class FootstepLocation {
  const FootstepLocation({
    required this.entryId,
    required this.placeName,
    required this.latitude,
    required this.longitude,
    required this.entryDate,
    required this.entryTitle,
    this.snippet = '',
  });

  final String entryId;
  final String placeName;
  final double latitude;
  final double longitude;
  final DateTime entryDate;
  final String entryTitle;
  final String snippet;

  Map<String, dynamic> toJson() => {
        'entryId': entryId,
        'placeName': placeName,
        'latitude': latitude,
        'longitude': longitude,
        'entryDate': entryDate.toIso8601String(),
        'entryTitle': entryTitle,
        'snippet': snippet,
      };

  factory FootstepLocation.fromJson(Map<String, dynamic> json) {
    return FootstepLocation(
      entryId: json['entryId'] as String,
      placeName: json['placeName'] as String,
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
      entryDate: DateTime.parse(json['entryDate'] as String),
      entryTitle: json['entryTitle'] as String? ?? 'Untitled Entry',
      snippet: json['snippet'] as String? ?? '',
    );
  }
}

class FootstepService {
  FootstepService._();
  static final FootstepService instance = FootstepService._();

  static const String _prefKey = 'dear_diary_footsteps';
  final Map<String, FootstepLocation> _cache = {};
  bool _loaded = false;

  void resetCache() {
    _cache.clear();
    _loaded = false;
  }

  Future<void> _ensureLoaded() async {
    if (_loaded) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefKey);
      if (raw != null && raw.isNotEmpty) {
        final List<dynamic> list = jsonDecode(raw);
        for (final item in list) {
          final f = FootstepLocation.fromJson(item as Map<String, dynamic>);
          _cache[f.entryId] = f;
        }
      }
      _loaded = true;
    } catch (e) {
      debugPrint('[FootstepService] Load error: $e');
    }
  }

  Future<List<FootstepLocation>> getAllFootsteps() async {
    await _ensureLoaded();
    final list = _cache.values.toList();
    list.sort((a, b) => b.entryDate.compareTo(a.entryDate));
    return list;
  }

  Future<FootstepLocation?> getFootstepForEntry(String entryId) async {
    await _ensureLoaded();
    return _cache[entryId];
  }

  Future<void> saveFootstep(FootstepLocation footstep) async {
    await _ensureLoaded();
    _cache[footstep.entryId] = footstep;
    await _persist();
  }

  Future<void> removeFootstep(String entryId) async {
    await _ensureLoaded();
    _cache.remove(entryId);
    await _persist();
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = _cache.values.map((f) => f.toJson()).toList();
      await prefs.setString(_prefKey, jsonEncode(list));
    } catch (e) {
      debugPrint('[FootstepService] Persist error: $e');
    }
  }
}
