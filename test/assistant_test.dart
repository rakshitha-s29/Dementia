import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/services/patient_pairing_store.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/services/tts_service.dart';
import 'package:dementia_care/core/theme/app_theme.dart';
import 'package:dementia_care/features/assistant/data/assistant_chat_store.dart';
import 'package:dementia_care/features/assistant/data/assistant_service.dart';
import 'package:dementia_care/features/assistant/presentation/assistant_controller.dart';
import 'package:dementia_care/features/assistant/domain/assistant_models.dart';
import 'package:dementia_care/features/assistant/presentation/assistant_screen.dart';
import 'package:dementia_care/features/caregiver/data/caregiver_repository.dart';
import 'package:dementia_care/features/healthcare/data/healthcare_repository.dart';
import 'package:dementia_care/shared/models/models.dart';

final _now = DateTime(2026, 12, 18, 10, 0);

AssistantProposal _p(Map<String, dynamic> m) => AssistantProposal.fromMap(m);

int _ids = 0;
String _newId(String c) => '${c}_${_ids++}';

void main() {
  group('confirmed suggestions become records', () {
    test('a daily water reminder for a week, starting today', () {
      final w = buildWrites(
        _p({'type': 'reminders', 'title': 'Drink water', 'time': '16:00', 'startDate': '2026-12-18', 'days': 7}),
        patientId: 'pat_1',
        uid: 'cg',
        now: _now,
        newId: _newId,
      );
      expect(w.reminders, hasLength(7));
      expect(w.reminders.first.triggerAt, DateTime(2026, 12, 18, 16));
      expect(w.reminders.last.triggerAt, DateTime(2026, 12, 24, 16));
      expect(w.reminders.every((r) => r.patientId == 'pat_1' && r.createdByUid == 'cg'), isTrue);
    });

    test('times already passed today are skipped', () {
      final w = buildWrites(
        _p({'type': 'reminders', 'title': 'Pills', 'time': '08:00', 'startDate': '2026-12-18', 'days': 3}),
        patientId: 'pat_1',
        uid: 'cg',
        now: _now,
        newId: _newId,
      );
      expect(w.reminders.map((r) => r.triggerAt.day), [19, 20]);
    });

    test('a schedule item with a reminder 10 minutes before', () {
      final w = buildWrites(
        _p({
          'type': 'schedule',
          'title': 'Morning walk',
          'time': '17:30',
          'startDate': '2026-12-18',
          'days': 2,
          'remindMinutesBefore': 10,
        }),
        patientId: 'pat_1',
        uid: 'cg',
        now: _now,
        newId: _newId,
      );
      expect(w.schedules, hasLength(2));
      expect(w.reminders, hasLength(2));
      expect(w.reminders.first.scheduleId, w.schedules.first.scheduleId);
      expect(w.reminders.first.triggerAt, DateTime(2026, 12, 18, 17, 20));
    });

    test('an appointment gets the usual patient reminder an hour before', () {
      final w = buildWrites(
        _p({
          'type': 'appointment',
          'doctorUid': 'doc1',
          'doctorName': 'Dr. Rao',
          'clinic': 'City Clinic',
          'date': '2026-12-22',
          'time': '11:00',
          'reason': 'Check-up',
        }),
        patientId: 'pat_1',
        uid: 'cg',
        now: _now,
        newId: _newId,
      );
      expect(w.appointment!.scheduledAt, DateTime(2026, 12, 22, 11));
      expect(w.appointment!.doctorUid, 'doc1');
      expect(w.appointmentReminder!.reminderId, startsWith('appt_'));
      expect(w.appointmentReminder!.triggerAt, DateTime(2026, 12, 22, 10));
    });

    test('changing the date moves every repeat; appointments change date and time', () {
      final reminders =
          _p({'type': 'reminders', 'title': 'Water', 'time': '16:00', 'startDate': '2026-12-18', 'days': 3})
              .copyWith(startDate: '2026-12-25', time: '09:30');
      expect(reminders.occurrences, [
        DateTime(2026, 12, 25, 9, 30),
        DateTime(2026, 12, 26, 9, 30),
        DateTime(2026, 12, 27, 9, 30),
      ]);
      final appt = _p({'type': 'appointment', 'doctorName': 'Dr. Rao', 'date': '2026-12-21', 'time': '10:00'})
          .copyWith(date: '2026-12-23', time: '15:15');
      expect(appt.firstAt, DateTime(2026, 12, 23, 15, 15));
      final roundTrip = AssistantProposal.fromMap(appt.toMap());
      expect(roundTrip.describe(), appt.describe());
    });

    test('unknown suggestion types are dropped from replies', () {
      final reply = AssistantReply.fromMap({
        'reply': 'Hi',
        'proposals': [
          {'type': 'deleteEverything'},
          {
            'type': 'cancelReminders',
            'reminderIds': ['r1'],
            'summary': 'water'
          },
        ],
        'advice': {'urgency': 'urgent', 'reason': 'Sudden confusion'},
      });
      expect(reply.proposals.map((p) => p.type), ['cancelReminders']);
      expect(reply.advice!.heading, 'Contact the doctor today');
    });
  });

  group('chat screen', () {
    testWidgets('caregiver asks for a reminder, confirms it, and the next message tells the model', (tester) async {
      final service = _FakeAssistant([
        const AssistantReply(
          text: "I've set up a water reminder at 4 PM for the next 7 days. Tap Confirm to save it.",
          proposals: [
            AssistantProposal(type: 'reminders', title: 'Drink water', time: '16:00', startDate: '2026-12-18', days: 7),
          ],
        ),
        const AssistantReply(text: 'You are welcome!'),
      ]);
      final care = _FakeCare();
      final tts = _FakeTts();
      await _pump(tester, service: service, care: care, tts: tts);

      expect(find.text("Hi! I'm Smriti."), findsOneWidget);
      await tester.tap(find.text('Remind Ramesh to drink water at 4 PM every day'));
      await tester.pumpAndSettle();

      expect(find.text('Daily reminder'), findsOneWidget);
      expect(find.text('Drink water'), findsOneWidget);
      expect(find.textContaining('every day for 7 days'), findsOneWidget);
      expect(tts.spoken.single, contains('water reminder'));
      expect(care.reminders, isEmpty, reason: 'nothing is saved before Confirm');

      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();
      expect(care.reminders, hasLength(7));
      expect(find.text('Saved 7 reminders: Drink water.'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Thanks');
      await tester.tap(find.byTooltip('Send'));
      await tester.pumpAndSettle();
      expect(service.lastHistory.last.text, contains('[In the app: Saved 7 reminders: Drink water.]'));
      expect(find.text('You are welcome!'), findsOneWidget);
    });

    testWidgets('serious advice shows a call button, and the mic sends what was heard', (tester) async {
      final service = _FakeAssistant([
        const AssistantReply(
          text: 'A sudden change like this can mean an infection. Please call the doctor today.',
          advice: AssistantAdvice(
            urgency: 'urgent',
            reason: 'New confusion since yesterday',
            doctorName: 'Dr. Rao',
            doctorPhone: '9876543210',
          ),
        ),
      ]);
      final speech = _FakeSpeech('Ramesh is suddenly very confused since yesterday');
      await _pump(tester, service: service, care: _FakeCare(), tts: _FakeTts(), speech: speech);

      await tester.tap(find.byTooltip('Speak'));
      await tester.pumpAndSettle();
      expect(service.lastHistory.last.text, 'Ramesh is suddenly very confused since yesterday');
      expect(find.text('Contact the doctor today'), findsOneWidget);
      expect(find.text('Call Dr. Rao'), findsOneWidget);
    });

    testWidgets('tapping a suggested follow-up sends it; only the newest reply shows suggestions', (tester) async {
      final service = _FakeAssistant([
        const AssistantReply(
          text: 'Rammu slept 4 h 32 min last night.',
          suggestions: ['Write a note for the doctor', 'Tips for better sleep'],
        ),
        const AssistantReply(
          text: "What's been happening:\n• Slept 4 h 32 min on 17 Dec\nQuestions to ask:\n• Could pain be waking him?",
          suggestions: ['Book a visit this week'],
        ),
      ]);
      await _pump(tester, service: service, care: _FakeCare(), tts: _FakeTts());
      await tester.enterText(find.byType(TextField), 'How did he sleep?');
      await tester.tap(find.byTooltip('Send'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Write a note for the doctor'));
      await tester.pumpAndSettle();
      expect(service.lastHistory.last.text, 'Write a note for the doctor');
      expect(find.textContaining('Questions to ask:'), findsOneWidget);
      expect(find.text('Tips for better sleep'), findsNothing, reason: 'older suggestions are hidden');
      expect(find.text('Book a visit this week'), findsOneWidget);
      expect(find.text('Copy'), findsNWidgets(2));
    });

    testWidgets('leaving the chat keeps it; a later visit reopens the saved chat; New Chat starts fresh',
        (tester) async {
      final store = _FakeStore();
      final sessions = AssistantSessions();
      final service = _FakeAssistant([
        const AssistantReply(
          text: 'I can book that. Tap Confirm.',
          proposals: [
            AssistantProposal(
              type: 'appointment',
              doctorName: 'Dr. Rao',
              date: '2026-12-21',
              time: '10:00',
              reason: 'Check-up',
            ),
          ],
        ),
      ]);
      await _pump(
        tester,
        service: service,
        care: _FakeCare(),
        tts: _FakeTts(),
        store: store,
        sessions: sessions,
        viaButton: true,
      );
      await tester.tap(find.text('Ask Smriti'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Book a check-up next week');
      await tester.tap(find.byTooltip('Send'));
      await tester.pumpAndSettle();
      expect(store.chats.single.title, 'Book a check-up next week');
      expect(store.chats.single.messages, hasLength(2));

      // Leave and come back: the same conversation, card included.
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ask Smriti'));
      await tester.pumpAndSettle();
      expect(find.text('Book a check-up next week'), findsOneWidget);
      expect(find.text('Doctor appointment'), findsOneWidget);

      // A new run of the app (new keeper): the last chat is loaded from storage.
      await tester.pumpWidget(const SizedBox());
      sessions.dispose();
      await _pump(tester,
          service: service, care: _FakeCare(), tts: _FakeTts(), store: store, sessions: AssistantSessions());
      await tester.pumpAndSettle();
      expect(find.text('Book a check-up next week'), findsOneWidget);
      expect(find.textContaining('Mon 21 Dec'), findsOneWidget);

      await tester.tap(find.byTooltip('Previous chats'));
      await tester.pumpAndSettle();
      expect(find.text('Previous chats'), findsOneWidget);
      await tester.tap(find.text('New Chat'));
      await tester.pumpAndSettle();
      expect(find.text("Hi! I'm Smriti."), findsOneWidget);
      expect(store.chats, hasLength(1), reason: 'the old chat stays saved');
    });

    testWidgets('a server problem is shown kindly and the chat keeps working', (tester) async {
      final service = _FakeAssistant([], fail: true);
      await _pump(tester, service: service, care: _FakeCare(), tts: _FakeTts());
      await tester.enterText(find.byType(TextField), 'Hello');
      await tester.tap(find.byTooltip('Send'));
      await tester.pumpAndSettle();
      expect(find.text('The assistant is busy right now.'), findsOneWidget);
    });
  });
}

final _patient = PatientProfile(
  patientId: 'pat_1',
  patientUid: 'uid_p',
  fullName: 'Ramesh Kumar',
  preferredName: 'Ramesh',
  primaryCaregiverUid: 'cg',
  caregiverUids: const ['cg'],
  createdAt: _now,
  updatedAt: _now,
);

Future<void> _pump(
  WidgetTester tester, {
  required AssistantService service,
  required _FakeCare care,
  required TtsService tts,
  SpeechInput? speech,
  AssistantChatStore? store,
  AssistantSessions? sessions,
  bool viaButton = false,
}) async {
  tester.view.physicalSize = const Size(900, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MultiProvider(
    providers: [
      ChangeNotifierProvider<SessionController>.value(
        value: SessionController(pairingStore: PatientPairingStore(store: _MemStore())),
      ),
      Provider<AssistantService?>.value(value: service),
      Provider<CaregiverRepository?>.value(value: care),
      Provider<HealthcareRepository?>.value(value: null),
      Provider<TtsService?>.value(value: tts),
      Provider<SpeechInput?>.value(value: speech ?? _FakeSpeech('')),
      Provider<AssistantChatStore?>.value(value: store),
      Provider<AssistantSessions?>.value(value: sessions),
    ],
    child: MaterialApp(
      theme: AppTheme.buildTheme(highContrast: false),
      // viaButton: a page with the dashboard's button, so the chat can be left and reopened.
      home: viaButton
          ? Scaffold(body: Center(child: AskSmritiButton(patient: _patient)))
          : AssistantScreen(patient: _patient, clock: () => _now),
    ),
  ));
  await tester.pumpAndSettle();
}

class _FakeAssistant implements AssistantService {
  _FakeAssistant(this.replies, {this.fail = false});

  final List<AssistantReply> replies;
  final bool fail;
  List<ChatTurn> lastHistory = const [];

  @override
  Future<AssistantReply> ask({required String patientId, required List<ChatTurn> history}) async {
    lastHistory = history;
    if (fail) throw const AssistantFailure('The assistant is busy right now.');
    return replies.removeAt(0);
  }
}

class _FakeCare implements CaregiverRepository {
  final reminders = <ReminderItem>[];
  final schedules = <ScheduleActivity>[];
  var _n = 0;

  @override
  String newId(String collection) => '${collection}_${_n++}';

  @override
  Future<void> saveReminders(List<ReminderItem> items) async => reminders.addAll(items);

  @override
  Future<void> saveSchedules(List<ScheduleActivity> items) async => schedules.addAll(items);

  @override
  Future<void> deleteReminder(String reminderId) async => reminders.removeWhere((r) => r.reminderId == reminderId);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeTts implements TtsService {
  final spoken = <String>[];

  @override
  Future<void> speak(String text, {String languageCode = 'en'}) async => spoken.add(text);

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {}
}

class _FakeSpeech implements SpeechInput {
  _FakeSpeech(this.words);

  final String words;

  @override
  Future<bool> start({required String languageCode, required void Function(String text, bool isFinal) onText}) async {
    if (words.isEmpty) return true;
    Future<void>.delayed(const Duration(milliseconds: 10), () => onText(words, true));
    return true;
  }

  @override
  Future<void> stop() async {}
}

class _MemStore implements KeyValueSecureStore {
  final _data = <String, String>{};

  @override
  Future<String?> read(String key) async => _data[key];

  @override
  Future<void> write(String key, String value) async => _data[key] = value;

  @override
  Future<void> delete(String key) async => _data.remove(key);
}

class _FakeStore implements AssistantChatStore {
  final chats = <SavedChat>[];
  var _n = 0;

  @override
  Stream<List<SavedChat>> watchChats({required String caregiverUid, required String patientId}) => Stream.value(
        chats.where((c) => c.caregiverUid == caregiverUid && c.patientId == patientId).toList()
          ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt)),
      );

  @override
  Future<SavedChat?> load(String chatId) async => chats.where((c) => c.chatId == chatId).firstOrNull;

  @override
  Future<void> save(SavedChat chat) async {
    chats.removeWhere((c) => c.chatId == chat.chatId);
    chats.add(chat);
  }

  @override
  Future<void> delete(String chatId) async => chats.removeWhere((c) => c.chatId == chatId);

  @override
  String newId() => 'chat_${_n++}';
}
