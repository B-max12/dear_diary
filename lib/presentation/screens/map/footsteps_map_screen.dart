import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/navigation_extensions.dart';
import '../../../core/routing/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_format.dart';
import '../../../services/location/footstep_service.dart';
import '../../../services/maps/google_maps_places_service.dart';

/// Offline lookup dictionary for world cities and capitals
class WorldCityDatabase {
  static const Map<String, (double, double)> cities = {
    // Pakistan
    'lahore': (31.5204, 74.3587),
    'karachi': (24.8607, 67.0011),
    'islamabad': (33.6844, 73.0479),
    'rawalpindi': (33.5651, 73.0169),
    'peshawar': (34.0151, 71.5249),
    'quetta': (30.1798, 66.9750),
    'multan': (30.1575, 71.5249),
    'faisalabad': (31.4504, 73.1350),
    'sialkot': (32.4945, 74.5229),
    'gujranwala': (32.1877, 74.1945),
    'murree': (33.9070, 73.3943),
    'gilgit': (35.9221, 74.3087),
    'skardu': (35.2971, 75.6333),
    'hunza': (36.3167, 74.6500),
    'swat': (35.2227, 72.4258),
    'gwadar': (25.1216, 62.3254),

    // Middle East & Holy Sites
    'makkah': (21.3891, 39.8579),
    'mecca': (21.3891, 39.8579),
    'medina': (24.5247, 39.5692),
    'madinah': (24.5247, 39.5692),
    'riyadh': (24.7136, 46.6753),
    'jeddah': (21.4858, 39.1925),
    'dubai': (25.2048, 55.2708),
    'abu dhabi': (24.4539, 54.3773),
    'doha': (25.2854, 51.5310),
    'muscat': (23.5880, 58.3829),
    'kuwait': (29.3759, 47.9774),
    'manama': (26.2285, 50.5860),
    'istanbul': (41.0082, 28.9784),
    'ankara': (39.9334, 32.8597),
    'beirut': (33.8938, 35.5018),
    'amman': (31.9454, 35.9284),
    'jerusalem': (31.7683, 35.2137),
    'baghdad': (33.3152, 44.3661),
    'tehran': (35.6892, 51.3890),

    // Europe
    'london': (51.5074, -0.1278),
    'paris': (48.8566, 2.3522),
    'rome': (41.9028, 12.4964),
    'berlin': (52.5200, 13.4050),
    'madrid': (40.4168, -3.7038),
    'barcelona': (41.3879, 2.1699),
    'amsterdam': (52.3676, 4.9041),
    'vienna': (48.2082, 16.3738),
    'zurich': (47.3769, 8.5417),
    'geneva': (46.2044, 6.1432),
    'brussels': (50.8503, 4.3517),
    'athens': (37.9838, 23.7275),
    'lisbon': (38.7223, -9.1393),
    'stockholm': (59.3293, 18.0686),
    'oslo': (59.9139, 10.7522),
    'helsinki': (60.1699, 24.9384),
    'copenhagen': (55.6761, 12.5683),
    'dublin': (53.3498, -6.2603),
    'edinburgh': (55.9533, -3.1883),
    'moscow': (55.7558, 37.6173),
    'saint petersburg': (59.9311, 30.3609),
    'kyiv': (50.4501, 30.5234),
    'warsaw': (52.2297, 21.0122),
    'prague': (50.0755, 14.4378),
    'budapest': (47.4979, 19.0402),

    // Asia & Central Asia
    'tokyo': (35.6762, 139.6503),
    'kyoto': (35.0116, 135.7681),
    'osaka': (34.6937, 135.5023),
    'seoul': (37.5665, 126.9780),
    'beijing': (39.9042, 116.4074),
    'shanghai': (31.2304, 121.4737),
    'hong kong': (22.3193, 114.1694),
    'singapore': (1.3521, 103.8198),
    'kuala lumpur': (3.1390, 101.6869),
    'bangkok': (13.7563, 100.5018),
    'jakarta': (-6.2088, 106.8456),
    'manila': (14.5995, 120.9842),
    'hanoi': (21.0285, 105.8542),
    'delhi': (28.6139, 77.2090),
    'mumbai': (19.0760, 72.8777),
    'dhaka': (23.8103, 90.4125),
    'colombo': (6.9271, 79.8612),
    'kathmandu': (27.7172, 85.3240),
    'kabul': (34.5553, 69.2075),
    'tashkent': (41.2995, 69.2401),
    'samarkand': (39.6542, 66.9597),
    'baku': (40.4093, 49.8671),

    // Americas
    'new york': (40.7128, -74.0060),
    'los angeles': (34.0522, -118.2437),
    'san francisco': (37.7749, -122.4194),
    'chicago': (41.8781, -87.6298),
    'miami': (25.7617, -80.1918),
    'seattle': (47.6062, -122.3321),
    'washington': (38.9072, -77.0369),
    'boston': (42.3601, -71.0589),
    'toronto': (43.6532, -79.3832),
    'vancouver': (49.2827, -123.1207),
    'montreal': (45.5017, -73.5673),
    'mexico city': (19.4326, -99.1332),
    'sao paulo': (-23.5505, -46.6333),
    'rio de janeiro': (-22.9068, -43.1729),
    'buenos aires': (-34.6037, -58.3816),
    'santiago': (-33.4489, -70.6693),
    'lima': (-12.0464, -77.0428),
    'bogota': (4.7110, -74.0721),

    // Africa & Oceania
    'cairo': (30.0444, 31.2357),
    'alexandria': (31.2001, 29.9187),
    'casablanca': (33.5731, -7.5898),
    'nairobi': (-1.2921, 36.8219),
    'cape town': (-33.9249, 18.4241),
    'johannesburg': (-26.2041, 28.0473),
    'sydney': (-33.8688, 151.2093),
    'melbourne': (-37.8136, 144.9631),
    'brisbane': (-27.4698, 153.0251),
    'auckland': (-36.8485, 174.7633),
  };

