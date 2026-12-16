import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/services/patient_pairing_store.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/services/tts_service.dart';
import 'package:dementia_care/core/theme/app_theme.dart';
import 'package:dementia_care/features/appointments/presentation/appointments_screen.dart';
import 'package:dementia_care/features/authentication/services/auth_service.dart';
import 'package:dementia_care/features/caregiver/data/caregiver_repository.dart';
import 'package:dementia_care/features/caregiver/presentation/tabs/patients_tab.dart';
import 'package:dementia_care/features/cognitive_games/data/game_repository.dart';
import 'package:dementia_care/features/healthcare/data/healthcare_repository.dart';
import 'package:dementia_care/features/healthcare/presentation/healthcare_dashboard_screen.dart';
import 'package:dementia_care/features/healthcare/presentation/patient_clinical_screen.dart';
import 'package:dementia_care/features/medical_reports/presentation/medical_reports_screen.dart';
import 'package:dementia_care/shared/models/models.dart';
import 'package:dementia_care/l10n/app_localizations.dart';

const _patientId = 'pat_1';
const _doctorUid = 'uid_doctor';
const _caregiverUid = 'uid_caregiver';
final _now = DateTime(2026, 12, 15, 10, 0);

class _InMemoryStore implements KeyValueSecureStore {
  final Map<String, String> _data = {};

  @override
  Future<void> delete(String key) async => _data.remove(key);

  @override
  Future<String?> read(String key) async => _data[key];

  @override
  Future<void> write(String key, String value) async => _data[key] = value;
}

class _Auth implements AuthService {
  _Auth(this.role);

  final UserRole role;

  @override
  Future<AuthSessionResult> signInWithEmailAndPassword({
    required String email,
    required String password,
    required UserRole expectedRole,
  }) async {
    final isDoctor = role == UserRole.healthcare;
    return AuthSessionResult(
      user: AppUser(
        uid: isDoctor ? _doctorUid : _caregiverUid,
        email: isDoctor ? 'Dr.Rao@Clinic.test' : 'asha@test',
        displayName: isDoctor ? 'Dr. Rao' : 'Asha',
        role: role,
        createdAt: _now,
        updatedAt: _now,
      ),
    );
  }

  @override
  Future<void> signOut() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class _FakeTts implements TtsService {
  @override
  Future<void> speak(String text, {String languageCode = 'en'}) async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {}
}

PatientProfile _patient({List<String> doctors = const [_doctorUid]}) => PatientProfile(
      patientId: _patientId,
      patientUid: 'uid_patient_1',
      fullName: 'Ramesh Kumar',
      preferredName: 'Ramesh',
      primaryCaregiverUid: _caregiverUid,
      caregiverUids: const [_caregiverUid],
      assignedHealthcareUids: doctors,
      age: 78,
      emergencyContactName: 'Asha',
      emergencyContactPhone: '+919876543210',
      clinicianSeverityCategory: 'mild',
      maxAllowedDifficulty: 'intermediate',
      clinicalInfo: const ClinicalInfo(medications: 'Donepezil 5mg nightly'),
      createdAt: _now,
      updatedAt: _now,
    );

final _doctor = DoctorProfile(
  doctorUid: _doctorUid,
  name: 'Dr. Rao',
  specialization: 'Neurology',
  contactPhone: '+918012345678',
  hospitalOrClinic: 'City Clinic',
  email: 'dr.rao@clinic.test',
  updatedAt: _now,
);

class _FakeHealthcareRepository implements HealthcareRepository {
  List<PatientProfile> patients = [_patient()];
  List<MedicalReport> reports = [];
  List<AppointmentRecord> appointments = [];
  DoctorProfile? doctor = _doctor;
  DoctorProfile? searchable = _doctor;

  final List<DoctorProfile> savedDoctors = [];
  final List<Map<String, Object?>> clinicalUpdates = [];
  final List<Map<String, Object?>> uploads = [];
  final List<String> deletedReports = [];
  final List<(AppointmentRecord, ReminderItem?, bool, AppNotification?)> savedAppointments = [];
  final List<(String, String)> assigned = [];
  final List<(String, String)> unassigned = [];
  int _id = 0;

  @override
  String newId(String collection) => '${collection}_${_id++}';

  @override
  Stream<DoctorProfile?> watchDoctor(String doctorUid) => Stream.value(doctor);

  @override
  Future<void> saveDoctor(DoctorProfile d) async => savedDoctors.add(d);

  @override
  Future<DoctorProfile?> findDoctorByEmail(String email) async =>
      searchable?.email == email.trim().toLowerCase() ? searchable : null;

