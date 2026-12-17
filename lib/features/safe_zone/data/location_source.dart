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
  ///
  /// [precise] asks for the best fix the device can give (GPS, no cached
  /// position) and waits longer for it — used when setting Home.
  Future<LocationReading?> current({bool precise = false});

  /// Fixes as the phone moves, while the app is open. Errors end the stream.
  Stream<LocationReading> watch();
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
  Future<LocationAccess> requestAccess() async {
    try {
      // In a browser an ignored permission prompt never answers; stop waiting.
      return _map(await Geolocator.requestPermission().timeout(const Duration(seconds: 20)));
    } catch (error) {
      debugPrint('Location permission request failed: $error');
      return LocationAccess.denied;
    }
  }

  @override
  Future<void> openSettings() async {
    await Geolocator.openAppSettings();
  }

  @override
  Future<LocationReading?> current({bool precise = false}) async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      // For routine checks a recent fix is good enough and returns instantly.
      if (!kIsWeb && !precise) {
        final last = await Geolocator.getLastKnownPosition();
        if (last != null && DateTime.now().difference(last.timestamp) < const Duration(minutes: 2)) {
          return _reading(last);
        }
      }
      final limit = precise ? preciseTimeout : fixTimeout;
      final p = await Geolocator.getCurrentPosition(
        locationSettings: kIsWeb
            // Ask the browser for its best position and never a cached one:
            // a cached or low-accuracy fix can be a network guess kilometres off.
            ? WebSettings(
                accuracy: LocationAccuracy.best,
                maximumAge: precise ? Duration.zero : const Duration(minutes: 1),
                timeLimit: limit,
              )
            : LocationSettings(
                accuracy: precise ? LocationAccuracy.best : LocationAccuracy.high,
                timeLimit: limit,
              ),
      ).timeout(limit + const Duration(seconds: 2));
      return _reading(p);
    } catch (error) {
      debugPrint('Location fix failed: $error');
      return null;
    }
  }

  @override
  Stream<LocationReading> watch() => Geolocator.getPositionStream(
        locationSettings: kIsWeb
            ? WebSettings(accuracy: LocationAccuracy.high, distanceFilter: 15, maximumAge: const Duration(seconds: 30))
            : const LocationSettings(accuracy: LocationAccuracy.high, distanceFilter: 15),
      ).map(_reading);

  /// How long to wait for a fix before giving up.
  static const fixTimeout = Duration(seconds: 15);

  /// GPS can need longer for a precise first fix.
  static const preciseTimeout = Duration(seconds: 30);

  LocationReading _reading(Position p) =>
      LocationReading(latitude: p.latitude, longitude: p.longitude, accuracyMeters: p.accuracy, at: p.timestamp);
}