  static (double, double)? find(String query) {
    final clean = query.trim().toLowerCase();
    if (cities.containsKey(clean)) {
      return cities[clean];
    }
    for (final entry in cities.entries) {
      if (clean.contains(entry.key) || entry.key.contains(clean)) {
        return entry.value;
      }
    }
    return null;
  }

  static Future<(double, double)?> searchOnline(String query) async {
    try {
      final results = await GoogleMapsPlacesService().search(query, limit: 1);
      if (results.isNotEmpty) {
        return (results.first.latitude, results.first.longitude);
      }
    } catch (_) {
      // Offline or network error gracefully handled
    }
    return null;
  }
}

class FootstepsMapScreen extends ConsumerStatefulWidget {
  const FootstepsMapScreen({
    super.key,
    this.isPicker = false,
  });

  final bool isPicker;

  @override
  ConsumerState<FootstepsMapScreen> createState() => _FootstepsMapScreenState();
}

class _FootstepsMapScreenState extends ConsumerState<FootstepsMapScreen> {
  final _service = FootstepService.instance;
  List<FootstepLocation> _footsteps = [];
  bool _isLoading = true;
  String _selectedFilter = 'All';
  FootstepLocation? _selectedFootstep;

  // Picker mode state
  double _pickerLat = 31.5204;
  double _pickerLng = 74.3587;
  String _pickerPlaceName = 'Lahore, Pakistan';
  late final TextEditingController _pickerPlaceCtrl;
  late final TextEditingController _pickerSearchCtrl;

  @override
  void initState() {
    super.initState();
    _pickerPlaceCtrl = TextEditingController(text: _pickerPlaceName);
    _pickerSearchCtrl = TextEditingController();
    if (!widget.isPicker) {
      _loadFootsteps();
    } else {
      _isLoading = false;
    }
  }

