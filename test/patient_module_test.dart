import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/services/offline_write.dart';
import 'package:dementia_care/core/services/patient_media_service.dart';
import 'package:dementia_care/core/services/patient_pairing_store.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/services/tts_service.dart';
import 'package:dementia_care/core/theme/app_theme.dart';
import 'package:dementia_care/features/authentication/services/auth_service.dart';
import 'package:dementia_care/features/emergency_help/presentation/emergency_help_screen.dart';
import 'package:dementia_care/features/memory_lane/presentation/memory_lane_screen.dart';
import 'package:dementia_care/features/my_journal/presentation/my_journal_screen.dart';
import 'package:dementia_care/features/my_people/presentation/my_people_screen.dart';
import 'package:dementia_care/features/profile/presentation/patient_profile_screen.dart';
import 'package:dementia_care/features/reminders/presentation/reminders_screen.dart';
import 'package:dementia_care/features/schedule/domain/patient_task_status.dart';
import 'package:dementia_care/features/schedule/presentation/daily_schedule_screen.dart';
import 'package:dementia_care/shared/models/models.dart';
import 'package:dementia_care/shared/repositories/patient_data_repository.dart';
import 'package:dementia_care/l10n/app_localizations.dart';

const _patientId = 'pat_1';
const _patientUid = 'uid_patient_1';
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

/// Auth fake whose email sign-in returns a fully linked patient session.
class _PatientAuthService implements AuthService {
  @override
  Future<AuthSessionResult> signInWithEmailAndPassword({
    required String email,
    required String password,
    required UserRole expectedRole,
  }) async {
    return AuthSessionResult(
      user: AppUser(
        uid: _patientUid,
        email: email,
        displayName: 'Ramesh',
        role: UserRole.patient,
        linkedPatientId: _patientId,
        createdAt: _now,
        updatedAt: _now,
      ),
      patientProfile: PatientProfile(
        patientId: _patientId,
        patientUid: _patientUid,
        fullName: 'Ramesh Kumar',
        preferredName: 'Ramesh',
        primaryCaregiverUid: _caregiverUid,
        caregiverUids: const [_caregiverUid],
        age: 78,
        emergencyContactName: 'Asha',
        emergencyContactPhone: '+91 98765 43210',
        createdAt: _now,
        updatedAt: _now,
      ),
    );
  }

  @override
  Future<AuthSessionResult?> restoreActiveSession() async => null;

  @override
  Future<void> signOut() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class _FakeTts implements TtsService {
  final List<String> spoken = [];
  int stopCalls = 0;

  @override
  Future<void> speak(String text, {String languageCode = 'en'}) async => spoken.add(text);

  @override
  Future<void> stop() async => stopCalls++;

  @override
  Future<void> dispose() async {}
}

class _FakeRepository implements PatientDataRepository {
  List<MemoryAlbum> albums = [];
  List<MemoryItem> memories = [];
  List<FamiliarPerson> people = [];
  List<JournalEntry> journal = [];
  List<ScheduleActivity> schedules = [];
  List<ReminderItem> reminders = [];

  final List<JournalEntry> addedEntries = [];
  final List<String> deletedEntries = [];
  final List<Map<String, Object?>> scheduleUpdates = [];
  final List<Map<String, Object?>> reminderUpdates = [];
  final List<Map<String, Object?>> notifications = [];
  final List<String> languageUpdates = [];

  @override
  Stream<List<MemoryAlbum>> watchApprovedAlbums(String patientId) => Stream.value(albums);

  @override
  Stream<List<MemoryItem>> watchApprovedMemories(String patientId) => Stream.value(memories);

  @override
  Stream<List<FamiliarPerson>> watchFamiliarPeople(String patientId) => Stream.value(people);

  @override
  Stream<List<JournalEntry>> watchJournalEntries(String patientId) => Stream.value(journal);

  @override
  Future<void> addJournalEntry(JournalEntry entry) async => addedEntries.add(entry);

  @override
  Future<void> updateJournalEntryText({required String entryId, required String textContent}) async {}

  @override
  Future<void> deleteJournalEntry(String entryId) async => deletedEntries.add(entryId);

  final List<(String, String, String)> mediaUpdates = [];

  @override
  Future<void> updateJournalMedia({required String entryId, required String field, required String url}) async =>
      mediaUpdates.add((entryId, field, url));

