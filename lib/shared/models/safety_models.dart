import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dementia_care/shared/models/firestore_model_helper.dart';

/// Phone-based geofence safe-zone configuration in `safeZone/{patientId}`.
class SafeZoneConfig {
  const SafeZoneConfig({
    required this.patientId,
    required this.configuredByCaregiverUid,
    required this.centerLatitude,
    required this.centerLongitude,
    required this.radiusMeters,
    required this.isEnabled,
    required this.updatedAt,
    this.label = 'Home Safe Zone',
  });

  final String patientId;
  final String configuredByCaregiverUid;
  final double centerLatitude;
  final double centerLongitude;
  final double radiusMeters;
  final bool isEnabled;
  final String label;
  final DateTime updatedAt;

  factory SafeZoneConfig.fromMap(Map<String, dynamic> map, {String? id}) {
    return SafeZoneConfig(
      patientId: id ?? (map['patientId'] as String? ?? ''),
      configuredByCaregiverUid:
          map['configuredByCaregiverUid'] as String? ?? '',
      centerLatitude: (map['centerLatitude'] as num?)?.toDouble() ?? 0.0,
      centerLongitude: (map['centerLongitude'] as num?)?.toDouble() ?? 0.0,
      radiusMeters: (map['radiusMeters'] as num?)?.toDouble() ?? 200.0,
      isEnabled: map['isEnabled'] as bool? ?? false,
      label: map['label'] as String? ?? 'Home Safe Zone',
      updatedAt: FirestoreModelHelper.parseDateTime(map['updatedAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'patientId': patientId,
      'configuredByCaregiverUid': configuredByCaregiverUid,
      'centerLatitude': centerLatitude,
      'centerLongitude': centerLongitude,
      'radiusMeters': radiusMeters,
      'isEnabled': isEnabled,
      'label': label,
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }
}

/// Safe-zone boundary event in `locationEvents/{eventId}` (written only when
/// the patient leaves or comes back, not for every check).
class LocationEvent {
  const LocationEvent({
    required this.eventId,
    required this.patientId,
    required this.latitude,
    required this.longitude,
    required this.distanceMeters,
    required this.isInsideSafeZone,
    required this.recordedAt,
    required this.idempotencyKey,
    this.eventType = 'check',
    this.accuracyMeters,
  });

  /// exit | return | check
  final String eventType;
  final double? accuracyMeters;

  final String eventId;
  final String patientId;
  final double latitude;
  final double longitude;
  final double distanceMeters;
  final bool isInsideSafeZone;
  final DateTime recordedAt;
  final String idempotencyKey;

  factory LocationEvent.fromMap(Map<String, dynamic> map, {String? id}) {
    return LocationEvent(
      eventId: id ?? (map['eventId'] as String? ?? ''),
      patientId: map['patientId'] as String? ?? '',
      latitude: (map['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (map['longitude'] as num?)?.toDouble() ?? 0.0,
      distanceMeters: (map['distanceMeters'] as num?)?.toDouble() ?? 0.0,
      isInsideSafeZone: map['isInsideSafeZone'] as bool? ?? true,
      recordedAt: FirestoreModelHelper.parseDateTime(map['recordedAt']),
      idempotencyKey: map['idempotencyKey'] as String? ?? '',
      eventType: map['eventType'] as String? ?? 'check',
      accuracyMeters: (map['accuracyMeters'] as num?)?.toDouble(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'eventId': eventId,
      'patientId': patientId,
      'latitude': latitude,
      'longitude': longitude,
      'distanceMeters': distanceMeters,
      'isInsideSafeZone': isInsideSafeZone,
      'recordedAt': Timestamp.fromDate(recordedAt),
      'idempotencyKey': idempotencyKey,
      'eventType': eventType,
      'accuracyMeters': accuracyMeters,
    };
  }
}

/// The patient phone's latest safe-zone check and location-sharing consent,
/// in `patientLocations/{patientId}`. Only the patient's own phone writes it.
class PatientLocationStatus {
  const PatientLocationStatus({
    required this.patientId,
    required this.consentGiven,
    required this.sharingEnabled,
    required this.permission,
    required this.updatedAt,
    this.consentAt,
    this.latitude,
    this.longitude,
    this.accuracyMeters,
    this.distanceMeters,
    this.zoneStatus = 'unknown',
    this.checkedAt,
    this.trailAt,
  });

  final String patientId;

  /// When the last point was added to the movement trail.
  final DateTime? trailAt;

  /// The patient agreed on their own phone to share location with caregivers.
  final bool consentGiven;
  final DateTime? consentAt;

  /// The patient can pause sharing at any time from their Profile.
  final bool sharingEnabled;

  /// always | whileInUse | denied | unknown (from the patient's phone).
  final String permission;
  final double? latitude;
  final double? longitude;
  final double? accuracyMeters;
  final double? distanceMeters;

  /// inside | outside | uncertain | unknown
  final String zoneStatus;
  final DateTime? checkedAt;
  final DateTime updatedAt;

  bool get isActive => consentGiven && sharingEnabled && permission != 'denied';

  PatientLocationStatus copyWith({
    bool? consentGiven,
    DateTime? consentAt,
    bool? sharingEnabled,
    String? permission,
    double? latitude,
    double? longitude,
    double? accuracyMeters,
    double? distanceMeters,
    String? zoneStatus,
    DateTime? checkedAt,
    DateTime? trailAt,
    required DateTime updatedAt,
  }) =>
      PatientLocationStatus(
        patientId: patientId,
        consentGiven: consentGiven ?? this.consentGiven,
        consentAt: consentAt ?? this.consentAt,
        sharingEnabled: sharingEnabled ?? this.sharingEnabled,
        permission: permission ?? this.permission,
        latitude: latitude ?? this.latitude,
        longitude: longitude ?? this.longitude,
        accuracyMeters: accuracyMeters ?? this.accuracyMeters,
        distanceMeters: distanceMeters ?? this.distanceMeters,
        zoneStatus: zoneStatus ?? this.zoneStatus,
        checkedAt: checkedAt ?? this.checkedAt,
        trailAt: trailAt ?? this.trailAt,
        updatedAt: updatedAt,
      );

  factory PatientLocationStatus.fromMap(Map<String, dynamic> map, {String? id}) {
    return PatientLocationStatus(
      patientId: id ?? (map['patientId'] as String? ?? ''),
      consentGiven: map['consentGiven'] as bool? ?? false,
      consentAt: FirestoreModelHelper.parseNullableDateTime(map['consentAt']),
      sharingEnabled: map['sharingEnabled'] as bool? ?? false,
      permission: map['permission'] as String? ?? 'unknown',
      latitude: (map['latitude'] as num?)?.toDouble(),
      longitude: (map['longitude'] as num?)?.toDouble(),
      accuracyMeters: (map['accuracyMeters'] as num?)?.toDouble(),
      distanceMeters: (map['distanceMeters'] as num?)?.toDouble(),
      zoneStatus: map['zoneStatus'] as String? ?? 'unknown',
      checkedAt: FirestoreModelHelper.parseNullableDateTime(map['checkedAt']),
      trailAt: FirestoreModelHelper.parseNullableDateTime(map['trailAt']),
      updatedAt: FirestoreModelHelper.parseDateTime(map['updatedAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'patientId': patientId,
      'consentGiven': consentGiven,
      'consentAt': consentAt != null ? Timestamp.fromDate(consentAt!) : null,
      'sharingEnabled': sharingEnabled,
      'permission': permission,
      'latitude': latitude,
      'longitude': longitude,
      'accuracyMeters': accuracyMeters,
      'distanceMeters': distanceMeters,
      'zoneStatus': zoneStatus,
      'checkedAt': checkedAt != null ? Timestamp.fromDate(checkedAt!) : null,
      'trailAt': trailAt != null ? Timestamp.fromDate(trailAt!) : null,
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }
}

/// User notification record in `notifications/{notificationId}`.
class AppNotification {
  const AppNotification({
    required this.notificationId,
    required this.recipientUid,
    required this.patientId,
    required this.type,
    required this.title,
    required this.body,
    required this.createdAt,
    this.isRead = false,
  });

  final String notificationId;
  final String recipientUid;
  final String patientId;
  final String type; // missed_activity | assistance_request | safe_zone_exit | schedule_update | appointment
  final String title;
  final String body;
  final bool isRead;
  final DateTime createdAt;

  factory AppNotification.fromMap(Map<String, dynamic> map, {String? id}) {
    return AppNotification(
      notificationId: id ?? (map['notificationId'] as String? ?? ''),
      recipientUid: map['recipientUid'] as String? ?? '',
      patientId: map['patientId'] as String? ?? '',
      type: map['type'] as String? ?? 'schedule_update',
      title: map['title'] as String? ?? '',
      body: map['body'] as String? ?? '',
      isRead: map['isRead'] as bool? ?? false,
      createdAt: FirestoreModelHelper.parseDateTime(map['createdAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'notificationId': notificationId,
      'recipientUid': recipientUid,
      'patientId': patientId,
      'type': type,
      'title': title,
      'body': body,
      'isRead': isRead,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}

/// One point of the patient's movement trail (patient phone → caregivers).
class TrailPoint {
  const TrailPoint({
    required this.pointId,
    required this.patientId,
    required this.latitude,
    required this.longitude,
    required this.accuracyMeters,
    required this.distanceMeters,
    required this.zoneStatus,
    required this.recordedAt,
  });

  final String pointId;
  final String patientId;
  final double latitude;
  final double longitude;
  final double accuracyMeters;

  /// Distance from the safe-zone centre.
  final double distanceMeters;

  /// inside | outside | uncertain | unknown, as decided on the phone.
  final String zoneStatus;
  final DateTime recordedAt;

  factory TrailPoint.fromMap(Map<String, dynamic> map, {String? id}) => TrailPoint(
        pointId: id ?? (map['pointId'] as String? ?? ''),
        patientId: map['patientId'] as String? ?? '',
        latitude: (map['latitude'] as num?)?.toDouble() ?? 0,
        longitude: (map['longitude'] as num?)?.toDouble() ?? 0,
        accuracyMeters: (map['accuracyMeters'] as num?)?.toDouble() ?? 0,
        distanceMeters: (map['distanceMeters'] as num?)?.toDouble() ?? 0,
        zoneStatus: map['zoneStatus'] as String? ?? 'unknown',
        recordedAt: FirestoreModelHelper.parseDateTime(map['recordedAt']),
      );

  Map<String, dynamic> toMap() => {
        'pointId': pointId,
        'patientId': patientId,
        'latitude': latitude,
        'longitude': longitude,
        'accuracyMeters': accuracyMeters,
        'distanceMeters': distanceMeters,
        'zoneStatus': zoneStatus,
        'recordedAt': Timestamp.fromDate(recordedAt),
      };
}
