import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:dementia_care/app/app.dart';
import 'package:dementia_care/core/services/patient_pairing_store.dart';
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
  _FakeAuthService({required this.pairingStore, this.restored});

  final PatientPairingStore pairingStore;

  /// Session still signed in on this phone at launch (null = none).
  final AuthSessionResult? restored;

  @override
  Future<AuthSessionResult?> restoreActiveSession() async => restored;

  @override
  Future<AuthSessionResult> signInWithEmailAndPassword({
    required String email,
    required String password,
    required UserRole expectedRole,
  }) async {
    if (email == 'doctor@smriticare.test' && expectedRole != UserRole.healthcare) {
      throw const AuthFailure(
        'This email belongs to a Healthcare Professional account, not Caregiver.',
      );
    }

    final now = DateTime(2026, 12, 13);
    return AuthSessionResult(
      user: AppUser(
        uid: 'uid_${expectedRole.name}',
        email: email,
        displayName: expectedRole == UserRole.caregiver ? 'Asha Caregiver' : 'Dr. Rao',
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
    required String relationship,
    int? age,
    String? emergencyContactName,
    String? emergencyContactPhone,
    String? patientEmail,
  }) async {
    final now = DateTime(2026, 12, 13);
    return PatientProvisioningResult(
      patientProfile: PatientProfile(
        patientId: 'pat_1',
        patientUid: 'uid_patient_1',
        fullName: fullName,
        preferredName: preferredName,
        primaryCaregiverUid: caregiverUid,
        caregiverUids: [caregiverUid],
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
  }) async {
    final now = DateTime(2026, 12, 13);
    await pairingStore.savePairedPatient(
      PairedPatientRecord(
        patientId: 'pat_1',
        patientUid: 'uid_patient_1',
        displayName: 'Ramesh',
        email: email,
        assistedCredential: password,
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
  Future<AuthSessionResult> openPairedPatient({
    required PairedPatientRecord pairedRecord,
  }) async {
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

/// Adds Google sign-in and reset emails, like the Firebase service.
class _GoogleAuth extends _FakeAuthService implements AccountAccessService {
  _GoogleAuth({required super.pairingStore});

  final resets = <String>[];

  @override
  Future<AuthSessionResult> signInWithGoogle({required UserRole role}) async {
    if (role == UserRole.patient) {
      throw const AuthFailure('No patient profile uses ramesh@gmail.com yet. Ask your caregiver to add you.');
    }
    final now = DateTime(2026, 12, 13);
    return AuthSessionResult(
      user: AppUser(
        uid: 'uid_google',
        email: 'asha@gmail.com',
        displayName: 'Asha Google',
        role: role,
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  @override
  Future<void> sendPasswordReset(String email) async => resets.add(email);
}

void main() {
  testWidgets('Role entry displays all three roles and Caregiver signs in', (WidgetTester tester) async {
    final pairingStore = PatientPairingStore(store: _InMemoryStore());
    final session = SessionController(
      authService: _FakeAuthService(pairingStore: pairingStore),
      pairingStore: pairingStore,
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
    expect(find.text('Continue with Google'), findsNothing, reason: 'this sign-in service has no Google');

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

  testWidgets('Paired patient opens their home with one tap, no PIN', (WidgetTester tester) async {
    final pairingStore = PatientPairingStore(store: _InMemoryStore());
    await pairingStore.savePairedPatient(
      const PairedPatientRecord(
        patientId: 'pat_1',
        patientUid: 'uid_patient_1',
        displayName: 'Ramesh',
        email: 'patient@smriticare.local',
        assistedCredential: 'Secret123!',
      ),
    );

    final session = SessionController(
      authService: _FakeAuthService(pairingStore: pairingStore),
      pairingStore: pairingStore,
    );
    await session.initialize();

    await tester.pumpWidget(DementiaCareApp(sessionController: session));
    await tester.pumpAndSettle();

    expect(find.text("Open Ramesh's home"), findsOneWidget);
    await tester.tap(find.text('Patient'));
    await tester.pumpAndSettle();

    expect(find.text('Hello, Ramesh'), findsOneWidget);
    expect(find.textContaining('PIN'), findsNothing);
    await tester.tap(find.text('Open My Home'));
    await tester.pumpAndSettle();

    expect(find.text('My Home'), findsOneWidget);
    expect(find.text('Good Day, Ramesh'), findsOneWidget);
  });

  testWidgets('A phone still signed in as the patient opens straight to their home', (WidgetTester tester) async {
    final pairingStore = PatientPairingStore(store: _InMemoryStore());
    final now = DateTime(2026, 12, 13);
    final session = SessionController(
      authService: _FakeAuthService(
        pairingStore: pairingStore,
        restored: AuthSessionResult(
          user: AppUser(
            uid: 'uid_patient_1',
            email: 'patient@smriticare.local',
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
            createdAt: now,
            updatedAt: now,
          ),
        ),
      ),
      pairingStore: pairingStore,
    );
    await session.initialize();

    await tester.pumpWidget(DementiaCareApp(sessionController: session));
    await tester.pumpAndSettle();
    expect(find.text('Good Day, Ramesh'), findsOneWidget);
  });

  testWidgets('Healthcare sign-in navigates to Healthcare Portal', (WidgetTester tester) async {
    final pairingStore = PatientPairingStore(store: _InMemoryStore());
    final session = SessionController(
      authService: _FakeAuthService(pairingStore: pairingStore),
      pairingStore: pairingStore,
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

  testWidgets('Caregiver signs in with Google and can ask for a reset email', (WidgetTester tester) async {
    final pairingStore = PatientPairingStore(store: _InMemoryStore());
    final auth = _GoogleAuth(pairingStore: pairingStore);
    final session = SessionController(authService: auth, pairingStore: pairingStore);
    await tester.pumpWidget(DementiaCareApp(sessionController: session));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Caregiver'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).at(0), 'asha@gmail.com');
    await tester.tap(find.text('Forgot password?'));
    await tester.pumpAndSettle();
    expect(find.text('Reset Password'), findsOneWidget);
    await tester.tap(find.text('Send Reset Link'));
    await tester.pumpAndSettle();
    expect(auth.resets, ['asha@gmail.com']);
    expect(find.textContaining('a reset link is on its way'), findsOneWidget);

    await tester.ensureVisible(find.text('Continue with Google'));
    await tester.tap(find.text('Continue with Google'));
    await tester.pumpAndSettle();
    expect(find.text('Caregiver Hub'), findsOneWidget);
    expect(find.text('Signed in as Asha Google'), findsOneWidget);
  });

  testWidgets('A patient not added by Gmail sees why Google sign-in failed', (WidgetTester tester) async {
    final pairingStore = PatientPairingStore(store: _InMemoryStore());
    final session = SessionController(authService: _GoogleAuth(pairingStore: pairingStore), pairingStore: pairingStore);
    await tester.pumpWidget(DementiaCareApp(sessionController: session));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Patient'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Continue with Google'));
    await tester.tap(find.text('Continue with Google'));
    await tester.pumpAndSettle();
    expect(find.textContaining('No patient profile uses ramesh@gmail.com'), findsOneWidget);
    expect(find.text('Assisted Patient Setup'), findsOneWidget);
  });

  testWidgets('Dark mode switches the theme and is remembered', (WidgetTester tester) async {
    final store = _InMemoryStore();
    final pairingStore = PatientPairingStore(store: store);
    final session =
        SessionController(authService: _FakeAuthService(pairingStore: pairingStore), pairingStore: pairingStore);
    await tester.pumpWidget(DementiaCareApp(sessionController: session));
    await tester.pumpAndSettle();

    Brightness brightness() => Theme.of(tester.element(find.text('Sign In by Role'))).brightness;
    expect(brightness(), Brightness.light);
    await tester.ensureVisible(find.text('Dark Mode'));
    await tester.tap(find.text('Dark Mode'));
    await tester.pumpAndSettle();
    expect(brightness(), Brightness.dark);
    expect(await pairingStore.readDarkMode(), isTrue);

    session.toggleDarkMode();
    await tester.pumpAndSettle();
    expect(brightness(), Brightness.light);
  });
}
