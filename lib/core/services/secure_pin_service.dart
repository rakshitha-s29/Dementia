import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Encrypted key-value storage abstraction so tests can supply an in-memory store.
abstract class KeyValueSecureStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

/// Default [FlutterSecureStorage] implementation backed by Android Keystore.
class FlutterKeyValueSecureStore implements KeyValueSecureStore {
  FlutterKeyValueSecureStore({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

/// Summary of a caregiver-paired patient stored securely on the device for PIN unlock.
class PairedPatientRecord {
  const PairedPatientRecord({
    required this.patientId,
    required this.patientUid,
    required this.displayName,
    required this.email,
    required this.assistedCredential,
    required this.pinSalt,
    required this.pinHash,
  });

  final String patientId;
  final String patientUid;
  final String displayName;
  final String email;
  final String assistedCredential;
  final String pinSalt;
  final String pinHash;

  Map<String, dynamic> toJson() => {
        'patientId': patientId,
        'patientUid': patientUid,
        'displayName': displayName,
        'email': email,
        'assistedCredential': assistedCredential,
        'pinSalt': pinSalt,
        'pinHash': pinHash,
      };

  factory PairedPatientRecord.fromJson(Map<String, dynamic> json) {
    return PairedPatientRecord(
      patientId: json['patientId'] as String? ?? '',
      patientUid: json['patientUid'] as String? ?? '',
      displayName: json['displayName'] as String? ?? '',
      email: json['email'] as String? ?? '',
      assistedCredential: json['assistedCredential'] as String? ?? '',
      pinSalt: json['pinSalt'] as String? ?? '',
      pinHash: json['pinHash'] as String? ?? '',
    );
  }
}

/// Manages salted SHA-256 PIN hashing and encrypted local pairing metadata.
class SecurePinService {
  SecurePinService({KeyValueSecureStore? store})
      : _store = store ?? FlutterKeyValueSecureStore();

  static const String _pairedPatientKey = 'smriticare_paired_patient_v1';
  final KeyValueSecureStore _store;

  static bool isValidPin(String pin) => RegExp(r'^\d{4}$').hasMatch(pin);

  static String generateSalt([int length = 16]) {
    final random = Random.secure();
    final bytes = List<int>.generate(length, (_) => random.nextInt(256));
    return base64UrlEncode(bytes);
  }

  static String hashPin(String pin, String salt) {
    final bytes = utf8.encode('$salt:$pin');
    return sha256.convert(bytes).toString();
  }

  static bool verifyPin({
    required String pin,
    required String salt,
    required String expectedHash,
  }) {
    if (!isValidPin(pin) || salt.isEmpty || expectedHash.isEmpty) {
      return false;
    }
    final actual = hashPin(pin, salt);
    if (actual.length != expectedHash.length) return false;
    var diff = 0;
    for (var i = 0; i < actual.length; i++) {
      diff |= actual.codeUnitAt(i) ^ expectedHash.codeUnitAt(i);
    }
    return diff == 0;
  }

  Future<void> savePairedPatient(PairedPatientRecord record) async {
    await _store.write(_pairedPatientKey, jsonEncode(record.toJson()));
  }

  Future<PairedPatientRecord?> getPairedPatient() async {
    final raw = await _store.read(_pairedPatientKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final record = PairedPatientRecord.fromJson(decoded);
      if (record.patientUid.isEmpty || record.pinHash.isEmpty) return null;
      return record;
    } catch (_) {
      return null;
    }
  }

  Future<void> clearPairedPatient() async {
    await _store.delete(_pairedPatientKey);
  }
}
