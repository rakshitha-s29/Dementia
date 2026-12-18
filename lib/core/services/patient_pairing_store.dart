import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Encrypted key-value storage abstraction so tests can supply an in-memory store.
abstract class KeyValueSecureStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

/// Default [FlutterSecureStorage] implementation backed by Android Keystore.
class FlutterKeyValueSecureStore implements KeyValueSecureStore {
  FlutterKeyValueSecureStore({FlutterSecureStorage? storage}) : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) => _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

/// The patient a phone has been paired with by their caregiver. Stored
/// encrypted so the phone can open the patient's home without typing anything.
class PairedPatientRecord {
  const PairedPatientRecord({
    required this.patientId,
    required this.patientUid,
    required this.displayName,
    required this.email,
    required this.assistedCredential,
  });

  final String patientId;
  final String patientUid;
  final String displayName;
  final String email;
  final String assistedCredential;

  Map<String, dynamic> toJson() => {
        'patientId': patientId,
        'patientUid': patientUid,
        'displayName': displayName,
        'email': email,
        'assistedCredential': assistedCredential,
      };

  /// Older records also contain PIN fields; they are ignored.
  factory PairedPatientRecord.fromJson(Map<String, dynamic> json) {
    return PairedPatientRecord(
      patientId: json['patientId'] as String? ?? '',
      patientUid: json['patientUid'] as String? ?? '',
      displayName: json['displayName'] as String? ?? '',
      email: json['email'] as String? ?? '',
      assistedCredential: json['assistedCredential'] as String? ?? '',
    );
  }
}

/// Saves, reads, and clears this phone's patient pairing.
class PatientPairingStore {
  PatientPairingStore({KeyValueSecureStore? store}) : _store = store ?? FlutterKeyValueSecureStore();

  static const String _pairedPatientKey = 'smriticare_paired_patient_v1';
  final KeyValueSecureStore _store;

  Future<void> savePairedPatient(PairedPatientRecord record) async {
    await _store.write(_pairedPatientKey, jsonEncode(record.toJson()));
  }

  Future<PairedPatientRecord?> getPairedPatient() async {
    final raw = await _store.read(_pairedPatientKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final record = PairedPatientRecord.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      if (record.patientUid.isEmpty || record.email.isEmpty || record.assistedCredential.isEmpty) return null;
      return record;
    } catch (_) {
      return null;
    }
  }

  /// Dark mode on this device (not secret; kept here so all device prefs live together).
  Future<bool> readDarkMode() async => (await _store.read(_darkModeKey)) == 'true';

  Future<void> saveDarkMode(bool on) => _store.write(_darkModeKey, on ? 'true' : 'false');

  static const _darkModeKey = 'pref_dark_mode';

  /// The patient chose to share sleep and activity from Health Connect.
  Future<bool> readHealthSharing() async => (await _store.read(_healthSharingKey)) == 'true';

  Future<void> saveHealthSharing(bool on) => _store.write(_healthSharingKey, on ? 'true' : 'false');

  static const _healthSharingKey = 'pref_health_sharing';

  /// The patient was already offered the readings added in December 2026
  /// (heart rate, blood oxygen and more), so the offer isn't repeated.
  Future<bool> readMoreReadingsOffered() async => (await _store.read(_moreReadingsKey)) == 'true';

  Future<void> saveMoreReadingsOffered() => _store.write(_moreReadingsKey, 'true');

  static const _moreReadingsKey = 'pref_health_more_readings_offered';

  Future<void> clearPairedPatient() async {
    await _store.delete(_pairedPatientKey);
  }
}
