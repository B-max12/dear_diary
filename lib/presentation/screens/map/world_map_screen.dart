import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../../core/routing/route_names.dart';
import '../../../services/location/footstep_service.dart';
import '../../../domain/entities/maps/map_place.dart';
import '../../../domain/entities/maps/route_result.dart';
import '../../providers/map_providers.dart';
import '../../widgets/maps/map_controls.dart';
import '../../widgets/maps/route_card.dart';
import '../../widgets/maps/transport_mode_selector.dart';
import 'location_search_screen.dart';
import 'navigation_screen.dart';


class WorldMapScreen extends ConsumerStatefulWidget {
  const WorldMapScreen({super.key});

  @override
  ConsumerState<WorldMapScreen> createState() => _WorldMapScreenState();
}

class _WorldMapScreenState extends ConsumerState<WorldMapScreen> {
  GoogleMapController? _mapController;
  bool _isLoadingRoute = false;
  bool _isLocating = false;
  List<FootstepLocation> _footsteps = [];

  Future<void> _moveToCurrentLocation() async {
    setState(() => _isLocating = true);
    try {
      final pos = await ref.read(userLocationProvider.future);
      if (pos != null && _mapController != null) {
        await _mapController!.animateCamera(
          CameraUpdate.newLatLngZoom(
            LatLng(pos.latitude, pos.longitude),
            15.0,
          ),
        );
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not determine current location.'),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLocating = false);
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _loadFootsteps();
  }

  Future<void> _loadFootsteps() async {
    final list = await FootstepService.instance.getAllFootsteps();
    if (mounted) {
      setState(() => _footsteps = list);
      _resolveInitialCamera();
    }
  }

  void _onMapCreated(GoogleMapController controller) {
    _mapController = controller;
    _resolveInitialCamera();

    // If destination was already selected, calculate route
    final selectedPlace = ref.read(selectedMapPlaceProvider);
    if (selectedPlace != null) {
      _planRouteTo(selectedPlace);
    }
  }

  /// StoryPad-inspired InitialMapCameraResolver: centers on most recent
  /// geo-tagged diary memory first, falling back to device GPS location.
  Future<void> _resolveInitialCamera() async {
    if (_mapController == null) return;
    if (ref.read(selectedMapPlaceProvider) != null) return;

    if (_footsteps.isNotEmpty) {
      final latest = _footsteps.first;
      await _mapController?.animateCamera(
        CameraUpdate.newLatLngZoom(
          LatLng(latest.latitude, latest.longitude),
          13.5,
        ),
      );
      return;
    }

    final pos = await ref.read(userLocationProvider.future);
    if (pos != null && _mapController != null) {
      await _mapController?.animateCamera(
        CameraUpdate.newLatLngZoom(LatLng(pos.latitude, pos.longitude), 13.0),
      );
    }
  }

  Set<Marker> _buildMarkers(MapPlace? selectedPlace) {
    final markers = <Marker>{};
    for (final f in _footsteps) {
      markers.add(
        Marker(
          markerId: MarkerId('footstep_${f.entryId}_${f.latitude}_${f.longitude}'),
          position: LatLng(f.latitude, f.longitude),
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRose),
          infoWindow: InfoWindow(
            title: f.placeName,
            snippet: '${f.entryTitle} • Tap to route',
            onTap: () {
              final place = MapPlace(
                name: f.placeName,
                latitude: f.latitude,
                longitude: f.longitude,
                address: f.entryTitle,
              );
              ref.read(selectedMapPlaceProvider.notifier).state = place;
              _planRouteTo(place);
            },
          ),
        ),
      );
    }
    if (selectedPlace != null) {
      markers.add(
        Marker(
          markerId: const MarkerId('selected_destination'),
          position: LatLng(selectedPlace.latitude, selectedPlace.longitude),
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
          infoWindow: InfoWindow(
            title: selectedPlace.displayName,
            snippet: selectedPlace.subtitle,
          ),
        ),
      );
    }
    return markers;
  }

  Set<Polyline> _buildPolylines(RouteResult? route) {
    if (route == null || route.coordinates.isEmpty) return const {};
    final color = route.mode == TransportMode.walking
        ? const Color(0xFF34A853)
        : (route.mode == TransportMode.cycling
            ? const Color(0xFFFBBC05)
            : const Color(0xFF4285F4));
    return {
      Polyline(
        polylineId: const PolylineId('google_route'),
        points: route.coordinates
            .map((c) => LatLng(c.latitude, c.longitude))
            .toList(),
        color: color,
        width: 5,
      ),
    };
  }

  Future<void> _onMapTapped(LatLng position) async {
    final placesService = ref.read(googleMapsPlacesServiceProvider);
    final resolved = await placesService.reverseGeocode(
      position.latitude,
      position.longitude,
    );
    if (!mounted) return;

    final nameController = TextEditingController(
      text: resolved?.displayName ?? 'Visited Place',
    );

    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Pin Visited Place'),
        content: TextField(
          controller: nameController,
          autofocus: true,
          decoration: InputDecoration(
            labelText: 'Place Name',
            helperText: resolved?.address,
            helperMaxLines: 2,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop('route'),
            child: const Text('Route Here'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop('pin'),
            child: const Text('Save Pin'),
          ),
        ],
      ),
    );

    if (action == null || !mounted) return;
    final placeName = nameController.text.trim().isEmpty
        ? 'Visited Place'
        : nameController.text.trim();

    if (action == 'pin') {
      final footstep = FootstepLocation(
        entryId: 'manual_${DateTime.now().millisecondsSinceEpoch}',
        placeName: placeName,
        latitude: position.latitude,
        longitude: position.longitude,
        entryDate: DateTime.now(),
        entryTitle: 'Pinned Place',
        snippet: resolved?.address ?? '',
      );
      await FootstepService.instance.saveFootstep(footstep);
      await _loadFootsteps();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('📍 Saved visited place: $placeName')),
        );
      }
    } else if (action == 'route') {
      final place = MapPlace(
        name: placeName,
        latitude: position.latitude,
        longitude: position.longitude,
        address: resolved?.address,
      );
      ref.read(selectedMapPlaceProvider.notifier).state = place;
      _planRouteTo(place);
    }
  }

  Future<void> _planRouteTo(MapPlace place) async {
    setState(() => _isLoadingRoute = true);

    // Get current user location
    final pos = await ref.read(userLocationProvider.future);
    final startLat = pos?.latitude ?? 24.8607;
    final startLon = pos?.longitude ?? 67.0011;

    final mode = ref.read(selectedTransportModeProvider);
    final routingService = ref.read(googleRoutesServiceProvider);

    final route = await routingService.getRoute(
      originLat: startLat,
      originLng: startLon,
      destLat: place.latitude,
      destLng: place.longitude,
      mode: mode,
    );

    if (mounted) {
      setState(() => _isLoadingRoute = false);
      ref.read(currentRouteProvider.notifier).state = route;

      if (route != null) {
        _displayRouteOnMap(route);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not calculate route to selected location.')),
        );
      }
    }
  }

  void _displayRouteOnMap(RouteResult route) {
    if (_mapController == null) return;

    final points = route.coordinates
        .map((c) => LatLng(c.latitude, c.longitude))
        .toList();

    if (points.isNotEmpty) {
      double minLat = points.first.latitude;
      double maxLat = points.first.latitude;
      double minLon = points.first.longitude;
      double maxLon = points.first.longitude;

      for (final p in points) {
        if (p.latitude < minLat) minLat = p.latitude;
        if (p.latitude > maxLat) maxLat = p.latitude;
        if (p.longitude < minLon) minLon = p.longitude;
        if (p.longitude > maxLon) maxLon = p.longitude;
      }

      _mapController!.animateCamera(
        CameraUpdate.newLatLngBounds(
          LatLngBounds(
            southwest: LatLng(minLat - 0.01, minLon - 0.01),
            northeast: LatLng(maxLat + 0.01, maxLon + 0.01),
          ),
          80,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentStyle = ref.watch(currentGoogleMapTypeProvider);
    final selectedPlace = ref.watch(selectedMapPlaceProvider);
    final currentRoute = ref.watch(currentRouteProvider);
    final selectedMode = ref.watch(selectedTransportModeProvider);


    final isDesktop = !kIsWeb && (Platform.isLinux || Platform.isWindows || Platform.isMacOS);

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.88),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            'Memory Map (${_footsteps.length})',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: IconButton.filledTonal(
              tooltip: currentStyle == MapType.hybrid
                  ? 'Switch to Streets'
                  : 'Switch to Satellite',
              icon: Icon(
                currentStyle == MapType.hybrid
                    ? Icons.map_outlined
                    : Icons.satellite_alt_rounded,
              ),
              onPressed: () {
                ref.read(currentGoogleMapTypeProvider.notifier).state =
                    currentStyle == MapType.hybrid
                        ? MapType.normal
                        : MapType.hybrid;
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: IconButton.filledTonal(
              tooltip: 'Move to Current Location',
              icon: _isLocating
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.my_location_rounded),
              onPressed: _isLocating ? null : _moveToCurrentLocation,
            ),
          ),
        ],
      ),
      floatingActionButton: selectedPlace == null
          ? FloatingActionButton.extended(
              onPressed: () => context.push(RouteNames.diaryNew),
              icon: const Icon(Icons.edit_location_alt_outlined),
              label: const Text('New Entry'),
            )
          : null,
      body: Stack(
        children: [
          // ── Map Layer (Google Maps on mobile, Fallback on desktop) ──
          if (isDesktop)
            _DesktopMapPlaceholder(
              footsteps: _footsteps,
              selectedPlace: selectedPlace,
              currentRoute: currentRoute,
            )
          else
            GoogleMap(
              mapType: currentStyle,
              initialCameraPosition: const CameraPosition(
                target: LatLng(24.8607, 67.0011),
                zoom: 11.5,
              ),
              onMapCreated: _onMapCreated,
              markers: _buildMarkers(selectedPlace),
              polylines: _buildPolylines(currentRoute),
              myLocationEnabled: true,
              myLocationButtonEnabled: false,
              zoomControlsEnabled: false,
              compassEnabled: true,
              onTap: _onMapTapped,
            ),

          // ── Floating Search Bar & Mode Selector ────────────────────
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _SearchBarCard(
                    destinationName: selectedPlace?.displayName,
                    onTap: () async {
                      final place = await Navigator.of(context).push<MapPlace>(
                        MaterialPageRoute(
                          builder: (_) => const LocationSearchScreen(),
                        ),
                      );
                      if (place != null) {
                        _planRouteTo(place);
                      }
                    },
                    onClear: () {
                      ref.read(selectedMapPlaceProvider.notifier).state = null;
                      ref.read(currentRouteProvider.notifier).state = null;
                    },
                  ),
                  if (selectedPlace != null) ...[
                    const SizedBox(height: 8),
                    TransportModeSelector(
                      selectedMode: selectedMode,
                      onModeSelected: (mode) {
                        ref.read(selectedTransportModeProvider.notifier).state = mode;
                        _planRouteTo(selectedPlace);
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),

          // ── Map Controls (Right Side) ──────────────────────────────
          if (!isDesktop)
            Positioned(
              right: 16,
              bottom: selectedPlace != null && currentRoute != null ? 240 : 100,
              child: MapControls(
                currentStyle: currentStyle,
                onZoomIn: () {
                  _mapController?.animateCamera(CameraUpdate.zoomIn());
                },
                onZoomOut: () {
                  _mapController?.animateCamera(CameraUpdate.zoomOut());
                },
                onRecenter: () async {
                  final pos = await ref.read(userLocationProvider.future);
                  if (pos != null && _mapController != null) {
                    _mapController!.animateCamera(
                      CameraUpdate.newLatLngZoom(
                        LatLng(pos.latitude, pos.longitude),
                        15.0,
                      ),
                    );
                  }
                },
                onToggleStyle: () {
                  _showStylePickerSheet(context);
                },
              ),
            ),

          // ── Loading Indicator ──────────────────────────────────────
          if (_isLoadingRoute)
            const Center(
              child: Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(),
                      SizedBox(width: 16),
                      Text('Calculating route...'),
                    ],
                  ),
                ),
              ),
            ),

          // ── Bottom Route Card ──────────────────────────────────────
          if (selectedPlace != null && currentRoute != null)
            Align(
              alignment: Alignment.bottomCenter,
              child: SafeArea(
                child: RouteCard(
                  destination: selectedPlace,
                  route: currentRoute,
                  onStartNavigation: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => NavigationScreen(route: currentRoute),
                      ),
                    );
                  },
                  onClose: () {
                    ref.read(selectedMapPlaceProvider.notifier).state = null;
                    ref.read(currentRouteProvider.notifier).state = null;
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _showStylePickerSheet(BuildContext context) {
    const types = [
      (MapType.normal, 'Normal'),
      (MapType.satellite, 'Satellite'),
      (MapType.terrain, 'Terrain'),
      (MapType.hybrid, 'Hybrid'),
    ];
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Map Type',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                ),
                const SizedBox(height: 16),
                for (final entry in types)
                  ListTile(
                    title: Text(entry.$2),
                    trailing: ref.watch(currentGoogleMapTypeProvider) == entry.$1
                        ? const Icon(Icons.check_circle, color: Color(0xFF4285F4))
                        : null,
                    onTap: () {
                      ref.read(currentGoogleMapTypeProvider.notifier).state =
                          entry.$1;
                      Navigator.of(ctx).pop();
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SearchBarCard extends StatelessWidget {
  const _SearchBarCard({
    required this.destinationName,
    required this.onTap,
    required this.onClear,
  });

  final String? destinationName;
  final VoidCallback onTap;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E1F28) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.12),
              blurRadius: 12,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          children: [
            if (Navigator.of(context).canPop()) ...[
              IconButton(
                icon: const Icon(Icons.arrow_back),
                tooltip: 'Back',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: () => Navigator.of(context).pop(),
              ),
              const SizedBox(width: 8),
            ],
            const Icon(Icons.search_rounded, color: Color(0xFF4285F4), size: 24),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                destinationName ?? 'Search destination, landmarks...',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: destinationName != null ? FontWeight.bold : FontWeight.normal,
                  color: destinationName != null
                      ? (isDark ? Colors.white : Colors.black87)
                      : Colors.grey,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (destinationName != null)
              IconButton(
                icon: const Icon(Icons.clear, size: 20),
                onPressed: onClear,
              )
            else
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: (isDark ? Colors.white12 : Colors.black.withValues(alpha: 0.06)),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.tune_rounded, size: 16, color: Colors.grey),
              ),
          ],
        ),
      ),
    );
  }
}

