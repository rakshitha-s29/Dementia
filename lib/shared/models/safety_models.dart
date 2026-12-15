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

/// Recorded safe-zone location check or boundary event in `locationEvents/{eventId}`.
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
  });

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