  @override
  void dispose() {
    _pickerPlaceCtrl.dispose();
    _pickerSearchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadFootsteps() async {
    setState(() => _isLoading = true);
    final list = await _service.getAllFootsteps();
    if (mounted) {
      setState(() {
        _footsteps = list;
        _isLoading = false;
        if (list.isNotEmpty && _selectedFootstep == null) {
          _selectedFootstep = list.first;
        }
      });
    }
  }

  List<FootstepLocation> get _filteredFootsteps {
    if (_selectedFilter == 'This Year') {
      final now = DateTime.now();
      return _footsteps.where((f) => f.entryDate.year == now.year).toList();
    }
    return _footsteps;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (widget.isPicker) {
      return Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.close),
            tooltip: 'Cancel',
            onPressed: () => Navigator.of(context).pop(),
          ),
          title: const Row(
            children: [
              Text('📍 ', style: TextStyle(fontSize: 20)),
              Text(
                'Select Location to Pin',
                style: TextStyle(fontFamily: 'serif', fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
        body: _buildPickerUI(context, isDark),
      );
    }

    final items = _filteredFootsteps;

    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: const Row(
          children: [
            Text('🗺️ ', style: TextStyle(fontSize: 20)),
            Text(
              'World Footsteps',
              style: TextStyle(fontFamily: 'serif', fontWeight: FontWeight.bold),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_location_alt_outlined),
            tooltip: 'Add World Location',
            onPressed: () => _openAddPlaceDialog(context, isDark),
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
            onPressed: _loadFootsteps,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : items.isEmpty
              ? _buildEmptyState(context, isDark)
              : Column(
                  children: [
                    // Filter Chips Bar
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      child: Row(
                        children: [
                          _buildFilterChip('All', isDark),
                          const SizedBox(width: 8),
                          _buildFilterChip('This Year', isDark),
                          const Spacer(),
                          Text(
                            '${items.length} ${items.length == 1 ? "red pin" : "red pins"} logged',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: isDark ? Colors.grey[400] : Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Interactive Antique World Map Canvas
                    Expanded(
                      flex: 4,
                      child: Container(
                        margin: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF1A1612) : const Color(0xFFF9F5EC),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: isDark ? const Color(0xFF3E3326) : const Color(0xFFDECDB6),
                            width: 1.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: isDark ? 0.4 : 0.08),
                              blurRadius: 10,
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(17),
                          child: Stack(
                            children: [
                              // Vintage Map Background Continents & Grid
                              CustomPaint(
                                size: Size.infinite,
                                painter: _VintageMapPainter(
                                  isDark: isDark,
                                  footsteps: items,
                                  selected: _selectedFootstep,
                                ),
                              ),

                              // Interactive Canvas Tap & Red Pin Overlay
                              Positioned.fill(
                                child: LayoutBuilder(
                                  builder: (ctx, constraints) {
                                    return GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTapUp: (details) {
                                        _onCanvasTap(
                                          context,
                                          details.localPosition,
                                          constraints.maxWidth,
                                          constraints.maxHeight,
                                          isDark,
                                        );
                                      },
                                      child: Stack(
                                        children: items.map((f) {
                                          final isSel =
                                              _selectedFootstep?.entryId == f.entryId;
                                          final x = _projectLng(
                                              f.longitude, constraints.maxWidth);
                                          final y = _projectLat(
                                              f.latitude, constraints.maxHeight);

                                          return Positioned(
                                            left: x - 20,
                                            top: y - 36,
                                            child: GestureDetector(
                                              behavior: HitTestBehavior.opaque,
                                              onTap: () {
                                                setState(() => _selectedFootstep = f);
                                              },
                                              child: AnimatedScale(
                                                scale: isSel ? 1.25 : 1.0,
                                                duration:
                                                    const Duration(milliseconds: 200),
                                                child: _buildRedPin(
                                                  isSel: isSel,
                                                  label: f.placeName.split(',').first,
                                                  isDark: isDark,
                                                ),
                                              ),
                                            ),
                                          );
                                        }).toList(),
                                      ),
                                    );
                                  },
                                ),
                              ),

                              // Map Legend Pill
                              Positioned(
                                bottom: 10,
                                left: 12,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: (isDark ? Colors.black54 : Colors.white70),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: isDark ? Colors.white12 : Colors.black12,
                                    ),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.touch_app, size: 12, color: Color(0xFFE53935)),
                                      SizedBox(width: 4),
                                      Text(
                                        'Tap map or enter location to drop red pin',
                                        style: TextStyle(fontSize: 10, fontStyle: FontStyle.italic),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    // Selected Place Preview or Journey Timeline List
                    Expanded(
                      flex: 3,
                      child: ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                        itemCount: items.length,
                        itemBuilder: (ctx, i) {
                          final f = items[i];
                          final isSel = _selectedFootstep?.entryId == f.entryId;

                          return Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            decoration: BoxDecoration(
                              color: isSel
                                  ? (isDark
                                      ? const Color(0xFF2C1E1B)
                                      : const Color(0xFFFFF0EE))
                                  : (isDark
                                      ? const Color(0xFF231E19)
                                      : const Color(0xFFFFFDF9)),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: isSel
                                    ? const Color(0xFFE53935)
                                    : (isDark
                                        ? const Color(0xFF382F24)
                                        : const Color(0xFFEADBCE)),
                                width: isSel ? 1.5 : 1.0,
                              ),
                            ),
                            child: ListTile(
                              dense: true,
                              leading: Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE53935).withValues(alpha: 0.15),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.location_on,
                                  color: Color(0xFFE53935),
                                  size: 18,
                                ),
                              ),
                              title: Text(
                                f.placeName,
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold, fontSize: 14),
                              ),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${DateFormatters.shortDate(f.entryDate)} • ${f.entryTitle}',
                                    style: const TextStyle(
                                        fontSize: 11.5, color: Colors.grey),
                                  ),
                                  if (f.snippet.isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 2),
                                      child: Text(
                                        f.snippet,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontStyle: FontStyle.italic,
                                          color: isDark ? Colors.grey[400] : Colors.grey[700],
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              trailing: IconButton(
                                icon: const Icon(Icons.arrow_forward_ios, size: 14),
                                onPressed: () {
                                  context.push(RouteNames.diaryEntryPath(f.entryId));
                                },
                              ),
                              onTap: () {
                                setState(() => _selectedFootstep = f);
                              },
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
    );
  }

  Widget _buildRedPin({
    required bool isSel,
    required String label,
    required bool isDark,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Stack(
          alignment: Alignment.center,
          children: [
            if (isSel)
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFFE53935).withValues(alpha: 0.28),
                ),
              ),
            Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: const Color(0xFFE53935), // Prominent Red Pin
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFE53935).withValues(alpha: 0.5),
                    blurRadius: 6,
                    spreadRadius: isSel ? 2 : 0,
                  ),
                  const BoxShadow(
                    color: Colors.black38,
                    blurRadius: 4,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: const Icon(
                Icons.location_on,
                color: Colors.white,
                size: 14,
              ),
            ),
          ],
        ),
        CustomPaint(
          size: const Size(6, 4),
          painter: _PinNeedlePainter(color: const Color(0xFFE53935)),
        ),
        Container(
          margin: const EdgeInsets.only(top: 2),
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
          decoration: BoxDecoration(
            color: isDark ? Colors.black87 : Colors.white.withValues(alpha: 0.9),
            borderRadius: BorderRadius.circular(4),
            border: Border.all(
              color: isSel
                  ? const Color(0xFFE53935)
                  : (isDark ? Colors.white12 : Colors.black12),
              width: isSel ? 1.0 : 0.5,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.15),
                blurRadius: 3,
              ),
            ],
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.bold,
              color: isDark ? Colors.white : const Color(0xFF1F1A15),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFilterChip(String label, bool isDark) {
    final isSelected = _selectedFilter == label;
    return ChoiceChip(
      label: Text(label, style: const TextStyle(fontSize: 12)),
      selected: isSelected,
      onSelected: (val) {
        if (val) setState(() => _selectedFilter = label);
      },
      selectedColor: const Color(0xFFE53935),
      labelStyle: TextStyle(
        color: isSelected ? Colors.white : (isDark ? Colors.grey[300] : Colors.grey[800]),
        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context, bool isDark) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('🗺️', style: TextStyle(fontSize: 56)),
            const SizedBox(height: 16),
            Text(
              'No World Footsteps Logged Yet',
              style: TextStyle(
                fontFamily: 'serif',
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Enter any city or tap the antique map to drop a red pin and trace your life journeys across the world.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                height: 1.5,
                color: isDark ? Colors.grey[400] : Colors.grey[600],
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              icon: const Icon(Icons.pin_drop, color: Colors.white),
              label: const Text('Drop Red Pin on World Map'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFE53935),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              ),
              onPressed: () => _openAddPlaceDialog(context, isDark),
            ),
          ],
        ),
      ),
    );
  }

  void _onCanvasTap(
    BuildContext context,
    Offset position,
    double width,
    double height,
    bool isDark,
  ) {
    final lng = ((position.dx / width) * 360.0) - 180.0;
    final lat = _unprojectLat(position.dy, height);

    final placeCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.pin_drop, color: Color(0xFFE53935)),
            SizedBox(width: 8),
            Text('Drop Red Pin Here', style: TextStyle(fontSize: 16)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'World Coordinates: ${lat.toStringAsFixed(2)}°, ${lng.toStringAsFixed(2)}°',
              style: TextStyle(fontSize: 12, color: Colors.grey[600]),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: placeCtrl,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Name this location (e.g. Vacation, Mountain Camp)',
                isDense: true,
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton.icon(
            icon: const Icon(Icons.pin_drop, size: 16),
            label: const Text('Drop & Save Pin'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFE53935),
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              final name = placeCtrl.text.trim().isEmpty
                  ? 'Coordinate Pin'
                  : placeCtrl.text.trim();

              final footstep = FootstepLocation(
                entryId: 'pin_${DateTime.now().millisecondsSinceEpoch}',
                placeName: name,
                latitude: lat,
                longitude: lng,
                entryDate: DateTime.now(),
                entryTitle: 'World Footstep',
                snippet: 'Pinned on Antique World Map',
              );

              final messenger = ScaffoldMessenger.of(context);
              await _service.saveFootstep(footstep);
              if (ctx.mounted) Navigator.pop(ctx);
              await _loadFootsteps();
              if (!mounted) return;
              setState(() => _selectedFootstep = footstep);

              messenger.showSnackBar(
                SnackBar(
                  content: Text('📍 Red pin dropped at $name!'),
                  backgroundColor: const Color(0xFFE53935),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  void _openAddPlaceDialog(BuildContext context, bool isDark) {
    final placeCtrl = TextEditingController();
    (double, double)? resolvedCoords = const (31.5204, 74.3587); // Lahore default
    String resolvedLocationName = 'Lahore, Pakistan';

    const popularPlaces = [
      'Lahore',
      'Karachi',
      'Islamabad',
      'Makkah',
      'Medina',
      'Istanbul',
      'Dubai',
      'London',
      'Paris',
      'Tokyo',
      'New York',
      'Sydney',
    ];

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          void updateLocation(String query) {
            final coords = WorldCityDatabase.find(query);
            if (coords != null) {
              setDialogState(() {
                resolvedCoords = coords;
                resolvedLocationName = query;
              });
            } else {
              // Try online search in background
              WorldCityDatabase.searchOnline(query).then((onlineCoords) {
                if (onlineCoords != null && ctx.mounted) {
                  setDialogState(() {
                    resolvedCoords = onlineCoords;
                    resolvedLocationName = query;
                  });
                }
              });
            }
          }

          return AlertDialog(
            title: const Row(
              children: [
                Icon(Icons.pin_drop, color: Color(0xFFE53935)),
                SizedBox(width: 8),
                Text('Drop Red Pin on World Map', style: TextStyle(fontSize: 16)),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Enter any city or country name. The red pin will hit the exact spot on your world map:',
                    style: TextStyle(fontSize: 12.5),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: placeCtrl,
                    autofocus: true,
                    decoration: InputDecoration(
                      labelText: 'Location Name (e.g. London, Istanbul, Lahore)',
                      prefixIcon: const Icon(Icons.search, size: 20),
                      isDense: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onChanged: (val) {
                      if (val.trim().isNotEmpty) {
                        updateLocation(val.trim());
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  const Text('Quick Suggestions:', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: popularPlaces.map((city) {
                      return ActionChip(
                        label: Text(city, style: const TextStyle(fontSize: 11)),
                        onPressed: () {
                          placeCtrl.text = city;
                          updateLocation(city);
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE53935).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFE53935).withValues(alpha: 0.3)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.check_circle, size: 16, color: Color(0xFFE53935)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            resolvedCoords != null
                                ? '📍 Red Pin ready at $resolvedLocationName (${resolvedCoords!.$1.toStringAsFixed(2)}°, ${resolvedCoords!.$2.toStringAsFixed(2)}°)'
                                : '📍 Enter name to resolve coordinates',
                            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Color(0xFFE53935)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              ElevatedButton.icon(
                icon: const Icon(Icons.pin_drop, size: 16),
                label: const Text('Drop Red Pin & Save'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFE53935),
                  foregroundColor: Colors.white,
                ),
                onPressed: () async {
                  final inputName = placeCtrl.text.trim();
                  final name = inputName.isEmpty ? resolvedLocationName : inputName;
                  final coords = resolvedCoords ?? const (31.5204, 74.3587);

                  final footstep = FootstepLocation(
                    entryId: 'pin_${DateTime.now().millisecondsSinceEpoch}',
                    placeName: name,
                    latitude: coords.$1,
                    longitude: coords.$2,
                    entryDate: DateTime.now(),
                    entryTitle: 'World Footstep',
                    snippet: 'Saved to World Footsteps',
                  );

                  final messenger = ScaffoldMessenger.of(context);
                  await _service.saveFootstep(footstep);
                  if (ctx.mounted) Navigator.pop(ctx);
                  await _loadFootsteps();
                  if (!mounted) return;
                  setState(() => _selectedFootstep = footstep);

                  messenger.showSnackBar(
                    SnackBar(
                      content: Text('📍 Red pin dropped at $name!'),
                      backgroundColor: const Color(0xFFE53935),
                    ),
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }

  double _projectLng(double lng, double width) {
    // Map -180..180 to 0..width
    return ((lng + 180) / 360) * width;
  }

  double _projectLat(double lat, double height) {
    // Mercator approximation for -85..85 to height..0
    final rad = lat * (math.pi / 180);
    final mercN = math.log(math.tan((math.pi / 4) + (rad / 2)));
    final y = (height / 2) - (widthFactor(height) * mercN);
    return y.clamp(10.0, height - 10.0);
  }

  double _unprojectLat(double y, double height) {
    final factor = widthFactor(height);
    final mercN = (height / 2.0 - y) / factor;
    final rad = 2.0 * (math.atan(math.exp(mercN)) - math.pi / 4.0);
    return (rad * 180.0 / math.pi).clamp(-85.0, 85.0);
  }

  double widthFactor(double height) => height / 4.0;

  // ── Location Picker Mode Helpers ─────────────────────────────────────

  Widget _buildPickerUI(BuildContext context, bool isDark) {
    const popularPlaces = [
      'Lahore', 'Karachi', 'Islamabad', 'Makkah', 'Medina', 'Dubai', 'London', 'Paris', 'New York', 'Tokyo'
    ];

    return Column(
      children: [
        // Search & Location Header
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _pickerSearchCtrl,
                      decoration: InputDecoration(
                        hintText: 'Search city or country...',
                        prefixIcon: const Icon(Icons.search, size: 20),
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onChanged: (val) {
                        if (val.trim().isNotEmpty) {
                          _searchAndSetPickerLocation(val.trim());
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    icon: const Icon(Icons.my_location),
                    tooltip: 'Current GPS',
                    onPressed: _locateGPSForPicker,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: popularPlaces.map((city) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ActionChip(
                        label: Text(city, style: const TextStyle(fontSize: 11)),
                        onPressed: () {
                          _pickerSearchCtrl.text = city;
                          _searchAndSetPickerLocation(city);
                        },
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ),

        // Interactive Map
        Expanded(
          child: Container(
            margin: const EdgeInsets.fromLTRB(16, 2, 16, 8),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1A1612) : const Color(0xFFF9F5EC),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: isDark ? const Color(0xFF3E3326) : const Color(0xFFDECDB6),
                width: 1.5,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(17),
              child: Stack(
                children: [
                  CustomPaint(
                    size: Size.infinite,
                    painter: _VintageMapPainter(
                      isDark: isDark,
                      footsteps: const [],
                    ),
                  ),
                  Positioned.fill(
                    child: LayoutBuilder(
                      builder: (ctx, constraints) {
                        final x = _projectLng(_pickerLng, constraints.maxWidth);
                        final y = _projectLat(_pickerLat, constraints.maxHeight);

                        return GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTapUp: (details) {
                            final lng = ((details.localPosition.dx / constraints.maxWidth) * 360.0) - 180.0;
                            final lat = _unprojectLat(details.localPosition.dy, constraints.maxHeight);
                            _onPickerCanvasTap(lat, lng);
                          },
                          child: Stack(
                            children: [
                              Positioned(
                                left: x - 20,
                                top: y - 36,
                                child: AnimatedScale(
                                  scale: 1.3,
                                  duration: const Duration(milliseconds: 200),
                                  child: _buildRedPin(
                                    isSel: true,
                                    label: _pickerPlaceCtrl.text.isNotEmpty ? _pickerPlaceCtrl.text : _pickerPlaceName,
                                    isDark: isDark,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                  // Help prompt
                  Positioned(
                    top: 10,
                    left: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: (isDark ? Colors.black54 : Colors.white70),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.touch_app, size: 12, color: Color(0xFFE53935)),
                          SizedBox(width: 4),
                          Text(
                            'Tap map to position pin',
                            style: TextStyle(fontSize: 10, fontStyle: FontStyle.italic),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        // Bottom Pin Confirmation Card
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF241F1A) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.4 : 0.1),
                blurRadius: 10,
                offset: const Offset(0, -3),
              ),
            ],
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE53935).withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.location_on, color: Color(0xFFE53935), size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextField(
                            controller: _pickerPlaceCtrl,
                            decoration: const InputDecoration(
                              isDense: true,
                              border: InputBorder.none,
                              contentPadding: EdgeInsets.zero,
                              hintText: 'Enter place name...',
                            ),
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                          ),
                          Text(
                            'Coordinates: ${_pickerLat.toStringAsFixed(4)}°, ${_pickerLng.toStringAsFixed(4)}°',
                            style: TextStyle(fontSize: 11, color: isDark ? Colors.grey[400] : Colors.grey[600]),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton.icon(
                    icon: const Icon(Icons.pin_drop, size: 20),
                    label: const Text(
                      'Pin Here',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFE53935),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () {
                      final name = _pickerPlaceCtrl.text.trim().isNotEmpty
                          ? _pickerPlaceCtrl.text.trim()
                          : _pickerPlaceName;
                      Navigator.of(context).pop(LocationPickResult(
                        latitude: _pickerLat,
                        longitude: _pickerLng,
                        placeName: name,
                      ));
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  void _onPickerCanvasTap(double lat, double lng) {
    setState(() {
      _pickerLat = lat;
      _pickerLng = lng;
    });

    String bestCity = 'Pinned Location';
    double minDistance = double.infinity;
    WorldCityDatabase.cities.forEach((name, coords) {
      final dLat = coords.$1 - lat;
      final dLng = coords.$2 - lng;
      final dist = (dLat * dLat) + (dLng * dLng);
      if (dist < minDistance) {
        minDistance = dist;
        bestCity = '${name[0].toUpperCase()}${name.substring(1)}';
      }
    });

    if (minDistance < 25.0) {
      _pickerPlaceName = bestCity;
      _pickerPlaceCtrl.text = bestCity;
    } else {
      final fallbackName = 'Location (${lat.toStringAsFixed(2)}°, ${lng.toStringAsFixed(2)}°)';
      _pickerPlaceName = fallbackName;
      _pickerPlaceCtrl.text = fallbackName;
    }
  }

  void _searchAndSetPickerLocation(String query) {
    final coords = WorldCityDatabase.find(query);
    if (coords != null) {
      setState(() {
        _pickerLat = coords.$1;
        _pickerLng = coords.$2;
        _pickerPlaceName = query;
        _pickerPlaceCtrl.text = query;
      });
    } else {
      WorldCityDatabase.searchOnline(query).then((onlineCoords) {
        if (onlineCoords != null && mounted) {
          setState(() {
            _pickerLat = onlineCoords.$1;
            _pickerLng = onlineCoords.$2;
            _pickerPlaceName = query;
            _pickerPlaceCtrl.text = query;
          });
        }
      });
    }
  }

  Future<void> _locateGPSForPicker() async {
    try {
      final loc = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.medium),
      ).timeout(const Duration(seconds: 4));
      _onPickerCanvasTap(loc.latitude, loc.longitude);
      _pickerPlaceCtrl.text = 'My Current Location';
    } catch (_) {}
  }
}

class _PinNeedlePainter extends CustomPainter {
  const _PinNeedlePainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _VintageMapPainter extends CustomPainter {
  _VintageMapPainter({
    required this.isDark,
    required this.footsteps,
    this.selected,
  });

  final bool isDark;
  final List<FootstepLocation> footsteps;
  final FootstepLocation? selected;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 1. Draw stylized antique landmass silhouettes
    _drawContinents(canvas, size);

    // 2. Draw longitude & latitude grid lines
    final gridPaint = Paint()
      ..color = (isDark
          ? Colors.white.withValues(alpha: 0.08)
          : const Color(0xFFDECDB6).withValues(alpha: 0.55))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;

    const cols = 8;
    for (int i = 1; i < cols; i++) {
      final x = (w / cols) * i;
      canvas.drawLine(Offset(x, 0), Offset(x, h), gridPaint);
    }
    const rows = 6;
    for (int i = 1; i < rows; i++) {
      final y = (h / rows) * i;
      canvas.drawLine(Offset(0, y), Offset(w, y), gridPaint);
    }

    // 3. Draw Equator line with subtle tint
    final equatorPaint = Paint()
      ..color = (isDark
          ? const Color(0xFFD97706).withValues(alpha: 0.3)
          : const Color(0xFF8B5E3C).withValues(alpha: 0.35))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawLine(Offset(0, h / 2), Offset(w, h / 2), equatorPaint);

    // 4. Stylized antique compass rose in the corner
    final compassCenter = Offset(w - 28, 28);
    final compassPaint = Paint()
      ..color = (isDark
          ? const Color(0xFFE53935).withValues(alpha: 0.35)
          : const Color(0xFF8B5E3C).withValues(alpha: 0.3))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawCircle(compassCenter, 14, compassPaint);
    canvas.drawLine(Offset(compassCenter.dx, compassCenter.dy - 18),
        Offset(compassCenter.dx, compassCenter.dy + 18), compassPaint);
    canvas.drawLine(Offset(compassCenter.dx - 18, compassCenter.dy),
        Offset(compassCenter.dx + 18, compassCenter.dy), compassPaint);
  }

  void _drawContinents(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final landPaint = Paint()
      ..color = (isDark
          ? const Color(0xFF2C241B)
          : const Color(0xFFEDE3D2))
      ..style = PaintingStyle.fill;
    final coastPaint = Paint()
      ..color = (isDark
          ? const Color(0xFF4A3C2D).withValues(alpha: 0.6)
          : const Color(0xFFC8B49B).withValues(alpha: 0.7))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    // North America
    final naPath = Path()
      ..moveTo(w * 0.10, h * 0.16)
      ..lineTo(w * 0.28, h * 0.14)
      ..lineTo(w * 0.30, h * 0.28)
      ..lineTo(w * 0.22, h * 0.40)
      ..lineTo(w * 0.18, h * 0.46)
      ..lineTo(w * 0.16, h * 0.38)
      ..lineTo(w * 0.10, h * 0.28)
      ..close();
    canvas.drawPath(naPath, landPaint);
    canvas.drawPath(naPath, coastPaint);

    // South America
    final saPath = Path()
      ..moveTo(w * 0.24, h * 0.48)
      ..lineTo(w * 0.32, h * 0.52)
      ..lineTo(w * 0.34, h * 0.62)
      ..lineTo(w * 0.28, h * 0.82)
      ..lineTo(w * 0.24, h * 0.72)
      ..lineTo(w * 0.22, h * 0.56)
      ..close();
    canvas.drawPath(saPath, landPaint);
    canvas.drawPath(saPath, coastPaint);

    // Europe
    final euPath = Path()
      ..moveTo(w * 0.45, h * 0.18)
      ..lineTo(w * 0.54, h * 0.16)
      ..lineTo(w * 0.56, h * 0.32)
      ..lineTo(w * 0.48, h * 0.35)
      ..lineTo(w * 0.44, h * 0.28)
      ..close();
    canvas.drawPath(euPath, landPaint);
    canvas.drawPath(euPath, coastPaint);

    // Africa
    final afPath = Path()
      ..moveTo(w * 0.46, h * 0.38)
      ..lineTo(w * 0.58, h * 0.38)
      ..lineTo(w * 0.60, h * 0.54)
      ..lineTo(w * 0.54, h * 0.76)
      ..lineTo(w * 0.48, h * 0.72)
      ..lineTo(w * 0.45, h * 0.48)
      ..close();
    canvas.drawPath(afPath, landPaint);
    canvas.drawPath(afPath, coastPaint);

    // Asia
    final asPath = Path()
      ..moveTo(w * 0.56, h * 0.16)
      ..lineTo(w * 0.82, h * 0.14)
      ..lineTo(w * 0.86, h * 0.32)
      ..lineTo(w * 0.76, h * 0.50)
      ..lineTo(w * 0.66, h * 0.45)
      ..lineTo(w * 0.58, h * 0.32)
      ..close();
    canvas.drawPath(asPath, landPaint);
    canvas.drawPath(asPath, coastPaint);

    // Australia
    final auPath = Path()
      ..moveTo(w * 0.78, h * 0.62)
      ..lineTo(w * 0.88, h * 0.60)
      ..lineTo(w * 0.89, h * 0.76)
      ..lineTo(w * 0.80, h * 0.78)
      ..close();
    canvas.drawPath(auPath, landPaint);
    canvas.drawPath(auPath, coastPaint);
  }

  @override
  bool shouldRepaint(covariant _VintageMapPainter oldDelegate) =>
      oldDelegate.isDark != isDark || oldDelegate.selected != selected;
}
