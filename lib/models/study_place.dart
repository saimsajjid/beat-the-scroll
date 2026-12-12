import '../core/haversine.dart';

enum StudyPlaceCategory {
  all('All'),
  library('Library'),
  studyCentre('Study Centre'),
  cafe('Cafe');

  const StudyPlaceCategory(this.label);
  final String label;

  static StudyPlaceCategory fromKey(String? value) {
    switch (value) {
      case 'library':
        return StudyPlaceCategory.library;
      case 'studyCentre':
      case 'study_centre':
        return StudyPlaceCategory.studyCentre;
      case 'cafe':
        return StudyPlaceCategory.cafe;
      default:
        return StudyPlaceCategory.studyCentre;
    }
  }
}

class StudyPlace {
  const StudyPlace({
    required this.id,
    required this.name,
    required this.category,
    required this.address,
    required this.lat,
    required this.lon,
    required this.distanceKm,
    this.openingHours,
    this.phone,
    this.website,
    this.hasWifi = false,
  });

  final String id;
  final String name;
  final StudyPlaceCategory category;
  final String address;
  final double lat;
  final double lon;
  final double distanceKm;
  final String? openingHours;
  final String? phone;
  final String? website;
  final bool hasWifi;

  StudyPlace copyWith({double? distanceKm}) {
    return StudyPlace(
      id: id,
      name: name,
      category: category,
      address: address,
      lat: lat,
      lon: lon,
      distanceKm: distanceKm ?? this.distanceKm,
      openingHours: openingHours,
      phone: phone,
      website: website,
      hasWifi: hasWifi,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'category': category.name,
      'address': address,
      'lat': lat,
      'lon': lon,
      'distanceKm': distanceKm,
      'openingHours': openingHours,
      'phone': phone,
      'website': website,
      'hasWifi': hasWifi,
    };
  }

  factory StudyPlace.fromMap(
    Map<String, dynamic> map, {
    double? userLat,
    double? userLon,
  }) {
    final lat = (map['lat'] as num?)?.toDouble() ?? 0.0;
    final lon = (map['lon'] as num?)?.toDouble() ?? 0.0;
    final computedDistance = (userLat != null && userLon != null)
        ? calculateHaversineKm(
            startLat: userLat,
            startLon: userLon,
            endLat: lat,
            endLon: lon,
          )
        : (map['distanceKm'] as num?)?.toDouble() ?? 0.0;

    return StudyPlace(
      id: (map['id'] as String?) ?? '',
      name: (map['name'] as String?) ?? 'Study Spot',
      category: StudyPlaceCategory.fromKey(map['category'] as String?),
      address: (map['address'] as String?) ?? 'Address unavailable',
      lat: lat,
      lon: lon,
      distanceKm: computedDistance,
      openingHours: map['openingHours'] as String?,
      phone: map['phone'] as String?,
      website: map['website'] as String?,
      hasWifi: (map['hasWifi'] as bool?) ?? false,
    );
  }

  static StudyPlace? fromOverpassElement(
    Map<String, dynamic> element, {
    required double userLat,
    required double userLon,
  }) {
    final tags = element['tags'] as Map<String, dynamic>?;
    if (tags == null) return null;

    final rawName = (tags['name'] as String?)?.trim();
    if (rawName == null || rawName.isEmpty) return null;

    final center = element['center'] as Map<String, dynamic>?;
    final lat = (element['lat'] as num?)?.toDouble() ??
        (center?['lat'] as num?)?.toDouble();
    final lon = (element['lon'] as num?)?.toDouble() ??
        (center?['lon'] as num?)?.toDouble();
    if (lat == null || lon == null) return null;

    final amenity = (tags['amenity'] as String?) ?? '';
    final office = (tags['office'] as String?) ?? '';
    final StudyPlaceCategory category;
    if (amenity == 'library') {
      category = StudyPlaceCategory.library;
    } else if (amenity == 'cafe') {
      category = StudyPlaceCategory.cafe;
    } else if (amenity == 'coworking_space' ||
        amenity == 'community_centre' ||
        office == 'coworking' ||
        amenity == 'university' ||
        amenity == 'college') {
      category = StudyPlaceCategory.studyCentre;
    } else {
      category = StudyPlaceCategory.studyCentre;
    }

    final addressParts = <String>[
      if ((tags['addr:housenumber'] as String?)?.trim().isNotEmpty ?? false)
        tags['addr:housenumber'].toString().trim(),
      if ((tags['addr:street'] as String?)?.trim().isNotEmpty ?? false)
        tags['addr:street'].toString().trim(),
      if ((tags['addr:suburb'] as String?)?.trim().isNotEmpty ?? false)
        tags['addr:suburb'].toString().trim(),
      if ((tags['addr:city'] as String?)?.trim().isNotEmpty ?? false)
        tags['addr:city'].toString().trim(),
    ];

    final fullAddress = addressParts.isNotEmpty
        ? addressParts.join(', ')
        : ((tags['addr:full'] as String?)?.trim().isNotEmpty ?? false)
            ? tags['addr:full'].toString().trim()
            : 'Nearby ${category.label.toLowerCase()}';

    final internet = (tags['internet_access'] as String?)?.toLowerCase();
    final hasWifi =
        internet == 'wlan' || internet == 'yes' || internet == 'wifi';

    final type = (element['type'] as String?) ?? 'node';
    final idNum = element['id']?.toString() ?? rawName.hashCode.toString();

    return StudyPlace(
      id: '${type}_$idNum',
      name: rawName,
      category: category,
      address: fullAddress,
      lat: lat,
      lon: lon,
      distanceKm: calculateHaversineKm(
        startLat: userLat,
        startLon: userLon,
        endLat: lat,
        endLon: lon,
      ),
      openingHours: (tags['opening_hours'] as String?)?.trim(),
      phone: ((tags['phone'] ?? tags['contact:phone']) as String?)?.trim(),
      website:
          ((tags['website'] ?? tags['contact:website']) as String?)?.trim(),
      hasWifi: hasWifi,
    );
  }

