import 'package:flutter_test/flutter_test.dart';
import 'package:dementia_care/core/services/secure_pin_service.dart';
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
  group('SecurePinService', () {
    test('validates 4-digit PIN format', () {
      expect(SecurePinService.isValidPin('1234'), isTrue);
      expect(SecurePinService.isValidPin('0000'), isTrue);
      expect(SecurePinService.isValidPin('123'), isFalse);
      expect(SecurePinService.isValidPin('12345'), isFalse);
      expect(SecurePinService.isValidPin('12a4'), isFalse);
    });

    test('salted SHA-256 hash verifies matching PIN and rejects others', () {
      final salt1 = SecurePinService.generateSalt();
      final salt2 = SecurePinService.generateSalt();
      expect(salt1, isNot(equals(salt2)));

      final hash = SecurePinService.hashPin('4829', salt1);
      expect(
        SecurePinService.verifyPin(
          pin: '4829',
          salt: salt1,
          expectedHash: hash,
        ),
        isTrue,
      );
      expect(
        SecurePinService.verifyPin(
          pin: '4828',
          salt: salt1,
          expectedHash: hash,
        ),
        isFalse,
      );
    });

    test('saves, reads, and clears paired patient metadata', () async {
      final service = SecurePinService(store: _TestSecureStore());
      expect(await service.getPairedPatient(), isNull);

      const record = PairedPatientRecord(
        patientId: 'pat_1',
        patientUid: 'uid_1',
        displayName: 'Lakshmi',
        email: 'patient.lakshmi@smriticare.local',
        assistedCredential: 'Cred123!',
        pinSalt: 'salt_abc',
        pinHash: 'hash_xyz',
      );

      await service.savePairedPatient(record);
      final loaded = await service.getPairedPatient();
      expect(loaded, isNotNull);
      expect(loaded!.displayName, 'Lakshmi');
      expect(loaded.patientId, 'pat_1');

      await service.clearPairedPatient();
      expect(await service.getPairedPatient(), isNull);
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