  @override
  Future<List<DoctorProfile>> getDoctors(List<String> uids) async =>
      [if (doctor != null && uids.contains(doctor!.doctorUid)) doctor!];

  @override
  Stream<List<PatientProfile>> watchAssignedPatients(String healthcareUid) => Stream.value(patients);

  @override
  Stream<PatientProfile?> watchPatient(String patientId) =>
      Stream.value(patients.where((p) => p.patientId == patientId).firstOrNull);

  @override
  Future<void> updateClinicalRecord(
    String patientId, {
    required String? diagnosisNote,
    required String severityCategory,
    required String maxAllowedDifficulty,
    required ClinicalInfo clinicalInfo,
  }) async {
    clinicalUpdates.add({
      'diagnosis': diagnosisNote,
      'severity': severityCategory,
      'cap': maxAllowedDifficulty,
      'medications': clinicalInfo.medications,
      'allergies': clinicalInfo.allergies,
      'reviewedBy': clinicalInfo.reviewedByUid,
    });
  }

  @override
  Future<void> assignDoctor(
          {required String patientId, required String doctorUid, required String caregiverUid}) async =>
      assigned.add((patientId, doctorUid));

  @override
  Future<void> unassignDoctor({required String patientId, required String doctorUid}) async =>
      unassigned.add((patientId, doctorUid));

  @override
  Stream<List<MedicalReport>> watchReports(String patientId) => Stream.value(reports);

  @override
  Future<void> uploadReport({
    required String patientId,
    required String uploadedByUid,
    required String title,
    required DateTime reportDate,
    required Uint8List bytes,
    required String fileName,
    required String fileType,
    required String contentType,
    String? notes,
  }) async {
    uploads.add(
        {'title': title, 'fileType': fileType, 'contentType': contentType, 'by': uploadedByUid, 'size': bytes.length});
  }

  @override
  Future<void> deleteReport(MedicalReport report) async => deletedReports.add(report.reportId);

  @override
  Stream<List<AppointmentRecord>> watchAppointments(String patientId) =>
      Stream.value(appointments.where((a) => a.patientId == patientId).toList());

  @override
  Future<void> saveAppointment(
    AppointmentRecord appointment, {
    ReminderItem? reminder,
    bool removeReminder = false,
    AppNotification? notification,
  }) async {
    savedAppointments.add((appointment, reminder, removeReminder, notification));
  }
}

class _FakeGames implements GameRepository {
  @override
  Stream<List<GameSession>> watchSessions(String patientId) => Stream.value([
        GameSession(
          sessionId: 's1',
          patientId: _patientId,
          gameId: 'matching_cards',
          difficulty: DifficultyLevel.beginner,
          score: 80,
          accuracy: 0.8,
          attempts: 5,
          completionTimeSeconds: 60,
          completedAt: _now.subtract(const Duration(days: 1)),
          updatedAt: _now,
          idempotencyKey: 's1',
        ),
      ]);

  @override
  Future<void> saveSession(GameSession session) async {}
}

class _NoCaregiverData implements CaregiverRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

MedicalReport _report(String id, DateTime date, {String by = _doctorUid, String type = 'pdf'}) => MedicalReport(
      reportId: id,
      patientId: _patientId,
      uploadedByUid: by,
      title: 'Report $id',
      fileUrl: 'https://example.test/$id',
      fileType: type,
      reportDate: date,
      createdAt: date,
    );

Future<SessionController> _pump(
  WidgetTester tester,
  Widget home, {
  required _FakeHealthcareRepository repo,
  UserRole role = UserRole.healthcare,
}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);

  final session =
      SessionController(authService: _Auth(role), pairingStore: PatientPairingStore(store: _InMemoryStore()));
  await session.signInWithEmail(email: 'x@test', password: 'x', role: role);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<SessionController>.value(value: session),
        Provider<TtsService>.value(value: _FakeTts()),
        Provider<HealthcareRepository?>.value(value: repo),
        Provider<GameRepository?>.value(value: _FakeGames()),
        Provider<CaregiverRepository?>.value(value: _NoCaregiverData()),
      ],
      child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.buildTheme(highContrast: false),
          home: home),
    ),
  );
  await tester.pumpAndSettle();
  return session;
}

Future<void> _scrollTo(WidgetTester tester, Finder target) async {
  await tester.scrollUntilVisible(target, 300, scrollable: find.byType(Scrollable).first);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
}

