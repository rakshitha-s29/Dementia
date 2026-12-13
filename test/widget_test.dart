import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:dementia_care/app/app.dart';
import 'package:dementia_care/core/services/secure_pin_service.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/features/authentication/services/auth_service.dart';
import 'package:dementia_care/shared/models/models.dart';

class _InMemoryStore implements KeyValueSecureStore {
  final Map<String, String> _data = {};

  @override
  Future<void> delete(String key) async => _data.remove(key);

  @override
  Future<String?> read(String key) async => _data[key];

  @override
  Future<void> write(String key, String value) async => _data[key] = value;
}

class _FakeAuthService implements AuthService {
  _FakeAuthService({required this.pinService});

  final SecurePinService pinService;

  @override
  Future<AuthSessionResult?> restoreActiveSession() async => null;

  @override
  Future<AuthSessionResult> signInWithEmailAndPassword({
    required String email,
    required String password,
    required UserRole expectedRole,
  }) async {
    if (email == 'doctor@smriticare.test' &&
        expectedRole != UserRole.healthcare) {
      throw const AuthFailure(
        'This email belongs to a Healthcare Professional account, not Caregiver.',
      );
    }

    final now = DateTime(2026, 12, 13);
    return AuthSessionResult(
      user: AppUser(
        uid: 'uid_${expectedRole.name}',
        email: email,
        displayName: expectedRole == UserRole.caregiver
            ? 'Asha Caregiver'
            : 'Dr. Rao',
        role: expectedRole,
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  @override
  Future<AuthSessionResult> registerCaregiver({
    required String email,
    required String password,
    required String displayName,
    String? phoneNumber,
  }) async {
    final now = DateTime(2026, 12, 13);
    return AuthSessionResult(
      user: AppUser(
        uid: 'uid_caregiver_new',
        email: email,
        displayName: displayName,
        role: UserRole.caregiver,
        phoneNumber: phoneNumber,
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  @override
  Future<AuthSessionResult> registerHealthcare({
    required String email,
    required String password,
    required String displayName,
    required String specialization,
    required String hospitalOrClinic,
    required String contactPhone,
  }) async {
    final now = DateTime(2026, 12, 13);
    return AuthSessionResult(
      user: AppUser(
        uid: 'uid_doctor_new',
        email: email,
        displayName: displayName,
        role: UserRole.healthcare,
        phoneNumber: contactPhone,
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  @override
  Future<PatientProvisioningResult> createAndLinkPatient({
    required String caregiverUid,
    required String fullName,
    required String preferredName,
    required String pin,
    required String relationship,
    int? age,
    String? emergencyContactName,
    String? emergencyContactPhone,
    String? patientEmail,
  }) async {
    final now = DateTime(2026, 12, 13);
    final salt = SecurePinService.generateSalt();
    return PatientProvisioningResult(
      patientProfile: PatientProfile(
        patientId: 'pat_1',
        patientUid: 'uid_patient_1',
        fullName: fullName,
        preferredName: preferredName,
        primaryCaregiverUid: caregiverUid,
        caregiverUids: [caregiverUid],
        pinSalt: salt,
        pinHash: SecurePinService.hashPin(pin, salt),
        createdAt: now,
        updatedAt: now,
      ),
      patientLoginEmail: patientEmail ?? 'patient.dummy@smriticare.local',
      assistedCredential: 'DummySecret123!',
    );
  }

  @override
  Future<AuthSessionResult> pairPatientDevice({
    required String email,
    required String password,
    required String pin,
  }) async {
    final now = DateTime(2026, 12, 13);
    final salt = SecurePinService.generateSalt();
    final hash = SecurePinService.hashPin(pin, salt);
    await pinService.savePairedPatient(
      PairedPatientRecord(
        patientId: 'pat_1',
        patientUid: 'uid_patient_1',
        displayName: 'Ramesh',
        email: email,
        assistedCredential: password,
        pinSalt: salt,
        pinHash: hash,
      ),
    );
    return AuthSessionResult(
      user: AppUser(
        uid: 'uid_patient_1',
        email: email,
        displayName: 'Ramesh',
        role: UserRole.patient,
        linkedPatientId: 'pat_1',
        createdAt: now,
        updatedAt: now,
      ),
      patientProfile: PatientProfile(
        patientId: 'pat_1',
        patientUid: 'uid_patient_1',
        fullName: 'Ramesh Kumar',
        preferredName: 'Ramesh',
        primaryCaregiverUid: 'uid_caregiver',
        caregiverUids: const ['uid_caregiver'],
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  @override
  Future<AuthSessionResult> unlockPairedPatient({
    required String pin,
    required PairedPatientRecord pairedRecord,
  }) async {
    if (!SecurePinService.verifyPin(
      pin: pin,
      salt: pairedRecord.pinSalt,
      expectedHash: pairedRecord.pinHash,
    )) {
      throw const AuthFailure('Incorrect 4-digit PIN. Please try again.');
    }
    final now = DateTime(2026, 12, 13);
    return AuthSessionResult(
      user: AppUser(
        uid: pairedRecord.patientUid,
        email: pairedRecord.email,
        displayName: pairedRecord.displayName,
        role: UserRole.patient,
        linkedPatientId: pairedRecord.patientId,
        createdAt: now,
        updatedAt: now,
      ),
      patientProfile: PatientProfile(
        patientId: pairedRecord.patientId,
        patientUid: pairedRecord.patientUid,
        fullName: pairedRecord.displayName,
        preferredName: pairedRecord.displayName,
        primaryCaregiverUid: 'uid_caregiver',
        caregiverUids: const ['uid_caregiver'],
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  @override
  Future<void> signOut() async {}
}

void main() {
  testWidgets('Role entry displays all three roles and Caregiver signs in',
      (WidgetTester tester) async {
    final pinService = SecurePinService(store: _InMemoryStore());
    final session = SessionController(
      authService: _FakeAuthService(pinService: pinService),
      pinService: pinService,
    );

    await tester.pumpWidget(DementiaCareApp(sessionController: session));
    await tester.pumpAndSettle();

    expect(find.text('Sign In by Role'), findsOneWidget);
    expect(find.text('Patient'), findsOneWidget);
    expect(find.text('Caregiver'), findsOneWidget);
    expect(find.text('Healthcare Professional'), findsOneWidget);

    await tester.tap(find.text('Caregiver'));
    await tester.pumpAndSettle();

    expect(find.text('Caregiver Sign In'), findsOneWidget);

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'caregiver@smriticare.test',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'secret123');
    await tester.tap(find.text('Sign In as Caregiver'));
    await tester.pumpAndSettle();

    expect(find.text('Caregiver Hub'), findsOneWidget);
    expect(find.text('Signed in as Asha Caregiver'), findsOneWidget);

    await tester.tap(find.text('Patients'));
    await tester.pumpAndSettle();
    expect(find.text('Create & Link Patient Profile'), findsOneWidget);
  });

  testWidgets('Paired patient unlocks with 4-digit PIN and rejects wrong PIN',
      (WidgetTester tester) async {
    final pinService = SecurePinService(store: _InMemoryStore());
    final salt = SecurePinService.generateSalt();
    await pinService.savePairedPatient(
      PairedPatientRecord(
        patientId: 'pat_1',
        patientUid: 'uid_patient_1',
        displayName: 'Ramesh',
        email: 'patient@smriticare.local',
        assistedCredential: 'Secret123!',
        pinSalt: salt,
        pinHash: SecurePinService.hashPin('2580', salt),
      ),
    );

    final session = SessionController(
      authService: _FakeAuthService(pinService: pinService),
      pinService: pinService,
    );
    await session.initialize();

    await tester.pumpWidget(DementiaCareApp(sessionController: session));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Patient'));
    await tester.pumpAndSettle();

    expect(find.text('Hello, Ramesh'), findsOneWidget);

    // Wrong PIN -> shows error
    for (final digit in ['1', '1', '1', '1']) {
      final finder = find.text(digit);
      await tester.ensureVisible(finder);
      await tester.tap(finder);
    }
    await tester.pumpAndSettle();
    expect(find.text('Incorrect 4-digit PIN. Please try again.'), findsOneWidget);

    // Correct PIN -> opens Patient Dashboard
    for (final digit in ['2', '5', '8', '0']) {
      final finder = find.text(digit);
      await tester.ensureVisible(finder);
      await tester.tap(finder);
    }
    await tester.pumpAndSettle();

    expect(find.text('My Home'), findsOneWidget);
    expect(find.text('Good Day, Ramesh'), findsOneWidget);
    expect(find.text('Memory Lane'), findsOneWidget);
  });

  testWidgets('Healthcare sign-in navigates to Healthcare Portal',
      (WidgetTester tester) async {
    final pinService = SecurePinService(store: _InMemoryStore());
    final session = SessionController(
      authService: _FakeAuthService(pinService: pinService),
      pinService: pinService,
    );

    await tester.pumpWidget(DementiaCareApp(sessionController: session));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Healthcare Professional'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Healthcare Professional'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'doctor@smriticare.test',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'secret123');
    await tester.tap(find.text('Sign In to Healthcare Portal'));
    await tester.pumpAndSettle();

    expect(find.text('Healthcare Portal'), findsOneWidget);
    expect(find.text('Signed in as Dr. Rao'), findsOneWidget);
  });
}
