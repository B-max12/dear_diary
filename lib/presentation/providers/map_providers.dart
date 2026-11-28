import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../domain/entities/maps/map_place.dart';
import '../../domain/entities/maps/route_result.dart';
import '../../services/maps/google_maps_places_service.dart';
import '../../services/maps/google_routes_service.dart';
import '../../services/maps/navigation_engine.dart';

final googleMapsPlacesServiceProvider =
    Provider<GoogleMapsPlacesService>((ref) {
  return GoogleMapsPlacesService();
});

final googleRoutesServiceProvider = Provider<GoogleRoutesService>((ref) {
  return GoogleRoutesService();
});

final navigationEngineProvider =
    NotifierProvider<NavigationEngineNotifier, NavigationState>(
        NavigationEngineNotifier.new);

class NavigationEngineNotifier extends Notifier<NavigationState> {
  late final NavigationEngine _engine;

  @override
  NavigationState build() {
    final routing = ref.watch(googleRoutesServiceProvider);
    _engine = NavigationEngine(routingService: routing);
    _engine.addListener(_onEngineChanged);
    ref.onDispose(() {
      _engine.removeListener(_onEngineChanged);
      _engine.dispose();
    });
    return _engine.state;
  }

  void _onEngineChanged() {
    state = _engine.state;
  }

  Future<void> startNavigation(RouteResult route) => _engine.startNavigation(route);
  void stopNavigation() => _engine.stopNavigation();
}

final mapSearchQueryProvider =
    NotifierProvider<MapSearchQueryNotifier, String>(MapSearchQueryNotifier.new);

class MapSearchQueryNotifier extends Notifier<String> {
  @override
  String build() => '';

  void setQuery(String val) => state = val;
  @override
  set state(String val) => super.state = val;
}

final mapSearchResultsProvider = FutureProvider<List<MapPlace>>((ref) async {
  final query = ref.watch(mapSearchQueryProvider);
  if (query.trim().isEmpty) return [];
  final searchService = ref.watch(googleMapsPlacesServiceProvider);
  return searchService.search(query);
});

final selectedMapPlaceProvider =
    NotifierProvider<SelectedMapPlaceNotifier, MapPlace?>(
        SelectedMapPlaceNotifier.new);

class SelectedMapPlaceNotifier extends Notifier<MapPlace?> {
  @override
  MapPlace? build() => null;

  void select(MapPlace? place) => state = place;
  @override
  set state(MapPlace? place) => super.state = place;
}

final selectedTransportModeProvider =
    NotifierProvider<SelectedTransportModeNotifier, TransportMode>(
        SelectedTransportModeNotifier.new);

class SelectedTransportModeNotifier extends Notifier<TransportMode> {
  @override
  TransportMode build() => TransportMode.driving;

  void setMode(TransportMode mode) => state = mode;
  @override
  set state(TransportMode mode) => super.state = mode;
}

final currentRouteProvider =
    NotifierProvider<CurrentRouteNotifier, RouteResult?>(CurrentRouteNotifier.new);

class CurrentRouteNotifier extends Notifier<RouteResult?> {
  @override
  RouteResult? build() => null;

  void setRoute(RouteResult? route) => state = route;
  @override
  set state(RouteResult? route) => super.state = route;
}

final userLocationProvider = FutureProvider<Position?>((ref) async {
  try {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return null;

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return null;
    }

    if (permission == LocationPermission.deniedForever) return null;

    return await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.medium),
    ).timeout(const Duration(seconds: 7));
  } catch (_) {
    return null;
  }
});

final currentGoogleMapTypeProvider =
    NotifierProvider<CurrentGoogleMapTypeNotifier, MapType>(
        CurrentGoogleMapTypeNotifier.new);

class CurrentGoogleMapTypeNotifier extends Notifier<MapType> {
  @override
  MapType build() => MapType.normal;

  void setMapType(MapType type) => state = type;
  @override
  set state(MapType type) => super.state = type;
}
