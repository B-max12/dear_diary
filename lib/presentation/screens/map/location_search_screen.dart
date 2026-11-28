import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../domain/entities/maps/map_place.dart';
import '../../providers/map_providers.dart';

class LocationSearchScreen extends ConsumerStatefulWidget {
  const LocationSearchScreen({super.key});

  @override
  ConsumerState<LocationSearchScreen> createState() => _LocationSearchScreenState();
}

class _LocationSearchScreenState extends ConsumerState<LocationSearchScreen> {
  final _searchController = TextEditingController();
  Timer? _debounceTimer;

  @override
  void dispose() {
    _searchController.dispose();
    _debounceTimer?.cancel();
    super.dispose();
  }

  void _onSearchChanged(String query) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 350), () {
      ref.read(mapSearchQueryProvider.notifier).state = query;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final resultsAsync = ref.watch(mapSearchResultsProvider);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        titleSpacing: 0,
        title: Padding(
          padding: const EdgeInsets.only(right: 16),
          child: TextField(
            controller: _searchController,
            autofocus: true,
            decoration: InputDecoration(
              hintText: 'Search city, address, or landmark...',
              hintStyle: const TextStyle(fontSize: 15),
              border: InputBorder.none,
              suffixIcon: _searchController.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear, size: 20),
                      onPressed: () {
                        _searchController.clear();
                        _onSearchChanged('');
                        setState(() {});
                      },
                    )
                  : null,
            ),
            onChanged: (val) {
              _onSearchChanged(val);
              setState(() {});
            },
          ),
        ),
      ),
      body: Column(
        children: [
          // Current location shortcut
          ListTile(
            leading: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFF4285F4).withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.my_location_rounded,
                color: Color(0xFF4285F4),
                size: 20,
              ),
            ),
            title: const Text(
              'Your Current Location',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: const Text('Use GPS coordinates'),
            onTap: () async {
              final pos = await ref.read(userLocationProvider.future);
              if (!mounted || pos == null) return;
              final place = MapPlace(
                name: 'My Location',
                latitude: pos.latitude,
                longitude: pos.longitude,
              );
              ref.read(selectedMapPlaceProvider.notifier).state = place;
              if (!context.mounted) return;
              Navigator.of(context).pop(place);
            },
          ),
          const Divider(height: 1),

          // Search results list
          Expanded(
            child: resultsAsync.when(
              data: (places) {
                if (_searchController.text.trim().isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.search_rounded,
                          size: 54,
                          color: theme.colorScheme.outline.withValues(alpha: 0.4),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Type any destination worldwide',
                          style: TextStyle(color: theme.colorScheme.outline),
                        ),
                      ],
                    ),
                  );
                }

                if (places.isEmpty) {
                  return const Center(
                    child: Text(
                      'No matching locations found.',
                      style: TextStyle(color: Colors.grey),
                    ),
                  );
                }

                return ListView.separated(
                  itemCount: places.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final place = places[index];
                    return ListTile(
                      leading: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: (isDark ? Colors.white12 : Colors.black.withValues(alpha: 0.06)),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.place_outlined, size: 20),
                      ),
                      title: Text(
                        place.displayName,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: place.subtitle.isNotEmpty
                          ? Text(
                              place.subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12),
                            )
                          : null,
                      onTap: () {
                        ref.read(selectedMapPlaceProvider.notifier).state = place;
                        Navigator.of(context).pop(place);
                      },
                    );
                  },
                );
              },
              loading: () => const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: CircularProgressIndicator(),
                ),
              ),
              error: (e, _) => Center(
                child: Text('Search failed: $e', style: const TextStyle(color: Colors.red)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
