import 'dart:math' as math;

import 'package:dementia_care/features/safe_zone/domain/geofence.dart';
import 'package:dementia_care/shared/models/models.dart';

enum MovementState { still, walking, travelling, unknown }

enum MovementDirection { awayFromHome, towardsHome, steady, unknown }

/// How much the caregiver should pay attention right now.
enum MovementAlert { calm, watch, act }

/// What the recent trail says about the patient's movement.
class MovementSummary {
  const MovementSummary({
    required this.state,
    required this.direction,
    required this.alert,
    required this.headline,
    this.speedMetersPerSecond,
    this.distanceTravelledMeters = 0,
    this.farthestMeters = 0,
    this.timeOutside = Duration.zero,
    this.lastSeen,
    this.stale = false,
  });

  final MovementState state;
  final MovementDirection direction;
  final MovementAlert alert;

  /// One plain sentence for the caregiver.
  final String headline;
  final double? speedMetersPerSecond;
  final double distanceTravelledMeters;

  /// Farthest distance from the safe-zone centre in the window.
  final double farthestMeters;
  final Duration timeOutside;
  final DateTime? lastSeen;

  /// No point for a while: the picture may be out of date.
  final bool stale;
}

/// Turns trail points (oldest first) into a movement summary.
///
/// GPS jitter is ignored: a step only counts as movement when it is longer
/// than the two fixes' accuracy. Speed comes from the last stretch of at least
/// a minute; direction from the change in distance from home over about the
/// last five minutes.
class MovementAnalyzer {
  const MovementAnalyzer({this.staleAfter = const Duration(minutes: 20)});

  final Duration staleAfter;

  static const double walkingFrom = 0.3; // m/s, below this: still
  static const double travellingFrom = 2.5; // m/s, ~9 km/h: faster than walking
  static const double directionThreshold = 40; // metres of change in distance from home

  MovementSummary analyze(List<TrailPoint> trail, SafeZoneConfig zone, DateTime now, {String name = 'They'}) {
    final points = trail.where((p) => p.accuracyMeters <= 100).toList()
      ..sort((a, b) => a.recordedAt.compareTo(b.recordedAt));
    if (points.isEmpty) {
      return const MovementSummary(
        state: MovementState.unknown,
        direction: MovementDirection.unknown,
        alert: MovementAlert.calm,
        headline: 'No movement recorded yet.',
      );
    }

    var travelled = 0.0;
    var farthest = 0.0;
    var outside = Duration.zero;
    for (var i = 0; i < points.length; i++) {
      final p = points[i];
      farthest = math.max(farthest, p.distanceMeters);
      if (i > 0) {
        final q = points[i - 1];
        final step = distanceMeters(q.latitude, q.longitude, p.latitude, p.longitude);
        if (step > math.max(15, math.max(q.accuracyMeters, p.accuracyMeters))) travelled += step;
        if (q.zoneStatus == ZoneStatus.outside.name) outside += p.recordedAt.difference(q.recordedAt);
      }
    }
    final last = points.last;
    final sinceLast = now.difference(last.recordedAt);
    if (last.zoneStatus == ZoneStatus.outside.name && !sinceLast.isNegative) outside += sinceLast;
    final stale = sinceLast > staleAfter;

    // Speed over the most recent stretch of at least a minute.
    double? speed;
    for (var i = points.length - 2; i >= 0; i--) {
      final seconds = last.recordedAt.difference(points[i].recordedAt).inSeconds;
      if (seconds >= 60) {
        final d = distanceMeters(points[i].latitude, points[i].longitude, last.latitude, last.longitude);
        final noise = math.max(points[i].accuracyMeters, last.accuracyMeters);
        speed = d <= noise ? 0 : d / seconds;
        break;
      }
    }
    // A phone that hasn't reported a move for a while is standing still.
    if (speed != null && sinceLast > const Duration(minutes: 12)) speed = 0;

    final state = stale || speed == null
        ? MovementState.unknown
        : speed < walkingFrom
            ? MovementState.still
            : speed < travellingFrom
                ? MovementState.walking
                : MovementState.travelling;

    // Direction relative to home over roughly the last five minutes.
    var direction = MovementDirection.unknown;
    final earlier = points.lastWhere(
      (p) => last.recordedAt.difference(p.recordedAt) >= const Duration(minutes: 5),
      orElse: () => points.first,
    );
    if (!identical(earlier, last) && !stale) {
      final change = last.distanceMeters - earlier.distanceMeters;
      direction = change > directionThreshold
          ? MovementDirection.awayFromHome
          : change < -directionThreshold
              ? MovementDirection.towardsHome
              : MovementDirection.steady;
    }

    final isOutside = last.zoneStatus == ZoneStatus.outside.name;
    final away = formatDistance(last.distanceMeters);
    final MovementAlert alert;
    final String headline;
    if (isOutside && (direction == MovementDirection.awayFromHome || state == MovementState.travelling)) {
      alert = MovementAlert.act;
      headline = state == MovementState.travelling
          ? '$name is outside the safe zone and moving fast (likely in a vehicle), $away from ${zone.label}. Call them now.'
          : '$name is outside the safe zone and moving away, $away from ${zone.label}. Call them now.';
    } else if (isOutside) {
      alert = MovementAlert.watch;
      headline = direction == MovementDirection.towardsHome
          ? '$name is outside the safe zone but heading back, $away from ${zone.label}.'
          : '$name is outside the safe zone, $away from ${zone.label}.';
    } else if (stale) {
      alert = MovementAlert.watch;
      headline = 'No update from $name\'s phone for ${_duration(sinceLast)}. The last position may be out of date.';
    } else {
      alert = MovementAlert.calm;
      headline = switch (state) {
        MovementState.still => '$name is inside the safe zone and staying put.',
        MovementState.walking => '$name is inside the safe zone, moving about.',
        MovementState.travelling => '$name is inside the safe zone but moving fast.',
        MovementState.unknown => '$name is inside the safe zone.',
      };
    }

    return MovementSummary(
      state: state,
      direction: direction,
      alert: alert,
      headline: headline,
      speedMetersPerSecond: speed,
      distanceTravelledMeters: travelled,
      farthestMeters: farthest,
      timeOutside: outside,
      lastSeen: last.recordedAt,
      stale: stale,
    );
  }

  static String _duration(Duration d) =>
      d.inHours >= 1 ? '${d.inHours} h ${d.inMinutes.remainder(60)} min' : '${d.inMinutes} min';
}
