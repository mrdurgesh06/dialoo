import 'dart:async';

import 'package:geolocator/geolocator.dart';

enum LocationFailure { servicesOff, denied, deniedForever, timeout, unknown }

class LocationResult {
  const LocationResult.ok(Position this.position) : failure = null;
  const LocationResult.fail(LocationFailure this.failure) : position = null;
  final Position? position;
  final LocationFailure? failure;
  bool get ok => position != null;
}

/// Wraps Geolocator so permission handling lives in ONE place and can be faked in tests.
/// Permission is requested only when a feature needs it (never at app start).
abstract class LocationService {
  Future<LocationResult> current({bool precise = true});
  Future<LocationPermission> permission();
  Future<bool> openAppSettings();
  Future<bool> openLocationSettings();
}

class GeolocatorLocationService implements LocationService {
  @override
  Future<LocationPermission> permission() => Geolocator.checkPermission();

  @override
  Future<bool> openAppSettings() => Geolocator.openAppSettings();

  @override
  Future<bool> openLocationSettings() => Geolocator.openLocationSettings();

  @override
  Future<LocationResult> current({bool precise = true}) async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return const LocationResult.fail(LocationFailure.servicesOff);
      var p = await Geolocator.checkPermission();
      if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
      if (p == LocationPermission.denied) return const LocationResult.fail(LocationFailure.denied);
      if (p == LocationPermission.deniedForever) return const LocationResult.fail(LocationFailure.deniedForever);
      try {
        final pos = await Geolocator.getCurrentPosition(
          locationSettings: LocationSettings(accuracy: precise ? LocationAccuracy.high : LocationAccuracy.medium, timeLimit: const Duration(seconds: 15)),
        );
        return LocationResult.ok(pos);
      } on TimeoutException {
        final last = await Geolocator.getLastKnownPosition();
        return last != null ? LocationResult.ok(last) : const LocationResult.fail(LocationFailure.timeout);
      }
    } catch (_) {
      return const LocationResult.fail(LocationFailure.unknown);
    }
  }
}
