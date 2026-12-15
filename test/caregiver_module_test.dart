import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/services/patient_media_service.dart';
import 'package:dementia_care/core/services/secure_pin_service.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/services/tts_service.dart';
import 'package:dementia_care/core/theme/app_theme.dart';
import 'package:dementia_care/features/authentication/services/auth_service.dart';
import 'package:dementia_care/features/caregiver/data/caregiver_repository.dart';
import 'package:dementia_care/features/caregiver/presentation/caregiver_dashboard_screen.dart';
import 'package:dementia_care/features/caregiver/presentation/media_fields.dart';
import 'package:dementia_care/features/caregiver/presentation/memory_curation_screen.dart';
import 'package:dementia_care/features/caregiver/presentation/people_curation_screen.dart';
import 'package:dementia_care/features/cognitive_games/data/game_repository.dart';
import 'package:dementia_care/features/cognitive_games/domain/game_catalog.dart';
import 'package:dementia_care/features/cognitive_games/presentation/cognitive_games_screen.dart';
import 'package:dementia_care/shared/models/models.dart';
import 'package:dementia_care/shared/widgets/input_rules.dart';

const _caregiverUid = 'uid_caregiver';
const _patientId = 'pat_1';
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

PatientProfile _patient({List<String> assigned = const [], int limit = 5}) => PatientProfile(
      patientId: _patientId,
      patientUid: 'uid_patient_1',
      fullName: 'Ramesh Kumar',
      preferredName: 'Ramesh',
      primaryCaregiverUid: _caregiverUid,
      caregiverUids: const [_caregiverUid],
      age: 78,
      dailyActivityLimit: limit,
      preferredActivities: assigned,
      maxAllowedDifficulty: 'intermediate',
      emergencyContactName: 'Asha',
      emergencyContactPhone: '+91 98765 43210',
      createdAt: _now,
      updatedAt: _now,
    );

class _Auth implements AuthService {
  _Auth(this.role, {this.profile});

  final UserRole role;
  final PatientProfile? profile;