  @override
  Stream<List<ScheduleActivity>> watchSchedules(String patientId) => Stream.value(schedules);

  @override
  Future<void> updateScheduleStatus({
    required String scheduleId,
    required String status,
    DateTime? completedAt,
    bool? assistanceRequested,
  }) async {
    scheduleUpdates.add({
      'id': scheduleId,
      'status': status,
      'completedAt': completedAt,
      'assistanceRequested': assistanceRequested,
    });
  }

  @override
  Stream<List<ReminderItem>> watchReminders(String patientId) => Stream.value(reminders);

  @override
  Future<void> updateReminderStatus({
    required String reminderId,
    required String status,
    DateTime? postponedUntil,
  }) async {
    reminderUpdates.add({'id': reminderId, 'status': status, 'postponedUntil': postponedUntil});
  }

  @override
  Future<void> sendAssistanceNotification({
    required String recipientUid,
    required String patientId,
    required String title,
    required String body,
    String type = 'schedule_update',
  }) async {
    notifications.add({'to': recipientUid, 'patientId': patientId, 'type': type, 'body': body});
  }

  @override
  Future<void> updateLanguagePreference({
    required String uid,
    required String patientId,
    required String languageCode,
  }) async {
    languageUpdates.add(languageCode);
  }
}

ScheduleActivity _activity(String id, DateTime at, {String status = 'pending'}) => ScheduleActivity(
      scheduleId: id,
      patientId: _patientId,
      title: 'Activity $id',
      scheduledAt: at,
      status: status,
      createdByUid: _caregiverUid,
      updatedAt: _now,
      idempotencyKey: id,
    );

class _Harness {
  _Harness(this.session, this.repository, this.tts);

  final SessionController session;
  final _FakeRepository repository;
  final _FakeTts tts;
}

Future<_Harness> _pumpScreen(
  WidgetTester tester,
  Widget screen, {
  _FakeRepository? repository,
}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);

  final pairingStore = PatientPairingStore(store: _InMemoryStore());
  final session = SessionController(authService: _PatientAuthService(), pairingStore: pairingStore);
  await session.signInWithEmail(email: 'p@test', password: 'x', role: UserRole.patient);
  final repo = repository ?? _FakeRepository();
  final tts = _FakeTts();

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<SessionController>.value(value: session),
        Provider<TtsService>.value(value: tts),
        Provider<PatientDataRepository?>.value(value: repo),
        Provider<PatientMediaService?>.value(value: null),
      ],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.buildTheme(highContrast: false),
        home: screen,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return _Harness(session, repo, tts);
}

