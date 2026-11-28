class MapPlace {
  const MapPlace({
    required this.name,
    required this.latitude,
    required this.longitude,
    this.address,
    this.city,
    this.country,
    this.category,
    this.osmId,
  });

  final String name;
  final double latitude;
  final double longitude;
  final String? address;
  final String? city;
  final String? country;
  final String? category;
  final String? osmId;

  String get displayName {
    if (name.isNotEmpty) return name;
    if (city != null) return city!;
    if (address != null) return address!;
    return '$latitude, $longitude';
  }

  String get subtitle {
    final parts = <String>[];
    if (address != null && address!.isNotEmpty && address != name) parts.add(address!);
    if (city != null && city!.isNotEmpty && city != name) parts.add(city!);
    if (country != null && country!.isNotEmpty) parts.add(country!);
    return parts.join(', ');
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'latitude': latitude,
      'longitude': longitude,
      'address': address,
      'city': city,
      'country': country,
      'category': category,
      'osmId': osmId,
    };
  }

  factory MapPlace.fromMap(Map<String, dynamic> map) {
    return MapPlace(
      name: map['name'] as String? ?? '',
      latitude: (map['latitude'] as num).toDouble(),
      longitude: (map['longitude'] as num).toDouble(),
      address: map['address'] as String?,
      city: map['city'] as String?,
      country: map['country'] as String?,
      category: map['category'] as String?,
      osmId: map['osmId'] as String?,
    );
  }
}
