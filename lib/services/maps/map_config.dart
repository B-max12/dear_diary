import '../../core/config/env.dart';

/// Configuration and endpoints for official Google Maps, Places, Geocoding,
/// and Routes APIs.
abstract final class MapConfig {
  /// Google Maps & Routes API key loaded from `.env` or `--dart-define`.
  static String get apiKey => Env.googleMapsApiKey;

  /// Google Places API (Text Search)
  static const String placesTextSearchUrl =
      'https://maps.googleapis.com/maps/api/place/textsearch/json';

  /// Google Geocoding API (Search & Reverse Geocoding)
  static const String geocodingUrl =
      'https://maps.googleapis.com/maps/api/geocode/json';

  /// Google Routes API v2 (computeRoutes)
  static const String routesComputeUrl =
      'https://routes.googleapis.com/directions/v2:computeRoutes';
}