class _DesktopMapPlaceholder extends StatelessWidget {
  const _DesktopMapPlaceholder({
    required this.footsteps,
    this.selectedPlace,
    this.currentRoute,
  });

  final List<FootstepLocation> footsteps;
  final MapPlace? selectedPlace;
  final RouteResult? currentRoute;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [const Color(0xFF131722), const Color(0xFF1E2638)]
              : [const Color(0xFFF0F4F8), const Color(0xFFE2E8F0)],
        ),
      ),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 80),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Card(
              elevation: 4,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              color: isDark ? const Color(0xFF1A2130) : Colors.white,
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.map_rounded,
                        size: 38,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Interactive World Map',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.secondaryContainer.withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.phone_android_rounded, size: 16, color: theme.colorScheme.onSecondaryContainer),
                          const SizedBox(width: 6),
                          Text(
                            'Vector Map Engine: Optimized for Android & iOS',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSecondaryContainer,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'The full interactive 3D vector map with live GPS tracking is available on mobile devices. Location search, route calculation, and diary footsteps history are fully active here.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        height: 1.4,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const Divider(height: 32),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _StatItem(
                          icon: Icons.place_outlined,
                          label: 'Footsteps',
                          value: '${footsteps.length}',
                        ),
                        _StatItem(
                          icon: Icons.alt_route_rounded,
                          label: 'OSRM Routing',
                          value: 'Online',
                        ),
                        _StatItem(
                          icon: Icons.travel_explore_rounded,
                          label: 'Nominatim Search',
                          value: 'Ready',
                        ),
                      ],
                    ),
                    if (selectedPlace != null) ...[
                      const SizedBox(height: 20),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.pin_drop, color: theme.colorScheme.primary),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    selectedPlace!.displayName,
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(
                                    'Lat: ${selectedPlace!.latitude.toStringAsFixed(4)}, Lon: ${selectedPlace!.longitude.toStringAsFixed(4)}',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StatItem extends StatelessWidget {
  const _StatItem({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Icon(icon, size: 24, color: theme.colorScheme.primary),
        const SizedBox(height: 4),
        Text(
          value,
          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }
}
