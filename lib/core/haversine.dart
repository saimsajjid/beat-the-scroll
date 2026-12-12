import 'dart:math';

/// Calculates great-circle distance between two coordinates in kilometers
/// using the Haversine formula.
double calculateHaversineKm({
  required double startLat,
  required double startLon,
  required double endLat,
  required double endLon,
}) {
  const earthRadiusKm = 6371.0;
  final dLat = _degToRad(endLat - startLat);
  final dLon = _degToRad(endLon - startLon);

  final a = sin(dLat / 2) * sin(dLat / 2) +
      cos(_degToRad(startLat)) *
          cos(_degToRad(endLat)) *
          sin(dLon / 2) *
          sin(dLon / 2);

  final c = 2 * atan2(sqrt(a), sqrt(1 - a));
  return earthRadiusKm * c;
}

double _degToRad(double deg) => deg * (pi / 180.0);

String formatDistanceKm(double km) {
  if (km < 1.0) {
    final meters = (km * 1000).round();
    return '$meters m';
  }
  return '${km.toStringAsFixed(1)} km';
}