  /// When set, patient creation fails with this message.
  String? createFailure;
  final List<Map<String, Object?>> createCalls = [];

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
    createCalls.add({'age': age, 'pin': pin, 'phone': emergencyContactPhone});
    if (createFailure != null) throw AuthFailure(createFailure!);
    return PatientProvisioningResult(
      patientProfile: _patient(),
      patientLoginEmail: 'patient.ramesh.123456@smriticare.local',
      assistedCredential: 'Secret123!',
    );
  }

  @override
  Future<AuthSessionResult> signInWithEmailAndPassword({
    required String email,
    required String password,
    required UserRole expectedRole,
  }) async {
    return AuthSessionResult(
      user: AppUser(
        uid: role == UserRole.caregiver ? _caregiverUid : 'uid_patient_1',
        email: email,
        displayName: role == UserRole.caregiver ? 'Asha Caregiver' : 'Ramesh',
        role: role,
        linkedPatientId: role == UserRole.patient ? _patientId : null,
        createdAt: _now,
        updatedAt: _now,
      ),
      patientProfile: profile,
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

class _FakeCaregiverRepository implements CaregiverRepository {
  List<PatientProfile> patients = [_patient()];
  List<MemoryAlbum> albums = [];
  List<MemoryItem> memories = [];
  List<FamiliarPerson> people = [];
  List<ScheduleActivity> schedules = [];
  List<ReminderItem> reminders = [];
  List<GameSession> sessions = [];
  List<CaregiverFeedback> feedback = [];
  List<AppNotification> notifications = [];

  final List<(String, Map<String, Object?>)> patientUpdates = [];
  final List<Object> saved = [];
  final List<String> deleted = [];
  final List<(String, bool)> approvals = [];
  final List<String> completed = [];
  final List<String> readIds = [];
  int _id = 0;

  @override
  String newId(String collection) => '${collection}_${_id++}';

  @override
  Stream<List<PatientProfile>> watchPatients(String caregiverUid) => Stream.value(patients);

  @override
  Future<void> updatePatient(String patientId, Map<String, Object?> fields) async =>
      patientUpdates.add((patientId, fields));

  @override
  Stream<List<MemoryAlbum>> watchAlbums(String patientId) => Stream.value(albums);

  @override
  Future<void> saveAlbum(MemoryAlbum album) async => saved.add(album);

  @override
  Future<void> deleteAlbum({required String patientId, required String albumId}) async => deleted.add(albumId);

  @override
  Stream<List<MemoryItem>> watchMemories(String patientId) => Stream.value(memories);

  @override
  Future<void> saveMemory(MemoryItem memory) async => saved.add(memory);

  @override
  Future<void> setMemoryApproved(String memoryId, bool approved) async => approvals.add((memoryId, approved));

  @override
  Future<void> deleteMemory(String memoryId) async => deleted.add(memoryId);

  @override
  Stream<List<FamiliarPerson>> watchPeople(String patientId) => Stream.value(people);

  @override
  Future<void> savePerson(FamiliarPerson person) async => saved.add(person);

  @override
  Future<void> deletePerson(String personId) async => deleted.add(personId);

  @override
  Stream<List<ScheduleActivity>> watchSchedules(String patientId) => Stream.value(schedules);

  @override
  Future<void> saveSchedules(List<ScheduleActivity> activities) async => saved.addAll(activities);

  @override
  Future<void> markScheduleCompleted(String scheduleId, DateTime at) async => completed.add(scheduleId);

  @override
  Future<void> deleteSchedule(String scheduleId) async => deleted.add(scheduleId);

  @override
  Stream<List<ReminderItem>> watchReminders(String patientId) => Stream.value(reminders);

  @override
  Future<void> saveReminders(List<ReminderItem> items) async => saved.addAll(items);

  @override
  Future<void> deleteReminder(String reminderId) async => deleted.add(reminderId);

  @override
  Stream<List<GameSession>> watchGameSessions(String patientId) => Stream.value(sessions);

  @override
  Stream<List<AiRecommendation>> watchRecommendations(String patientId) => Stream.value(const []);

  @override
  Stream<List<CaregiverFeedback>> watchFeedback(String patientId) => Stream.value(feedback);

  @override
  Future<void> saveFeedback(CaregiverFeedback f) async => saved.add(f);

  @override
  Stream<List<AppNotification>> watchNotifications(String recipientUid) => Stream.value(notifications);

  @override
  Future<void> markNotificationRead(String notificationId) async => readIds.add(notificationId);
}

class _FakeGames implements GameRepository {
  @override
  Stream<List<GameSession>> watchSessions(String patientId) => Stream.value(const []);

  @override
  Future<void> saveSession(GameSession session) async {}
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

Future<SessionController> _pump(
  WidgetTester tester,
  Widget home, {
  required _FakeCaregiverRepository repo,
  UserRole role = UserRole.caregiver,
  PatientProfile? patientProfile,
  _Auth? auth,
}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);

  final pinService = SecurePinService(store: _InMemoryStore());
  final session = SessionController(authService: auth ?? _Auth(role, profile: patientProfile), pinService: pinService);
  await session.signInWithEmail(email: 'x@test', password: 'x', role: role);

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<SessionController>.value(value: session),
        Provider<TtsService>.value(value: _FakeTts()),
        Provider<CaregiverRepository?>.value(value: repo),
        Provider<GameRepository?>.value(value: _FakeGames()),
        Provider<PatientMediaService?>.value(value: null),
      ],
      child: MaterialApp(theme: AppTheme.buildTheme(highContrast: false), home: home),
    ),
  );
  await tester.pumpAndSettle();
  return session;
}

/// Scrolls the page's main list (or the list inside [within]) until [target]
/// is actually on screen, not just built in the list's cache area.
Future<void> _scrollTo(WidgetTester tester, Finder target, {Finder? within}) async {
  final scrollable = within == null
      ? find.byType(Scrollable).first
      : find.descendant(of: within, matching: find.byType(Scrollable)).first;
  await tester.scrollUntilVisible(target, 300, scrollable: scrollable);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
}

Future<void> _openTab(WidgetTester tester, String label) async {
  await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text(label)));
  await tester.pumpAndSettle();
}

String _format(List<TextInputFormatter> rules, String typed) {
  var value = TextEditingValue.empty;
  for (final ch in typed.split('')) {
    var next = TextEditingValue(text: value.text + ch, selection: TextSelection.collapsed(offset: value.text.length + 1));
    for (final rule in rules) {
      next = rule.formatEditUpdate(value, next);
    }
    value = next;
  }
  return value.text;
}