  static StudyPlace? fromPhotonFeature(
    Map<String, dynamic> feature, {
    required double userLat,
    required double userLon,
    StudyPlaceCategory? fallbackCategory,
  }) {
    final props = feature['properties'] as Map<String, dynamic>?;
    final geom = feature['geometry'] as Map<String, dynamic>?;
    final coords = geom?['coordinates'] as List<dynamic>?;
    if (props == null || coords == null || coords.length < 2) return null;

    final osmKey = (props['osm_key'] as String?) ?? '';
    final osmValue = (props['osm_value'] as String?) ?? '';
    if (osmKey == 'highway' || osmKey == 'natural' || osmKey == 'waterway') {
      return null;
    }

    final rawName = (props['name'] as String?)?.trim();
    if (rawName == null || rawName.isEmpty) return null;

    final lon = (coords[0] as num?)?.toDouble();
    final lat = (coords[1] as num?)?.toDouble();
    if (lat == null || lon == null) return null;

    final distanceKm = calculateHaversineKm(
      startLat: userLat,
      startLon: userLon,
      endLat: lat,
      endLon: lon,
    );
    if (distanceKm > 30.0) return null;

    final StudyPlaceCategory category;
    if (osmValue == 'library') {
      category = StudyPlaceCategory.library;
    } else if (osmValue == 'cafe') {
      category = StudyPlaceCategory.cafe;
    } else if (osmValue == 'coworking_space' ||
        osmValue == 'community_centre' ||
        osmValue == 'university' ||
        osmValue == 'college' ||
        osmValue == 'coworking') {
      category = StudyPlaceCategory.studyCentre;
    } else if (fallbackCategory != null &&
        fallbackCategory != StudyPlaceCategory.all) {
      category = fallbackCategory;
    } else {
      category = StudyPlaceCategory.studyCentre;
    }

    final addressParts = <String>[
      if ((props['housenumber'] as String?)?.trim().isNotEmpty ?? false)
        props['housenumber'].toString().trim(),
      if ((props['street'] as String?)?.trim().isNotEmpty ?? false)
        props['street'].toString().trim(),
      if ((props['city'] as String?)?.trim().isNotEmpty ?? false)
        props['city'].toString().trim(),
    ];

    final fullAddress = addressParts.isNotEmpty
        ? addressParts.join(', ')
        : 'Nearby ${category.label.toLowerCase()}';

    final osmType = (props['osm_type'] as String?) ?? 'N';
    final osmId = props['osm_id']?.toString() ?? rawName.hashCode.toString();

    return StudyPlace(
      id: 'osm_${osmType}_$osmId',
      name: rawName,
      category: category,
      address: fullAddress,
      lat: lat,
      lon: lon,
      distanceKm: distanceKm,
    );
  }

  static StudyPlace? fromNominatimJson(
    Map<String, dynamic> item, {
    required double userLat,
    required double userLon,
    required StudyPlaceCategory fallbackCategory,
  }) {
    final rawName = (item['name'] as String?)?.trim();
    final displayName = (item['display_name'] as String?)?.trim() ?? '';
    final title = (rawName != null && rawName.isNotEmpty)
        ? rawName
        : displayName.split(',').first.trim();
    if (title.isEmpty) return null;

    final lat = double.tryParse((item['lat'] ?? '').toString());
    final lon = double.tryParse((item['lon'] ?? '').toString());
    if (lat == null || lon == null) return null;

    final type = (item['type'] as String?) ?? '';
    final StudyPlaceCategory category;
    if (type == 'library') {
      category = StudyPlaceCategory.library;
    } else if (type == 'cafe') {
      category = StudyPlaceCategory.cafe;
    } else if (type == 'university' ||
        type == 'college' ||
        type == 'coworking_space' ||
        type == 'community_centre') {
      category = StudyPlaceCategory.studyCentre;
    } else {
      category = fallbackCategory == StudyPlaceCategory.all
          ? StudyPlaceCategory.studyCentre
          : fallbackCategory;
    }

    final address = item['address'] as Map<String, dynamic>?;
    final parts = <String>[
      if ((address?['road'] as String?)?.trim().isNotEmpty ?? false)
        address!['road'].toString().trim(),
      if ((address?['suburb'] as String?)?.trim().isNotEmpty ?? false)
        address!['suburb'].toString().trim(),
      if ((address?['city'] as String?)?.trim().isNotEmpty ?? false)
        address!['city'].toString().trim(),
    ];

    final fullAddress = parts.isNotEmpty
        ? parts.join(', ')
        : (displayName.isNotEmpty
            ? displayName
            : 'Nearby ${category.label.toLowerCase()}');

    final placeId = item['place_id']?.toString() ?? title.hashCode.toString();

    return StudyPlace(
      id: 'nom_$placeId',
      name: title,
      category: category,
      address: fullAddress,
      lat: lat,
      lon: lon,
      distanceKm: calculateHaversineKm(
        startLat: userLat,
        startLon: userLon,
        endLat: lat,
        endLon: lon,
      ),
    );
  }
}