void main() {
  group('PatientTaskStatus', () {
    test('pending activities become missed one hour after their time', () {
      expect(
        PatientTaskStatus.effectiveScheduleStatus(_activity('a', _now.subtract(const Duration(minutes: 30))), _now),
        'pending',
      );
      expect(
        PatientTaskStatus.effectiveScheduleStatus(_activity('b', _now.subtract(const Duration(minutes: 61))), _now),
        'missed',
      );
      expect(
        PatientTaskStatus.effectiveScheduleStatus(
          _activity('c', _now.subtract(const Duration(hours: 2)), status: 'postponed'),
          _now,
        ),
        'postponed',
      );
      expect(
        PatientTaskStatus.effectiveScheduleStatus(
          _activity('d', _now.subtract(const Duration(hours: 5)), status: 'completed'),
          _now,
        ),
        'completed',
      );
    });

    test('newlyMissed skips items already stored as missed and today filter sorts', () {
      final items = [
        _activity('late', _now.subtract(const Duration(hours: 2))),
        _activity('stored', _now.subtract(const Duration(hours: 2)), status: 'missed'),
        _activity('yesterday', _now.subtract(const Duration(days: 1))),
        _activity('soon', _now.add(const Duration(hours: 1))),
      ];
      expect(PatientTaskStatus.newlyMissed(items, _now).map((a) => a.scheduleId), ['late', 'yesterday']);
      expect(PatientTaskStatus.todaysActivities(items, _now).map((a) => a.scheduleId), ['late', 'stored', 'soon']);
    });

    test('snoozed reminders use postponedUntil as their due time', () {
      final reminder = ReminderItem(
        reminderId: 'r',
        patientId: _patientId,
        title: 'Tablets',
        triggerAt: _now.subtract(const Duration(minutes: 5)),
        status: 'postponed',
        postponedUntil: _now.add(const Duration(minutes: 10)),
        createdByUid: _caregiverUid,
        updatedAt: _now,
      );
      expect(PatientTaskStatus.reminderDueAt(reminder), _now.add(const Duration(minutes: 10)));
      expect(PatientTaskStatus.isReminderDue(reminder, _now), isFalse);
    });
  });

  group('confirmOrQueue', () {
    test('returns true when the write is acknowledged', () async {
      expect(await confirmOrQueue(Future<void>.value()), isTrue);
    });

    test('returns false while the write is still queued offline', () async {
      final pending = Completer<void>().future;
      expect(await confirmOrQueue(pending, within: const Duration(milliseconds: 10)), isFalse);
    });

    test('rethrows real failures', () async {
      expect(
        confirmOrQueue(Future<void>.error(StateError('permission-denied'))),
        throwsStateError,
      );
    });
  });

  testWidgets('Memory Lane reads a story aloud and respects the read-aloud toggle', (tester) async {
    final repo = _FakeRepository()
      ..memories = [
        MemoryItem(
          memoryId: 'm1',
          albumId: 'a1',
          patientId: _patientId,
          title: 'Wedding Day',
          story: 'You married Lakshmi in Mysuru',
          personName: 'Lakshmi',
          relationship: 'wife',
          isApproved: true,
          createdByUid: _caregiverUid,
          updatedAt: _now,
        ),
      ];
    final h = await _pumpScreen(tester, const MemoryLaneScreen(), repository: repo);

    expect(find.text('Wedding Day'), findsOneWidget);
    await tester.ensureVisible(find.text('Read Story Aloud'));
    await tester.tap(find.text('Read Story Aloud'));
    await tester.pump();
    expect(h.tts.spoken.single, contains('You married Lakshmi in Mysuru'));

    h.session.toggleTts();
    await tester.pump();
    await tester.tap(find.text('Read Story Aloud'));
    await tester.pump();
    expect(h.tts.spoken, hasLength(1));
    expect(find.textContaining('Read aloud is turned off'), findsOneWidget);
  });

  testWidgets('My People speaks name and relationship', (tester) async {
    final repo = _FakeRepository()
      ..people = [
        FamiliarPerson(
          personId: 'p1',
          patientId: _patientId,
          name: 'Asha',
          relationship: 'daughter',
          category: 'family',
          createdByUid: _caregiverUid,
          updatedAt: _now,
        ),
      ];
    final h = await _pumpScreen(tester, const MyPeopleScreen(), repository: repo);

    expect(find.text('Asha'), findsOneWidget);
    await tester.ensureVisible(find.text('Hear Name & Relationship'));
    await tester.tap(find.text('Hear Name & Relationship'));
    await tester.pump();
    expect(h.tts.spoken.single, 'This is Asha, your daughter.');
  });

  testWidgets('My Journal saves text entries and limits edit/delete permissions', (tester) async {
    JournalEntry entry(String id, String author, String text, {bool canDelete = true}) => JournalEntry(
          entryId: id,
          patientId: _patientId,
          authorUid: author,
          textContent: text,
          canPatientDelete: canDelete,
          createdAt: _now,
          updatedAt: _now,
          idempotencyKey: id,
        );
    final repo = _FakeRepository()
      ..journal = [
        entry('e1', _patientUid, 'Walked in the garden'),
        entry('e2', _caregiverUid, 'Lovely lunch today'),
        entry('e3', _patientUid, 'Doctor visit notes', canDelete: false),
      ];
    final h = await _pumpScreen(tester, const MyJournalScreen(), repository: repo);

    expect(find.text('Walked in the garden'), findsOneWidget);
    expect(find.text('From your caregiver'), findsOneWidget);
    // Only the patient's own two entries get an options menu.
    expect(find.byTooltip('Entry options'), findsNWidgets(2));

    // The non-deletable entry offers Change but not Remove.
    final e3Menu = find.descendant(
      of: find.ancestor(of: find.text('Doctor visit notes'), matching: find.byType(Column)).first,
      matching: find.byTooltip('Entry options'),
    );
    await tester.tap(e3Menu);
    await tester.pumpAndSettle();
    expect(find.text('Change'), findsOneWidget);
    expect(find.text('Remove'), findsNothing);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Feeling happy today');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    final added = h.repository.addedEntries.single;
    expect(added.textContent, 'Feeling happy today');
    expect(added.patientId, _patientId);
    expect(added.authorUid, _patientUid);
    expect(added.idempotencyKey, added.entryId);
    expect(find.text('Saved to your journal.'), findsOneWidget);
  });

  testWidgets('Daily Schedule marks done, requests help, and records missed activities', (tester) async {
    final repo = _FakeRepository()
      ..schedules = [
        _activity('breakfast', DateTime(2026, 12, 15, 7, 0)),
        _activity('walk', DateTime(2026, 12, 15, 9, 30)),
        _activity('tablets', DateTime(2026, 12, 15, 8, 0), status: 'completed'),
      ];
    final h = await _pumpScreen(tester, DailyScheduleScreen(clock: () => _now), repository: repo);

    expect(find.text('Tuesday'), findsOneWidget);
    // Overdue breakfast is recorded as missed and the caregiver is told.
    expect(h.repository.scheduleUpdates.first, containsPair('id', 'breakfast'));
    expect(h.repository.scheduleUpdates.first, containsPair('status', 'missed'));
    expect(h.repository.notifications.single, containsPair('type', 'missed_activity'));

    // 'Done' also labels the summary tile and a status chip; target the button.
    await tester.ensureVisible(find.byIcon(Icons.check_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.check_rounded));
    await tester.pumpAndSettle();
    expect(
      h.repository.scheduleUpdates.where((u) => u['id'] == 'walk' && u['status'] == 'completed'),
      hasLength(1),
    );

    await tester.ensureVisible(find.text('I Need Help'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('I Need Help'));
    await tester.pumpAndSettle();
    expect(h.repository.notifications.last, containsPair('type', 'assistance_request'));
    expect(h.repository.notifications.last, containsPair('to', _caregiverUid));
  });

  testWidgets('Reminders announce due items and snooze for 15 minutes', (tester) async {
    final repo = _FakeRepository()
      ..reminders = [
        ReminderItem(
          reminderId: 'r1',
          patientId: _patientId,
          title: 'Take your tablets',
          triggerAt: _now.subtract(const Duration(minutes: 5)),
          createdByUid: _caregiverUid,
          updatedAt: _now,
        ),
      ];
    final h = await _pumpScreen(tester, RemindersScreen(clock: () => _now), repository: repo);

    expect(find.text('Now'), findsOneWidget);
    expect(h.tts.spoken.first, 'Reminder. Take your tablets');

    await tester.tap(find.text('In 15 Min'));
    await tester.pumpAndSettle();
    final update = h.repository.reminderUpdates.single;
    expect(update['status'], 'postponed');
    expect(update['postponedUntil'], _now.add(const Duration(minutes: 15)));
  });

  testWidgets('Profile toggles read aloud and syncs language', (tester) async {
    final h = await _pumpScreen(tester, const PatientProfileScreen());

    expect(find.text('Ramesh'), findsOneWidget);
    expect(find.text('Age 78'), findsOneWidget);

    // Settings sit below About Me and Add-ons now.
    await tester.ensureVisible(find.text('Read Aloud'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Read Aloud'));
    await tester.pumpAndSettle();
    expect(h.session.ttsEnabled, isFalse);
    expect(h.tts.stopCalls, 1);

    await tester.ensureVisible(find.text('ಕನ್ನಡ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ಕನ್ನಡ'));
    await tester.pumpAndSettle();
    expect(h.session.languageCode, 'kn');
    expect(h.repository.languageUpdates, ['kn']);
  });

  testWidgets('Help screen dials the emergency contact and confirms 112', (tester) async {
    final dialed = <String>[];
    await _pumpScreen(
      tester,
      EmergencyHelpScreen(dialer: (n) async {
        dialed.add(n);
        return true;
      }),
    );

    await tester.tap(find.text('Call Asha'));
    await tester.pumpAndSettle();
    expect(dialed, ['+91 98765 43210']);

    await tester.ensureVisible(find.text('Emergency Services (112)'));
    await tester.tap(find.text('Emergency Services (112)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('No, Go Back'));
    await tester.pumpAndSettle();
    expect(dialed, hasLength(1));
  });
}
