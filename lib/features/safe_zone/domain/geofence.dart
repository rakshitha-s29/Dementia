import 'dart:math' as math;

import 'package:dementia_care/shared/models/models.dart';

/// One location fix from the patient's phone.
class LocationReading {
  const LocationReading({
    required this.latitude,
    required this.longitude,
    required this.accuracyMeters,
    required this.at,
  });

  final double latitude;
  final double longitude;

  /// Horizontal accuracy radius reported by the phone (68% confidence).
  final double accuracyMeters;
  final DateTime at;
}

enum ZoneStatus { inside, outside, uncertain, unknown }

ZoneStatus zoneStatusFromName(String? name) =>
    ZoneStatus.values.where((s) => s.name == name).firstOrNull ?? ZoneStatus.unknown;

/// Great-circle distance in metres (haversine).
double distanceMeters(double lat1, double lon1, double lat2, double lon2) {
  const earthRadius = 6371000.0;
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(lat2 - lat1);
  final dLon = rad(lon2 - lon1);
  final a = math.pow(math.sin(dLat / 2), 2) +
      math.cos(rad(lat1)) * math.cos(rad(lat2)) * math.pow(math.sin(dLon / 2), 2);
  return earthRadius * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
}

/// Decides inside / outside while avoiding false alarms from GPS noise:
///
/// * A fix too imprecise to judge (accuracy worse than the zone itself, or
///   100 m) is "uncertain" and never changes the state.
/// * Leaving requires being clearly past the edge: distance minus the fix's
///   accuracy must exceed radius + margin.
/// * Coming back requires being clearly inside (radius − margin), so a
///   patient standing near the edge doesn't trigger alert after alert.
class GeofenceEvaluator {
  const GeofenceEvaluator();

  double marginFor(SafeZoneConfig zone) => math.max(25, zone.radiusMeters * 0.1);

  ZoneStatus evaluate(SafeZoneConfig zone, LocationReading reading, ZoneStatus previous) {
    if (reading.accuracyMeters > math.max(100, zone.radiusMeters)) return ZoneStatus.uncertain;
    final d = distanceMeters(zone.centerLatitude, zone.centerLongitude, reading.latitude, reading.longitude);
    final margin = marginFor(zone);
    if (previous == ZoneStatus.outside) {
      return d <= zone.radiusMeters - margin ? ZoneStatus.inside : ZoneStatus.outside;
    }
    return d - reading.accuracyMeters > zone.radiusMeters + margin ? ZoneStatus.outside : ZoneStatus.inside;
  }
}

/// What a single check found.
class GeofenceCheck {
  const GeofenceCheck({
    required this.status,
    required this.previous,
    required this.distance,
  });

  /// The new state to store (an uncertain fix keeps the previous state).
  final ZoneStatus status;
  final ZoneStatus previous;
  final double distance;

  bool get leftZone => status == ZoneStatus.outside && previous != ZoneStatus.outside;
  bool get returned => status == ZoneStatus.inside && previous == ZoneStatus.outside;
}

GeofenceCheck checkReading(
  SafeZoneConfig zone,
  LocationReading reading,
  ZoneStatus previous, {
  GeofenceEvaluator evaluator = const GeofenceEvaluator(),
}) {
  final raw = evaluator.evaluate(zone, reading, previous);
  final distance = distanceMeters(zone.centerLatitude, zone.centerLongitude, reading.latitude, reading.longitude);
  // Uncertain fixes are recorded as such only if there's nothing better known.
  final status = raw == ZoneStatus.uncertain
      ? (previous == ZoneStatus.unknown ? ZoneStatus.uncertain : previous)
      : raw;
  return GeofenceCheck(status: status, previous: previous, distance: distance);
}

/// Human-friendly distance ("350 m", "1.2 km").
String formatDistance(double meters) =>
    meters < 1000 ? '${meters.round()} m' : '${(meters / 1000).toStringAsFixed(1)} km';

/// Whether the caregiver may move Home right now.
enum HomeLock {
  /// No home yet, or the patient's phone has not reported a location yet.
  setup,

  /// The patient's latest location is inside the safe zone: Home can move.
  open,

  /// The patient is outside the safe zone: Home is locked.
  patientOutside,

  /// The latest location is too old or too rough to tell: Home is locked.
  noRecentFix,
}

/// The patient's latest location must be this recent to unlock Home.
const Duration homeUnlockFreshness = Duration(minutes: 30);

/// Home can only be moved while the patient is known to be inside the zone,
/// so a wrong tap or a wrong location can't shift the safe zone away from them.
HomeLock homeLock(SafeZoneConfig? zone, PatientLocationStatus? status, DateTime now) {
  if (zone == null) return HomeLock.setup;
  final lat = status?.latitude, lng = status?.longitude, at = status?.checkedAt;
  if (lat == null || lng == null || at == null) return HomeLock.setup;
  if (now.difference(at) > homeUnlockFreshness || (status!.accuracyMeters ?? 0) > maxUsableAccuracyMeters) {
    return HomeLock.noRecentFix;
  }
  final d = distanceMeters(lat, lng, zone.centerLatitude, zone.centerLongitude);
  return d <= zone.radiusMeters ? HomeLock.open : HomeLock.patientOutside;
}

/// Fixes rougher than this can't say which side of the boundary someone is.
const double maxUsableAccuracyMeters = 100;
