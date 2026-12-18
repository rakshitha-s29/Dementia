import 'package:flutter/foundation.dart';
import 'package:health/health.dart';
import 'package:dementia_care/features/health_data/domain/daily_health.dart';

/// Whether this phone can share sleep and activity.
enum HealthStoreStatus {
  /// Health Connect (Android) is ready.
  available,

  /// Android 13 or lower without the Health Connect app, or it needs updating.
  needsInstall,

  /// Web, a computer, a work profile, or a phone without Health Connect.
  unsupported,
}

/// The phone's health store, abstracted so tests don't need a phone.
abstract class HealthSource {
  Future<HealthStoreStatus> status();

  /// Opens the Play Store page for Health Connect.
  Future<void> install();

  /// Shows Health Connect's permission screen; true when anything was allowed.
  Future<bool> requestAccess();

  /// True when at least sleep or steps can be read.
  Future<bool> hasAccess();

  /// True when every reading SmritiCare asks for is allowed.
  Future<bool> hasAllAccess();

  /// Readings between [from] and [to].
  Future<List<HealthSample>> read(DateTime from, DateTime to);

  /// The store's own step total for each day (no double counting).
  Future<Map<String, int>> stepsByDay(DateTime from, DateTime to);
}

/// Health Connect on Android, through the `health` plugin.
class HealthConnectSource implements HealthSource {
  HealthConnectSource({Health? health}) : _health = health ?? Health();

  final Health _health;
  bool _configured = false;

  static const _kinds = <HealthDataType, HealthKind>{
    HealthDataType.SLEEP_SESSION: HealthKind.sleepSession,
    HealthDataType.SLEEP_ASLEEP: HealthKind.asleep,
    HealthDataType.SLEEP_UNKNOWN: HealthKind.asleep,
    HealthDataType.SLEEP_DEEP: HealthKind.deepSleep,
    HealthDataType.SLEEP_LIGHT: HealthKind.lightSleep,
    HealthDataType.SLEEP_REM: HealthKind.remSleep,
    HealthDataType.SLEEP_AWAKE: HealthKind.awake,
    HealthDataType.SLEEP_AWAKE_IN_BED: HealthKind.awake,
    HealthDataType.SLEEP_OUT_OF_BED: HealthKind.awake,
    HealthDataType.WORKOUT: HealthKind.workout,
    HealthDataType.ACTIVE_ENERGY_BURNED: HealthKind.activeCalories,
    HealthDataType.DISTANCE_DELTA: HealthKind.distance,
    HealthDataType.RESTING_HEART_RATE: HealthKind.restingHeartRate,
    HealthDataType.HEART_RATE: HealthKind.heartRate,
    HealthDataType.BLOOD_OXYGEN: HealthKind.bloodOxygen,
    HealthDataType.TOTAL_CALORIES_BURNED: HealthKind.totalCalories,
    HealthDataType.RESPIRATORY_RATE: HealthKind.respiratoryRate,
    HealthDataType.BLOOD_PRESSURE_SYSTOLIC: HealthKind.bloodPressureSystolic,
    HealthDataType.BLOOD_PRESSURE_DIASTOLIC: HealthKind.bloodPressureDiastolic,
    HealthDataType.WEIGHT: HealthKind.weight,
    HealthDataType.WATER: HealthKind.water,
  };

  /// Everything SmritiCare asks to read (never write).
  static final types = [..._kinds.keys, HealthDataType.STEPS];

  bool get _isAndroid => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<void> _configure() async {
    if (_configured) return;
    await _health.configure();
    _configured = true;
  }

  @override
  Future<HealthStoreStatus> status() async {
    if (!_isAndroid) return HealthStoreStatus.unsupported;
    try {
      await _configure();
      return switch (await _health.getHealthConnectSdkStatus()) {
        HealthConnectSdkStatus.sdkAvailable => HealthStoreStatus.available,
        HealthConnectSdkStatus.sdkUnavailableProviderUpdateRequired => HealthStoreStatus.needsInstall,
        _ => HealthStoreStatus.unsupported,
      };
    } catch (error) {
      debugPrint('Health Connect status failed: $error');
      return HealthStoreStatus.unsupported;
    }
  }

  @override
  Future<void> install() => _health.installHealthConnect();

  @override
  Future<bool> requestAccess() async {
    await _configure();
    final ok = await _health.requestAuthorization(
      types,
      permissions: [for (final _ in types) HealthDataAccess.READ],
    );
    // Without this, Health Connect only shares the 30 days after access was given.
    try {
      if (ok && await _health.isHealthDataHistoryAvailable()) await _health.requestHealthDataHistoryAuthorization();
    } catch (error) {
      debugPrint('Health history permission not available: $error');
    }
    // Lets the hourly background update read while the app is closed, so the
    // night's sleep reaches the caregiver without the patient opening the app.
    try {
      if (ok && await _health.isHealthDataInBackgroundAvailable()) {
        await _health.requestHealthDataInBackgroundAuthorization();
      }
    } catch (error) {
      debugPrint('Background health permission not available: $error');
    }
    return ok;
  }

  @override
  Future<bool> hasAccess() async {
    if (!_isAndroid) return false;
    await _configure();
    for (final t in [HealthDataType.SLEEP_SESSION, HealthDataType.STEPS]) {
      if (await _health.hasPermissions([t], permissions: [HealthDataAccess.READ]) == true) return true;
    }
    return false;
  }

  @override
  Future<bool> hasAllAccess() async {
    if (!_isAndroid) return false;
    await _configure();
    try {
      return await _health.hasPermissions(types, permissions: [for (final _ in types) HealthDataAccess.READ]) == true;
    } catch (error) {
      debugPrint('Health permission check failed: $error');
      return false;
    }
  }

  @override
  Future<List<HealthSample>> read(DateTime from, DateTime to) async {
    await _configure();
    final out = <HealthSample>[];
    // One type at a time: a type the patient didn't allow is skipped, not fatal.
    for (final entry in _kinds.entries) {
      try {
        final points = await _health.getHealthDataFromTypes(types: [entry.key], startTime: from, endTime: to);
        for (final p in points) {
          final v = p.value;
          out.add(HealthSample(
            kind: entry.value,
            from: p.dateFrom,
            to: p.dateTo,
            value: v is NumericHealthValue ? v.numericValue : 0,
            source: p.sourceName,
          ));
        }
      } catch (error) {
        debugPrint('Skipped ${entry.key.name}: $error');
      }
    }
    return out;
  }

  @override
  Future<Map<String, int>> stepsByDay(DateTime from, DateTime to) async {
    await _configure();
    final out = <String, int>{};
    for (var d = startOfDay(from); d.isBefore(to); d = DateTime(d.year, d.month, d.day + 1)) {
      final end = DateTime(d.year, d.month, d.day + 1);
      try {
        out[dayKey(d)] = await _health.getTotalStepsInInterval(d, end.isAfter(to) ? to : end);
      } catch (error) {
        debugPrint('Steps for ${dayKey(d)} unavailable: $error');
      }
    }
    return out;
  }
}
