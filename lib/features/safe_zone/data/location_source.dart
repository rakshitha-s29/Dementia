import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:dementia_care/features/safe_zone/domain/geofence.dart';

/// always | whileInUse | denied | unknown — stored as a string in Firestore.
enum LocationAccess { always, whileInUse, denied, unknown }

/// The phone's location, abstracted so tests don't need GPS.
abstract class LocationSource {
  Future<LocationAccess> access();

  /// Shows the system permission prompt (while-in-use).
  Future<LocationAccess> requestAccess();

  /// Opens app settings so the user can pick "Allow all the time".
  Future<void> openSettings();

  /// A fresh fix, or null when location is off or unavailable.
  Future<LocationReading?> current();
}

class GeolocatorLocationSource implements LocationSource {
  const GeolocatorLocationSource();

  LocationAccess _map(LocationPermission p) => switch (p) {
        LocationPermission.always => LocationAccess.always,
        LocationPermission.whileInUse => LocationAccess.whileInUse,
        LocationPermission.denied || LocationPermission.deniedForever => LocationAccess.denied,
        _ => LocationAccess.unknown,
      };

  @override
  Future<LocationAccess> access() async => _map(await Geolocator.checkPermission());

  @override
  Future<LocationAccess> requestAccess() async => _map(await Geolocator.requestPermission());

  @override
  Future<void> openSettings() async {
    await Geolocator.openAppSettings();
  }

  @override
  Future<LocationReading?> current() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          // Balanced accuracy saves battery; ~100 m is enough for a safe zone.
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 30),
        ),
      );
      return LocationReading(latitude: p.latitude, longitude: p.longitude, accuracyMeters: p.accuracy, at: p.timestamp);
    } catch (error) {
      debugPrint('Location fix failed: $error');
      return null;
    }
  }
}
