import 'package:flutter/foundation.dart';
import 'package:workmanager/workmanager.dart';
import 'package:dementia_care/core/services/patient_pairing_store.dart';
import 'package:dementia_care/features/health_data/data/health_repository.dart';
import 'package:dementia_care/features/health_data/data/health_source.dart';
import 'package:dementia_care/features/health_data/data/health_sync.dart';

const String healthSyncTaskName = 'smriticare.healthSync';
const String healthSyncUniqueName = 'smriticare-health-sync';

/// How often sleep and activity are copied while the app is closed. Android
/// may run it later (Doze, battery saver), never sooner than 15 minutes.
const Duration healthSyncInterval = Duration(hours: 1);

bool get _android => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

/// Turns the hourly background copy of sleep and activity on or off.
abstract class HealthBackgroundScheduler {
  Future<void> enable();
  Future<void> disable();
}

class WorkmanagerHealthScheduler implements HealthBackgroundScheduler {
  const WorkmanagerHealthScheduler();

  @override
  Future<void> enable() async {
    if (!_android) return;
    try {
      await Workmanager().registerPeriodicTask(
        healthSyncUniqueName,
        healthSyncTaskName,
        frequency: healthSyncInterval,
        constraints: Constraints(networkType: NetworkType.connected),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
      );
    } catch (error) {
      debugPrint('Could not schedule background health sync: $error');
    }
  }

  @override
  Future<void> disable() async {
    if (!_android) return;
    try {
      await Workmanager().cancelByUniqueName(healthSyncUniqueName);
    } catch (error) {
      debugPrint('Could not cancel background health sync: $error');
    }
  }
}

/// The background task's work, once Firebase is up and the paired patient is
/// signed in. Returns false to ask Android to retry later.
Future<bool> runHealthBackgroundSync(String patientId, PatientPairingStore store) async {
  if (!await store.readHealthSharing()) {
    await const WorkmanagerHealthScheduler().disable();
    return true;
  }
  final source = HealthConnectSource();
  if (await source.status() != HealthStoreStatus.available) return true;
  final sync = HealthSync(source: source, repository: FirestoreHealthRepository(), store: store);
  try {
    await sync.load();
    if (!sync.sharing) return true; // access was withdrawn in Health Connect
    await sync.syncNow(patientId);
    return sync.error == null;
  } finally {
    sync.dispose();
  }
}
