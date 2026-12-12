import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

enum LocationFailureKind {
  serviceDisabled,
  permissionDenied,
  permissionDeniedForever,
  timeoutOrUnavailable,
}

class LocationFailure implements Exception {
  const LocationFailure(this.kind, this.message);
  final LocationFailureKind kind;
  final String message;

  @override
  String toString() => message;
}

class LocationService {
  Future<Position> getCurrentPosition({bool preferFresh = false}) async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw const LocationFailure(
        LocationFailureKind.serviceDisabled,
        'Location services (GPS) are turned off. Enable GPS to find study spots near you.',
      );
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        throw const LocationFailure(
          LocationFailureKind.permissionDenied,
          'Location permission was denied. Allow location access to calculate distances to nearby places.',
        );
      }
    }

    if (permission == LocationPermission.deniedForever) {
      throw const LocationFailure(
        LocationFailureKind.permissionDeniedForever,
        'Location permission is permanently denied. Enable it in App Settings to discover nearby places.',
      );
    }

    Position? lastKnown;
    try {
      lastKnown = await Geolocator.getLastKnownPosition();
    } catch (_) {
      lastKnown = null;
    }

    // Indoors, fused GPS updates can stall; reuse a recent fix immediately
    // unless the user explicitly forced a manual refresh.
    if (!preferFresh && lastKnown != null) {
      final age = DateTime.now().difference(lastKnown.timestamp);
      if (age.inMinutes <= 10) {
        return lastKnown;
      }
    }

    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 5),
        ),
      );
    } catch (_) {
      if (lastKnown != null) return lastKnown;
    }

    // Fallback to Android LocationManager directly if Google Play Services Fused
    // provider hangs or rejects the request on device.
    if (defaultTargetPlatform == TargetPlatform.android) {
      try {
        return await Geolocator.getCurrentPosition(
          locationSettings: AndroidSettings(
            accuracy: LocationAccuracy.low,
            forceLocationManager: true,
            timeLimit: const Duration(seconds: 5),
          ),
        );
      } catch (_) {}
    }

    try {
      final fallbackLastKnown = await Geolocator.getLastKnownPosition();
      if (fallbackLastKnown != null) return fallbackLastKnown;
    } catch (_) {}

    throw const LocationFailure(
      LocationFailureKind.timeoutOrUnavailable,
      'Could not get a GPS fix in time. Move near a window or retry.',
    );
  }

  Future<void> openLocationSettings() => Geolocator.openLocationSettings();

  Future<void> openAppSettings() => Geolocator.openAppSettings();
}