void main() {
  group('appointment reminders', () {
    final appt = AppointmentRecord(
      appointmentId: 'a1',
      patientId: _patientId,
      doctorUid: _doctorUid,
      doctorName: 'Dr. Rao',
      hospitalOrClinic: 'City Clinic',
      scheduledAt: DateTime(2026, 12, 16, 10),
      updatedAt: _now,
    );

    test('a reminder is set one hour before with an appt_ id', () {
      final r = appointmentReminderFor(appt, enabled: true, createdByUid: _doctorUid, now: _now)!;
      expect(r.reminderId, 'appt_a1');
      expect(r.triggerAt, DateTime(2026, 12, 16, 9));
      expect(r.spokenMessage, contains('Dr. Rao at City Clinic'));
    });

    test('no reminder when turned off or already too late', () {
      expect(appointmentReminderFor(appt, enabled: false, createdByUid: _doctorUid, now: _now), isNull);
      expect(
        appointmentReminderFor(appt, enabled: true, createdByUid: _doctorUid, now: DateTime(2026, 12, 16, 9, 30)),
        isNull,
      );
    });

    test('mergeListStreams combines per-patient streams in order', () async {
      final merged = mergeListStreams<int>([
        Stream.value([3, 1]),
        Stream.value([2])
      ], (a, b) => a.compareTo(b));
      expect(await merged.first, [1, 2, 3]);
      expect(await mergeListStreams<int>([], (a, b) => 0).first, isEmpty);
    });
  });

  testWidgets('Portal lists assigned patients and saves the doctor profile', (tester) async {
    final repo = _FakeHealthcareRepository();
    await _pump(tester, HealthcareDashboardScreen(clock: () => _now), repo: repo);

    expect(find.text('Healthcare Portal'), findsOneWidget);
    expect(find.text('Signed in as Dr. Rao'), findsOneWidget);
    expect(find.text('Ramesh Kumar'), findsOneWidget);
    expect(find.text('Age 78 · Severity: Mild'), findsOneWidget);

    await tester.tap(find.text('My Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Neurology'), findsOneWidget);
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Neurology'), 'Geriatrics');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    final saved = repo.savedDoctors.single;
    expect(saved.specialization, 'Geriatrics');
    expect(saved.email, 'dr.rao@clinic.test', reason: 'stored lower-case so caregivers can find it');
  });

  testWidgets('Portal shows how to get patients when none are assigned', (tester) async {
    final repo = _FakeHealthcareRepository()..patients = [];
    await _pump(tester, HealthcareDashboardScreen(clock: () => _now), repo: repo);
    expect(find.textContaining('using your sign-in email: Dr.Rao@Clinic.test'), findsOneWidget);
  });

  testWidgets('Patient page calls the emergency contact and saves the clinical record', (tester) async {
    final repo = _FakeHealthcareRepository();
    final dialed = <String>[];
    await _pump(
      tester,
      PatientClinicalScreen(
        patientId: _patientId,
        clock: () => _now,
        dialer: (n) async {
          dialed.add(n);
          return true;
        },
      ),
      repo: repo,
    );

    await tester.tap(find.text('Call'));
    await tester.pumpAndSettle();
    expect(dialed, ['+919876543210']);
    expect(find.text('Donepezil 5mg nightly'), findsOneWidget);
    expect(find.text('Medium'), findsOneWidget);

    await _scrollTo(tester, find.textContaining('average accuracy'));
    expect(find.text('1 games · average accuracy 80%'), findsOneWidget);
    expect(find.textContaining('not a clinical or cognitive assessment'), findsOneWidget);

    await _scrollTo(tester, find.text('Edit'));
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Allergies'), 'Penicillin');
    await tester.tap(find.text('Mild'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Moderate').last);
    await tester.pumpAndSettle();
    final save = find.text('Save Clinical Record');
    await tester.scrollUntilVisible(save, 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(repo.clinicalUpdates.single, {
      'diagnosis': null,
      'severity': 'moderate',
      'cap': 'intermediate',
      'medications': 'Donepezil 5mg nightly',
      'allergies': 'Penicillin',
      'reviewedBy': _doctorUid,
    });
  });

  testWidgets('Doctor books an appointment: reminder for patient, alert for caregiver', (tester) async {
    final repo = _FakeHealthcareRepository();
    await _pump(tester, AppointmentsScreen(patientId: _patientId, clock: () => _now), repo: repo);

    await tester.tap(find.text('Add Appointment'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextFormField, 'Dr. Rao'), findsOneWidget, reason: 'prefilled from profile');
    await tester.enterText(find.widgetWithText(TextFormField, 'Reason (optional)'), 'Follow-up');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    final (appt, reminder, remove, notice) = repo.savedAppointments.single;
    expect(appt.doctorUid, _doctorUid);
    expect(appt.hospitalOrClinic, 'City Clinic');
    expect(appt.scheduledAt, DateTime(2026, 12, 16, 10));
    expect(appt.reason, 'Follow-up');
    expect(reminder!.reminderId, 'appt_${appt.appointmentId}');
    expect(reminder.triggerAt, DateTime(2026, 12, 16, 9));
    expect(remove, isFalse);
    expect(notice!.recipientUid, _caregiverUid);
    expect(notice.type, 'appointment');
  });

  testWidgets('Cancelling removes the reminder; caregivers are not alerted about their own changes', (tester) async {
    final repo = _FakeHealthcareRepository()
      ..appointments = [
        AppointmentRecord(
          appointmentId: 'a1',
          patientId: _patientId,
          doctorUid: _doctorUid,
          doctorName: 'Dr. Rao',
          hospitalOrClinic: 'City Clinic',
          scheduledAt: DateTime(2026, 12, 20, 11),
          updatedAt: _now,
        ),
      ];
    await _pump(tester, AppointmentsScreen(patientId: _patientId, clock: () => _now),
        repo: repo, role: UserRole.caregiver);

    await tester.tap(find.byTooltip('Appointment options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel appointment'));
    await tester.pumpAndSettle();
    expect(find.text('Keep It'), findsOneWidget);
    await tester.tap(find.text('Cancel Appointment'));
    await tester.pumpAndSettle();
    final (appt, reminder, remove, notice) = repo.savedAppointments.single;
    expect(appt.status, 'cancelled');
    expect(reminder, isNull);
    expect(remove, isTrue);
    expect(notice, isNull);
  });

  testWidgets('Reports: grouped by month, upload, open, and delete permissions', (tester) async {
    final repo = _FakeHealthcareRepository()
      ..reports = [
        _report('r1', DateTime(2026, 12, 2)),
        _report('r2', DateTime(2026, 11, 20), by: _caregiverUid, type: 'image'),
      ];
    final opened = <Uri>[];
    await _pump(
      tester,
      MedicalReportsScreen(
        patientId: _patientId,
        pickFile: () async => PickedReportFile(name: 'MRI_scan-2026.pdf', bytes: Uint8List(10)),
        openUrl: (u) async {
          opened.add(u);
          return true;
        },
      ),
      repo: repo,
      role: UserRole.caregiver,
    );

    expect(find.text('December 2026'), findsOneWidget);
    expect(find.text('November 2026'), findsOneWidget);
    // The caregiver may delete only what they uploaded.
    expect(find.byTooltip('Delete Report r2'), findsOneWidget);
    expect(find.byTooltip('Delete Report r1'), findsNothing);

    await tester.tap(find.text('Report r1'));
    await tester.pumpAndSettle();
    expect(opened.single.toString(), 'https://example.test/r1');

    await tester.tap(find.text('Upload Report'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextFormField, 'MRI scan 2026'), findsOneWidget);
    await tester.tap(find.text('Upload'));
    await tester.pumpAndSettle();
    expect(repo.uploads.single, {
      'title': 'MRI scan 2026',
      'fileType': 'pdf',
      'contentType': 'application/pdf',
      'by': _caregiverUid,
      'size': 10,
    });
  });

  testWidgets('Caregiver adds a doctor to the care team by email and removes them', (tester) async {
    final repo = _FakeHealthcareRepository();
    final unassignedPatient = _patient(doctors: const []);
    await _pump(
      tester,
      Scaffold(body: PatientsTab(patients: [unassignedPatient], selected: unassignedPatient, onSelect: (_) {})),
      repo: repo,
      role: UserRole.caregiver,
    );

    await _scrollTo(tester, find.text('Care Team'));
    await tester.tap(find.widgetWithText(TextButton, 'Add'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'Dr.Rao@clinic.test');
    await tester.tap(find.text('Find'));
    await tester.pumpAndSettle();
    expect(find.text('Add Dr. Rao?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Add'));
    await tester.pumpAndSettle();
    expect(repo.assigned.single, (_patientId, _doctorUid));

    // With the doctor assigned, they can be removed.
    await _pump(
      tester,
      Scaffold(body: PatientsTab(patients: [_patient()], selected: _patient(), onSelect: (_) {})),
      repo: repo,
      role: UserRole.caregiver,
    );
    await _scrollTo(tester, find.byTooltip('Remove Dr. Rao'));
    await tester.tap(find.byTooltip('Remove Dr. Rao'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Remove'));
    await tester.pumpAndSettle();
    expect(repo.unassigned.single, (_patientId, _doctorUid));
  });
}
