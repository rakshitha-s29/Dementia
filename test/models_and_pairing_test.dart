import 'package:flutter_test/flutter_test.dart';
import 'package:dementia_care/core/services/patient_pairing_store.dart';
import 'package:dementia_care/shared/models/models.dart';

class _TestSecureStore implements KeyValueSecureStore {
  final Map<String, String> _store = {};

  @override
  Future<void> delete(String key) async => _store.remove(key);

  @override
  Future<String?> read(String key) async => _store[key];

  @override
  Future<void> write(String key, String value) async => _store[key] = value;
}

void main() {
  group('PatientPairingStore', () {
    test('saves, reads, and clears paired patient metadata', () async {
      final service = PatientPairingStore(store: _TestSecureStore());
      expect(await service.getPairedPatient(), isNull);

      const record = PairedPatientRecord(
        patientId: 'pat_1',
        patientUid: 'uid_1',
        displayName: 'Lakshmi',
        email: 'patient.lakshmi@smriticare.local',
        assistedCredential: 'Cred123!',
      );

      await service.savePairedPatient(record);
      final loaded = await service.getPairedPatient();
      expect(loaded, isNotNull);
      expect(loaded!.displayName, 'Lakshmi');
      expect(loaded.patientId, 'pat_1');

      await service.clearPairedPatient();
      expect(await service.getPairedPatient(), isNull);
    });

    test('still loads a pairing saved by the older PIN version', () async {
      final store = _TestSecureStore();
      await store.write(
        'smriticare_paired_patient_v1',
        '{"patientId":"pat_1","patientUid":"uid_1","displayName":"Lakshmi",'
            '"email":"p@smriticare.local","assistedCredential":"Cred123!","pinSalt":"s","pinHash":"h"}',
      );
      final loaded = await PatientPairingStore(store: store).getPairedPatient();
      expect(loaded?.displayName, 'Lakshmi');
      expect(loaded?.toJson().containsKey('pinHash'), isFalse);
    });
  });

  group('Shared Firestore models', () {
    test('AppUser round-trips role and linkedPatientId', () {
      final now = DateTime.utc(2026, 12, 13, 10, 30);
      final user = AppUser(
        uid: 'u1',
        email: 'patient@test.local',
        displayName: 'Ramesh',
        role: UserRole.patient,
        linkedPatientId: 'pat_1',
        createdAt: now,
        updatedAt: now,
      );

      final restored = AppUser.fromMap(user.toMap(), id: 'u1');
      expect(restored.role, UserRole.patient);
      expect(restored.linkedPatientId, 'pat_1');
      expect(restored.createdAt.toUtc(), now);
    });

    test('GameSession round-trips idempotencyKey and engagement metrics', () {
      final now = DateTime.utc(2026, 12, 13, 11, 0);
      final session = GameSession(
        sessionId: 'sess_1',
        patientId: 'pat_1',
        gameId: 'matching_cards',
        difficulty: DifficultyLevel.intermediate,
        score: 85,
        accuracy: 0.85,
        attempts: 12,
        completionTimeSeconds: 95,
        completedAt: now,
        updatedAt: now,
        idempotencyKey: 'idem_123',
      );

      final restored = GameSession.fromMap(session.toMap(), id: 'sess_1');
      expect(restored.difficulty, DifficultyLevel.intermediate);
      expect(restored.accuracy, 0.85);
      expect(restored.idempotencyKey, 'idem_123');
    });
  });
}