void main() {
  group('InputRules', () {
    test('age, PIN, and phone fields drop letters as they are typed', () {
      expect(_format(InputRules.age, 'sda78x'), '78');
      expect(_format(InputRules.age, '12345'), '123');
      expect(_format(InputRules.pin, '1a2b3c4d5'), '1234');
      expect(_format(InputRules.phone, 'sdf+91 98765-43210'), '+919876543210');
      expect(_format(InputRules.phone, '98+76'), '9876', reason: '+ only allowed first');
    });

    test('validators', () {
      expect(InputRules.optionalAge(''), isNull);
      expect(InputRules.optionalAge('78'), isNull);
      expect(InputRules.optionalAge('0'), isNotNull);
      expect(InputRules.optionalAge('150'), isNotNull);
      expect(InputRules.phoneNumber(''), isNull);
      expect(InputRules.phoneNumber('', required: true), 'Required');
      expect(InputRules.phoneNumber('+919876543210'), isNull);
      expect(InputRules.phoneNumber('9876543210'), isNull);
      expect(InputRules.phoneNumber('12345'), isNotNull);
    });
  });

  testWidgets('Create patient: letters are ignored and failures stay visible in the dialog', (tester) async {
    final auth = _Auth(UserRole.caregiver)..createFailure = 'Firebase refused to save the patient (permission denied).';
    final repo = _FakeCaregiverRepository()..patients = [];
    await _pump(tester, CaregiverDashboardScreen(clock: () => _now), repo: repo, auth: auth);
    await _openTab(tester, 'Patients');

    await tester.tap(find.text('Create & Link Patient Profile'));
    await tester.pumpAndSettle();
    Finder field(String label) => find.widgetWithText(TextFormField, label);
    await tester.enterText(field('Patient Full Name (Dummy/Test)'), 'Ramesh Kumar');
    await tester.enterText(field('Preferred Name'), 'Ramesh');
    await tester.enterText(field('Age (optional)'), 'sda');
    await tester.enterText(field('4-Digit Patient PIN'), 'ab12');
    expect(find.text('sda'), findsNothing, reason: 'letters are filtered from age');
    await tester.enterText(field('Age (optional)'), '78');
    await tester.enterText(field('4-Digit Patient PIN'), '2580');
    await tester.enterText(field('Emergency Contact Phone'), 'sdf');
    expect(find.text('sdf'), findsNothing, reason: 'letters are filtered from phone');
    await tester.enterText(field('Emergency Contact Phone'), '+919876543210');

    await tester.tap(find.text('Create Patient'));
    await tester.pumpAndSettle();
    expect(auth.createCalls.single, {'age': 78, 'pin': '2580', 'phone': '+919876543210'});
    // Still open, with the reason shown inside the dialog.
    expect(find.text('Create & Link Patient'), findsOneWidget);
    expect(find.textContaining('permission denied'), findsOneWidget);

    auth.createFailure = null;
    await tester.tap(find.text('Create Patient'));
    await tester.pumpAndSettle();
    expect(find.text('Patient Linked Successfully'), findsOneWidget);
  });

  testWidgets('Overview shows unread alerts, marks them read, and summarises today', (tester) async {
    final repo = _FakeCaregiverRepository()
      ..notifications = [
        AppNotification(
          notificationId: 'n1',
          recipientUid: _caregiverUid,
          patientId: _patientId,
          type: 'missed_activity',
          title: 'Missed activity',
          body: 'Breakfast was not marked done.',
          createdAt: _now,
        ),
        AppNotification(
          notificationId: 'n2',
          recipientUid: _caregiverUid,
          patientId: _patientId,
          type: 'assistance_request',
          title: 'Help requested',
          body: 'Help is needed.',
          createdAt: _now,
        ),
      ]
      ..schedules = [
        _activity('a', DateTime(2026, 12, 15, 7)),
        _activity('b', DateTime(2026, 12, 15, 8), status: 'completed'),
      ];
    await _pump(tester, CaregiverDashboardScreen(clock: () => _now), repo: repo);

    expect(find.text('Signed in as Asha Caregiver'), findsOneWidget);
    expect(find.text('Alerts (2 new)'), findsOneWidget);
    expect(find.text('Today for Ramesh'), findsOneWidget);
    expect(find.text('1 of 2 activities done · 1 missed'), findsOneWidget);

    await tester.tap(find.text('Mark all read'));
    await tester.pumpAndSettle();
    expect(repo.readIds, unorderedEquals(['n1', 'n2']));
  });

  testWidgets('Patients tab edits details and resets the PIN', (tester) async {
    final repo = _FakeCaregiverRepository();
    await _pump(tester, CaregiverDashboardScreen(clock: () => _now), repo: repo);
    await _openTab(tester, 'Patients');

    expect(find.text('Create & Link Patient Profile'), findsOneWidget);
    await tester.tap(find.text('Edit Details'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Ramesh'), 'Ramu');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    final (id, fields) = repo.patientUpdates.single;
    expect(id, _patientId);
    expect(fields['preferredName'], 'Ramu');
    expect(fields['age'], 78);
    expect(fields['emergencyContactPhone'], '+919876543210', reason: 'legacy spaces are stripped');

    await tester.tap(find.text('Reset PIN'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), '4321');
    await tester.enterText(find.byType(TextFormField).at(1), '4321');
    await tester.tap(find.text('Set PIN'));
    await tester.pumpAndSettle();
    final pinFields = repo.patientUpdates.last.$2;
    expect(
      SecurePinService.verifyPin(
        pin: '4321',
        salt: pinFields['pinSalt']! as String,
        expectedHash: pinFields['pinHash']! as String,
      ),
      isTrue,
    );
    expect(find.text('PIN Updated'), findsOneWidget);
  });

  testWidgets('Activities tab sets limits, assigns games, and records feedback', (tester) async {
    final repo = _FakeCaregiverRepository()
      ..sessions = [
        GameSession(
          sessionId: 's1',
          patientId: _patientId,
          gameId: GameIds.matchingCards,
          difficulty: DifficultyLevel.beginner,
          score: 75,
          accuracy: 0.75,
          attempts: 4,
          completionTimeSeconds: 95,
          completedAt: _now,
          updatedAt: _now,
          idempotencyKey: 's1',
        ),
      ];
    await _pump(tester, CaregiverDashboardScreen(clock: () => _now), repo: repo);
    await _openTab(tester, 'Activities');

    await tester.tap(find.byTooltip('More games per day'));
    await tester.pumpAndSettle();
    expect(repo.patientUpdates.last.$2, {'dailyActivityLimit': 6});

    await tester.tap(find.widgetWithText(FilterChip, 'Find the Difference'));
    await tester.pumpAndSettle();
    expect(repo.patientUpdates.last.$2['preferredActivities'], [GameIds.matchingCards, GameIds.sequenceGame]);
    expect(find.textContaining('Highest level allowed: Medium'), findsOneWidget);

    // Let the "updated" snackbars clear so they don't cover the list.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await _scrollTo(tester, find.text('Add Feedback'));
    expect(find.textContaining('Score 75 · Accuracy 75% · 4 tries · 1m 35s'), findsOneWidget);
    await tester.tap(find.text('Add Feedback'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enjoyed it'));
    await tester.enterText(find.byType(TextField), 'Smiled a lot');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    final fb = repo.saved.whereType<CaregiverFeedback>().single;
    expect(fb.sessionId, 's1');
    expect(fb.moodTag, 'enjoyed');
    expect(fb.comment, 'Smiled a lot');
  });

  testWidgets('Schedule tab adds a week of activities with reminders, marks done, deletes', (tester) async {
    final repo = _FakeCaregiverRepository()
      ..schedules = [_activity('walk', DateTime(2026, 12, 15, 11))]
      ..reminders = [
        ReminderItem(
          reminderId: 'r_walk',
          patientId: _patientId,
          scheduleId: 'walk',
          title: 'Walk',
          triggerAt: DateTime(2026, 12, 15, 11),
          createdByUid: _caregiverUid,
          updatedAt: _now,
        ),
      ];
    await _pump(tester, CaregiverDashboardScreen(clock: () => _now), repo: repo);
    await _openTab(tester, 'Schedule');

    expect(find.text('Activity walk'), findsOneWidget);
    expect(find.text('0 done · 0 missed · 1 to do'), findsOneWidget);

    await tester.tap(find.text('Add Activity'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Activity'), 'Morning tablets');
    await tester.tap(find.text('Repeat every day for a week'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    final added = repo.saved.whereType<ScheduleActivity>().toList();
    final addedReminders = repo.saved.whereType<ReminderItem>().toList();
    expect(added, hasLength(7));
    expect(added.first.scheduledAt, DateTime(2026, 12, 15, 9));
    expect(added.last.scheduledAt, DateTime(2026, 12, 21, 9));
    expect(addedReminders, hasLength(7));
    expect(addedReminders.first.scheduleId, added.first.scheduleId);
    expect(addedReminders.first.triggerAt, added.first.scheduledAt);

    await tester.tap(find.byTooltip('Options for Activity walk'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark as done'));
    await tester.pumpAndSettle();
    expect(repo.completed, ['walk']);

    await tester.tap(find.byTooltip('Options for Activity walk'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete').last);
    await tester.pumpAndSettle();
    expect(find.text('This also removes its reminder.'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(repo.deleted, unorderedEquals(['walk', 'r_walk']));
  });

  testWidgets('Memory curation creates albums, toggles approval, and saves memories', (tester) async {
    final album = MemoryAlbum(
      albumId: 'al1',
      patientId: _patientId,
      title: 'Family',
      createdByUid: _caregiverUid,
      updatedAt: _now,
    );
    final repo = _FakeCaregiverRepository()
      ..albums = [album]
      ..memories = [
        MemoryItem(
          memoryId: 'm1',
          albumId: 'al1',
          patientId: _patientId,
          title: 'Wedding Day',
          story: 'A lovely day',
          createdByUid: _caregiverUid,
          updatedAt: _now,
        ),
      ];
    await _pump(tester, const MemoryCurationScreen(patientId: _patientId), repo: repo);

    expect(find.text('Approved — patient can see'), findsOneWidget);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(repo.approvals.single, ('m1', false));

    await tester.tap(find.text('New Album'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Village Home');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(repo.saved.whereType<MemoryAlbum>().single.title, 'Village Home');
    await tester.pump(const Duration(seconds: 5)); // let the "saved" snackbar clear
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add Memory'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Title'), 'First bicycle');
    await tester.enterText(find.widgetWithText(TextFormField, 'Story'), 'Bought in 1965');
    final save = find.text('Save Memory');
    await _scrollTo(tester, save, within: find.byType(Form));
    await tester.tap(save);
    await tester.pumpAndSettle();
    final memory = repo.saved.whereType<MemoryItem>().single;
    expect(memory.title, 'First bicycle');
    expect(memory.albumId, 'al1');
    expect(memory.isApproved, isTrue);
    expect(memory.photoUrl, isNull);
  });

  testWidgets('People curation saves a familiar person', (tester) async {
    final repo = _FakeCaregiverRepository();
    await _pump(tester, const PeopleCurationScreen(patientId: _patientId), repo: repo);

    await tester.tap(find.text('Add Person'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Name'), 'Asha');
    await tester.enterText(find.widgetWithText(TextFormField, 'Relationship'), 'daughter');
    final save = find.widgetWithText(FilledButton, 'Save');
    await _scrollTo(tester, save, within: find.byType(Form));
    await tester.tap(save);
    await tester.pumpAndSettle();
    final person = repo.saved.whereType<FamiliarPerson>().single;
    expect(person.name, 'Asha');
    expect(person.relationship, 'daughter');
    expect(person.category, 'family');
    expect(person.audioIntroUrl, isNull);
  });

  testWidgets('A new curated photo is never stored as a phone-local path', (tester) async {
    await _pump(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () async {
            await expectLater(
              resolveCuratedMedia(
                context,
                value: const MediaValue(localPath: '/tmp/photo.jpg'),
                patientId: _patientId,
                area: 'memories',
                contentType: 'image/jpeg',
              ),
              throwsStateError,
            );
          },
          child: const Text('go'),
        ),
      ),
      repo: _FakeCaregiverRepository(),
    );
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
  });

  testWidgets('Patient games hub only lists the games the caregiver assigned', (tester) async {
    await _pump(
      tester,
      CognitiveGamesScreen(clock: () => _now),
      repo: _FakeCaregiverRepository(),
      role: UserRole.patient,
      patientProfile: _patient(assigned: [GameIds.matchingCards]),
    );
    expect(find.text('Play Matching Cards'), findsOneWidget);
    expect(find.text('Play Find the Difference'), findsNothing);
    expect(find.text('Play Sequence & Remember'), findsNothing);
  });
}
