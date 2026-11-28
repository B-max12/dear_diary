import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../../core/utils/date_format.dart';
import '../../../domain/entities/maps/route_result.dart';
import '../../providers/map_providers.dart';
import '../../../services/maps/voice_nav_service.dart';

import '../../widgets/maps/navigation_instruction.dart';

class NavigationScreen extends ConsumerStatefulWidget {
  const NavigationScreen({super.key, required this.route});
  final RouteResult route;

  @override
  ConsumerState<NavigationScreen> createState() => _NavigationScreenState();
}

class _NavigationScreenState extends ConsumerState<NavigationScreen> {
  GoogleMapController? _mapController;
  bool _isMuted = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(navigationEngineProvider.notifier).startNavigation(widget.route);
    });
  }

  void _onMapCreated(GoogleMapController controller) {
    _mapController = controller;
  }

  Set<Polyline> _buildPolylines() {
    final points = widget.route.coordinates
        .map((c) => LatLng(c.latitude, c.longitude))
        .toList();
    if (points.isEmpty) return const {};
    return {
      Polyline(
        polylineId: const PolylineId('active_route'),
        points: points,
        color: const Color(0xFF4285F4),
        width: 6,
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final navState = ref.watch(navigationEngineProvider);
    final mapType = ref.watch(currentGoogleMapTypeProvider);

    // Auto-center map on GPS updates during navigation
    if (navState.currentPosition != null && _mapController != null) {
      _mapController!.animateCamera(
        CameraUpdate.newCameraPosition(
          CameraPosition(
            target: LatLng(
              navState.currentPosition!.latitude,
              navState.currentPosition!.longitude,
            ),
            zoom: 17.5,
            tilt: 45.0,
            bearing: navState.currentHeading,
          ),
        ),
      );
    }

    final startCoord = widget.route.coordinates.firstOrNull;

    final isDesktop = !kIsWeb && (Platform.isLinux || Platform.isWindows || Platform.isMacOS);

    return Scaffold(
      body: Stack(
        children: [
          // Map Layer (Vector Map on mobile, Navigation visualizer on desktop)
          if (isDesktop)
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF131722), Color(0xFF1F293D)],
                ),
              ),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: Colors.blueAccent.withValues(alpha: 0.15),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.navigation_rounded,
                          size: 54,
                          color: Color(0xFF4285F4),
                        ),
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        'Turn-by-Turn Navigation Active',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Total distance: ${_formatDistance(widget.route.distanceMeters)} • Est: ${(widget.route.durationSeconds / 60).round()} min',
                        style: const TextStyle(color: Colors.white70, fontSize: 14),
                      ),
                      const SizedBox(height: 24),
                      Container(
                        constraints: const BoxConstraints(maxWidth: 400),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white10,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.info_outline, color: Colors.white54, size: 18),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                'Interactive map view active on mobile device.',
                                style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 13),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            GoogleMap(
              mapType: mapType,
              initialCameraPosition: CameraPosition(
                target: LatLng(
                  startCoord?.latitude ?? 24.8607,
                  startCoord?.longitude ?? 67.0011,
                ),
                zoom: 16.0,
                tilt: 45.0,
              ),
              onMapCreated: _onMapCreated,
              polylines: _buildPolylines(),
              myLocationEnabled: true,
              myLocationButtonEnabled: false,
              compassEnabled: true,
            ),

          // Top Turn Instruction Banner
          SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: NavigationInstructionBanner(
                step: navState.currentStep,
                distanceToManeuver: navState.distanceToNextStepMeters,
                isMuted: _isMuted,
                onToggleMute: () {
                  VoiceNavService.instance.toggleMute();
                  setState(() => _isMuted = VoiceNavService.instance.isMuted);
                },
                onExit: () {
                  ref.read(navigationEngineProvider.notifier).stopNavigation();
                  Navigator.of(context).pop();
                },
              ),
            ),
          ),

          // Bottom Metric & End Nav Bar
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.18),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _formatDistance(navState.remainingDistanceMeters),
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1B3A4B),
                        ),
                      ),
                      Text(
                        'ETA: ${DiaryDateFormat.time(DateTime.now().add(Duration(seconds: navState.remainingDurationSeconds.round())))}',
                        style: const TextStyle(color: Colors.grey, fontSize: 13),
                      ),
                    ],
                  ),
                  const Spacer(),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.redAccent,
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.close_rounded, size: 18),
                    label: const Text('Exit', style: TextStyle(fontWeight: FontWeight.bold)),
                    onPressed: () {
                      ref.read(navigationEngineProvider.notifier).stopNavigation();
                      Navigator.of(context).pop();
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatDistance(double meters) {
    if (meters < 1000) {
      return '${meters.round()} m';
    }
    return '${(meters / 1000).toStringAsFixed(1)} km';
  }

  @override
  void dispose() {
    VoiceNavService.instance.stop();
    super.dispose();
  }
}
