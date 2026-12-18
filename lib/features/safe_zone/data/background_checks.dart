import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:workmanager/workmanager.dart';
import 'package:dementia_care/core/constants/firestore_collections.dart';
import 'package:dementia_care/core/services/firebase_bootstrap.dart';
import 'package:dementia_care/core/services/patient_pairing_store.dart';
import 'package:dementia_care/features/health_data/data/health_background.dart';
import 'package:dementia_care/features/safe_zone/data/location_source.dart';
import 'package:dementia_care/features/safe_zone/data/safe_zone_monitor.dart';
import 'package:dementia_care/features/safe_zone/data/safe_zone_repository.dart';
import 'package:dementia_care/shared/models/models.dart';

const String safeZoneTaskName = 'smriticare.safeZoneCheck';
const String safeZoneUniqueName = 'smriticare-safe-zone';

/// Android allows periodic background work at most every 15 minutes, and may
/// delay it further (Doze, battery saver, phone off). This is NOT real-time.
const Duration safeZoneCheckInterval = Duration(minutes: 15);

bool get backgroundChecksSupported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

/// Turns the periodic background safe-zone check on or off.
abstract class BackgroundCheckScheduler {
  Future<void> enable();
  Future<void> disable();
}

class WorkmanagerScheduler implements BackgroundCheckScheduler {
  const WorkmanagerScheduler();

  /// Call once from main() before runApp. One entry point serves every
  /// background task (safe-zone checks and the hourly health sync).
  static Future<void> initialize() async {
    if (!backgroundChecksSupported) return;
    await Workmanager().initialize(backgroundTaskDispatcher);
  }

  @override
  Future<void> enable() async {
    if (!backgroundChecksSupported) return;
    await Workmanager().registerPeriodicTask(
      safeZoneUniqueName,
      safeZoneTaskName,
      frequency: safeZoneCheckInterval,
      constraints: Constraints(networkType: NetworkType.connected),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
    );
  }

  @override
  Future<void> disable() async {
    if (!backgroundChecksSupported) return;
    await Workmanager().cancelByUniqueName(safeZoneUniqueName);
  }
}

/// Background entry point. Runs in its own isolate with no UI, so it sets up
/// Firebase itself and works out which patient this phone belongs to from the
/// encrypted pairing record.
@pragma('vm:entry-point')
void backgroundTaskDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    if (task != safeZoneTaskName && task != healthSyncTaskName) return true;
    try {
      await FirebaseBootstrap.initialize();
      if (!FirebaseBootstrap.isInitialized) return true;

      final store = PatientPairingStore();
      final paired = await _signInPairedPatient(store);
      if (paired == null) return true; // Not a patient phone (any more).

      if (task == healthSyncTaskName) return await runHealthBackgroundSync(paired.patientId, store);
      return await _checkSafeZone(paired.patientId);
    } catch (error) {
      debugPrint('Background task $task failed: $error');
      // Returning false asks Android to retry later with back-off.
      return false;
    }
  });
}

/// Signs in as the patient paired with this phone. Null when the phone is not
/// paired, or someone else (e.g. a caregiver) is signed in: never switch their
/// account from the background.
Future<PairedPatientRecord?> _signInPairedPatient(PatientPairingStore store) async {
  final paired = await store.getPairedPatient();
  if (paired == null) return null;
  final auth = FirebaseAuth.instance;
  final current = auth.currentUser;
  if (current != null && current.uid != paired.patientUid) return null;
  if (current == null) {
    await auth.signInWithEmailAndPassword(email: paired.email, password: paired.assistedCredential);
  }
  return paired;
}

Future<bool> _checkSafeZone(String patientId) async {
  final doc = await FirebaseFirestore.instance.collection(FirestoreCollections.patients).doc(patientId).get();
  if (!doc.exists) return true;
  final patient = PatientProfile.fromMap(doc.data()!, id: doc.id);

  final outcome = await SafeZoneMonitor(
    repo: FirestoreSafeZoneRepository(),
    location: const GeolocatorLocationSource(),
  ).checkOnce(patient);
  // Monitoring was switched off or consent withdrawn: stop waking the phone.
  if (outcome == CheckOutcome.monitoringOff ||
      outcome == CheckOutcome.notConfigured ||
      outcome == CheckOutcome.noConsent) {
    await const WorkmanagerScheduler().disable();
  }
  return true;
}
