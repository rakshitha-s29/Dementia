import 'package:dementia_care/core/constants/firestore_collections.dart';
import 'package:dementia_care/core/services/offline_write.dart';
import 'package:dementia_care/features/safe_zone/data/location_source.dart';
import 'package:dementia_care/features/safe_zone/data/safe_zone_repository.dart';
import 'package:dementia_care/features/safe_zone/domain/geofence.dart';
import 'package:dementia_care/shared/models/models.dart';

enum CheckOutcome { notConfigured, monitoringOff, noConsent, noLocation, checked }

/// Runs one safe-zone check on the patient's phone: get a fix, compare it with
/// the zone, store the latest status, and on leaving / returning record an
/// event and alert every linked caregiver. Used both while the app is open
/// and by the background task.
class SafeZoneMonitor {
  SafeZoneMonitor({required this.repo, required this.location, DateTime Function()? clock})
      : _now = clock ?? DateTime.now;

  final SafeZoneRepository repo;
  final LocationSource location;
  final DateTime Function() _now;

  Future<CheckOutcome> checkOnce(PatientProfile patient) async {
    final zone = await repo.getZone(patient.patientId);
    if (zone == null) return CheckOutcome.notConfigured;
    if (!zone.isEnabled) return CheckOutcome.monitoringOff;

    final status = await repo.getStatus(patient.patientId);
    if (status == null || !status.consentGiven || !status.sharingEnabled) return CheckOutcome.noConsent;

    final access = await location.access();
    final reading = access == LocationAccess.denied ? null : await location.current();
    final now = _now();
    if (reading == null) {
      await confirmOrQueue(repo.saveStatus(status.copyWith(permission: access.name, updatedAt: now)));
      return CheckOutcome.noLocation;
    }

    final check = checkReading(zone, reading, zoneStatusFromName(status.zoneStatus));
    await confirmOrQueue(repo.saveStatus(status.copyWith(
      permission: access.name,
      latitude: reading.latitude,
      longitude: reading.longitude,
      accuracyMeters: reading.accuracyMeters,
      distanceMeters: check.distance,
      zoneStatus: check.status.name,
      checkedAt: reading.at,
      updatedAt: now,
    )));

    if (check.leftZone || check.returned) {
      final eventId = repo.newId(FirestoreCollections.locationEvents);
      await confirmOrQueue(repo.addEvent(LocationEvent(
        eventId: eventId,
        patientId: patient.patientId,
        latitude: reading.latitude,
        longitude: reading.longitude,
        distanceMeters: check.distance,
        isInsideSafeZone: check.returned,
        recordedAt: reading.at,
        idempotencyKey: eventId,
        eventType: check.leftZone ? 'exit' : 'return',
        accuracyMeters: reading.accuracyMeters,
      )));
      final recipients = {...patient.caregiverUids, if (patient.primaryCaregiverUid.isNotEmpty) patient.primaryCaregiverUid};
      for (final uid in recipients) {
        await confirmOrQueue(repo.sendNotification(AppNotification(
          notificationId: repo.newId(FirestoreCollections.notifications),
          recipientUid: uid,
          patientId: patient.patientId,
          type: check.leftZone ? 'safe_zone_exit' : 'safe_zone_return',
          title: check.leftZone
              ? '${patient.preferredName} left the safe zone'
              : '${patient.preferredName} is back in the safe zone',
          body: check.leftZone
              ? 'About ${formatDistance(check.distance)} from ${zone.label}. Open the Safe Zone tab for the location.'
              : 'Back within ${zone.label}.',
          createdAt: now,
        )));
      }
    }
    return CheckOutcome.checked;
  }
}
