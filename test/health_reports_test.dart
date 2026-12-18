import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/services/patient_pairing_store.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/theme/app_theme.dart';
import 'package:dementia_care/features/authentication/services/auth_service.dart';
import 'package:dementia_care/features/caregiver/data/caregiver_repository.dart';
import 'package:dementia_care/features/health_data/data/health_repository.dart';
import 'package:dementia_care/features/health_data/domain/daily_health.dart';
import 'package:dementia_care/features/health_data/domain/health_metrics.dart';
import 'package:dementia_care/features/health_data/domain/sleep_status.dart';
import 'package:dementia_care/features/health_data/presentation/caregiver_health_card.dart';
import 'package:dementia_care/features/health_data/presentation/patient_sleep_card.dart';
import 'package:dementia_care/features/reports/domain/engagement_report.dart';
import 'package:dementia_care/features/weekly_reports/data/weekly_report_repository.dart';
import 'package:dementia_care/features/weekly_reports/domain/weekly_report.dart';
import 'package:dementia_care/features/weekly_reports/presentation/weekly_report_editor.dart';
import 'package:dementia_care/features/weekly_reports/presentation/weekly_reports_screen.dart';
import 'package:dementia_care/l10n/app_localizations.dart';
import 'package:dementia_care/shared/models/models.dart';

/// Thursday afternoon.
final _now = DateTime(2026, 12, 17, 15, 0);

HealthSample _at(HealthKind kind, DateTime t, num value, {String source = 'NoiseFit'}) =>
    HealthSample(kind: kind, from: t, to: t, value: value, source: source);

DailyHealth _night(String date, int minutes, {int steps = 0, int? oxygenMin}) => DailyHealth(
      patientId: 'pat_1',
      date: date,
      syncedAt: _now,
      sleepMinutes: minutes,
      steps: steps,
      oxygenAvg: oxygenMin == null ? null : 95,
      oxygenMin: oxygenMin,
    );

/// Four usual nights of 7 h 30 min, then a 5-hour night ending this morning.
List<DailyHealth> _shortWeek() => [
      _night('2026-12-13', 450, steps: 5000),
      _night('2026-12-14', 450, steps: 5200),
      _night('2026-12-15', 450, steps: 4800),
      _night('2026-12-16', 450, steps: 5000),
      _night('2026-12-17', 300, steps: 3000),
    ];

void main() {
  group('more readings from Health Connect', () {
    test('heart rate, oxygen, calories, breathing, blood pressure, weight and water are summed up per day', () {
      final d = DateTime(2026, 12, 17);
      final days = const HealthSummarizer().summarize(
        patientId: 'pat_1',
        samples: [
          _at(HealthKind.heartRate, d.add(const Duration(hours: 10)), 70),
          _at(HealthKind.heartRate, d.add(const Duration(hours: 12)), 90),
          _at(HealthKind.heartRate, d.add(const Duration(hours: 14)), 110),
          _at(HealthKind.heartRate, d.add(const Duration(hours: 15)), 300), // a glitch: dropped
          _at(HealthKind.bloodOxygen, d.add(const Duration(hours: 2)), 0.95), // saved as a fraction
          _at(HealthKind.bloodOxygen, d.add(const Duration(hours: 3)), 97),
          _at(HealthKind.totalCalories, d.add(const Duration(hours: 8)), 1800),
          _at(HealthKind.totalCalories, d.add(const Duration(hours: 20)), 200),
          _at(HealthKind.totalCalories, d.add(const Duration(hours: 20)), 1500, source: 'Phone'),
          _at(HealthKind.respiratoryRate, d.add(const Duration(hours: 2)), 14),
          _at(HealthKind.respiratoryRate, d.add(const Duration(hours: 4)), 16),
          _at(HealthKind.bloodPressureSystolic, d.add(const Duration(hours: 9)), 120),
          _at(HealthKind.bloodPressureDiastolic, d.add(const Duration(hours: 9)), 80),
          _at(HealthKind.bloodPressureSystolic, d.add(const Duration(hours: 18)), 130),
          _at(HealthKind.bloodPressureDiastolic, d.add(const Duration(hours: 18)), 85),
          _at(HealthKind.weight, d.add(const Duration(hours: 7)), 61.24),
          _at(HealthKind.water, d.add(const Duration(hours: 9)), 0.25),
          _at(HealthKind.water, d.add(const Duration(hours: 13)), 0.5),
        ],
        stepsByDay: const {},
        from: d,
        to: _now,
        now: _now,
      );
      final day = days.single;
      expect((day.heartRateAvg, day.heartRateMin, day.heartRateMax), (90, 70, 110));
      expect((day.oxygenAvg, day.oxygenMin), (96, 95));
      expect(day.totalCalories, 2000, reason: 'the app with the larger total, not both added');
      expect(day.respiratoryRate, 15.0);
      expect((day.systolic, day.diastolic), (130, 85), reason: 'the last reading of the day');
      expect(day.weightKg, 61.2);
      expect(day.waterMl, 750);
      expect(day.isEmpty, isFalse, reason: 'a day with only vitals is still saved');

      final back = DailyHealth.fromMap(day.toMap());
      expect((back.heartRateAvg, back.oxygenMin, back.totalCalories, back.waterMl, back.weightKg),
          (90, 95, 2000, 750, 61.2));
    });

    test('the list of what a band can share says what has arrived', () {
      final days = [_night('2026-12-17', 400)];
      expect(HealthMetric.sleep.present(days), isTrue);
      expect(HealthMetric.oxygen.present(days), isFalse);
      expect(latestVitals([..._shortWeek(), _night('2026-12-17', 300, oxygenMin: 91)], now: _now).single.label,
          'Blood oxygen');
    });
  });

  group('sleep colours', () {
    test('until there are 3 nights, sleep is compared with 7 hours', () {
      final check = checkSleep(_night('2026-12-17', 400), [_night('2026-12-16', 300)])!;
      expect(check.usualFromOwnNights, isFalse);
      expect(check.usualMinutes, 420);
      expect(check.level, SleepLevel.good, reason: '400 of 420 minutes is over 95%');
    });

    test('green, yellow, orange and red follow the share of their usual sleep', () {
      final before = [for (var d = 10; d <= 16; d++) _night('2026-12-$d', 450)];
      SleepLevel level(int minutes) => checkSleep(_night('2026-12-17', minutes), before)!.level;
      expect(level(440), SleepLevel.good);
      expect(level(400), SleepLevel.slightlyLow); // 89%
      expect(level(330), SleepLevel.low); // 73%
      expect(level(300), SleepLevel.veryLow); // 67%
      expect(checkSleep(_night('2026-12-17', 440), before)!.usualMinutes, 450);
    });

    test('a short night is never green, even when short nights are usual for them', () {
      final before = [for (var d = 10; d <= 16; d++) _night('2026-12-$d', 300)];
      expect(checkSleep(_night('2026-12-17', 300), before)!.level, SleepLevel.slightlyLow, reason: 'under 6 h');
      expect(checkSleep(_night('2026-12-17', 230), before)!.level, SleepLevel.veryLow, reason: 'under 4 h');
    });

    test('a week is counted by colour, and the notes say how short last night was', () {
      final days = _shortWeek();
      final stats = HealthPeriodStats.of(days, start: DateTime(2026, 12, 13), end: DateTime(2026, 12, 18));
      expect(stats.nightsWithSleep, 5);
      expect(stats.nights(SleepLevel.good), 4);
      expect(stats.nights(SleepLevel.veryLow), 1);
      expect(stats.poorNights, 1);
      expect(stats.averageSleepMinutes, 420);
      expect(stats.averageSteps, 4600);
      expect(
        healthNotes(days, name: 'Ramesh', now: _now),
        contains('Ramesh slept 5 h 00 min last night: much less than usual (usual 7 h 30 min).'),
      );
    });

    test('low blood oxygen is mentioned with a word of caution', () {
      final notes = healthNotes([_night('2026-12-16', 450, oxygenMin: 87)], name: 'Ramesh', now: _now);
      expect(notes.single, startsWith('Blood oxygen dipped below 90% on 1 day this week (lowest 87%).'));
    });
  });

  group('patient board', () {
    testWidgets('shows last night in words and colour, the week, and today\'s steps', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pumpPatient(tester, _HealthRepo(_shortWeek()));
      expect(find.text('How you are doing'), findsOneWidget);
      expect(find.text('You slept 5 h 0 min last night'), findsOneWidget);
      expect(find.text('Much less sleep than usual'), findsOneWidget);
      expect(find.text('Take a short rest today, and go to bed at your usual time.'), findsOneWidget);
      expect(find.text('You usually sleep 7 h 30 min'), findsOneWidget);
      expect(find.text('Today: 3,000 steps'), findsOneWidget);
      expect(find.text('Your sleep this week'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp(r'Thu: 5 h 0 min, Much less sleep than usual')), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('speaks Kannada when the app is in Kannada', (tester) async {
      await _pumpPatient(tester, _HealthRepo(_shortWeek()), locale: const Locale('kn'));
      expect(find.text('ಎಂದಿಗಿಂತ ತುಂಬಾ ಕಡಿಮೆ ನಿದ್ರೆ'), findsOneWidget);
      expect(find.text('ನೀವು ನಿನ್ನೆ ರಾತ್ರಿ 5 ಗಂಟೆ 0 ನಿಮಿಷ ನಿದ್ರಿಸಿದ್ದೀರಿ'), findsOneWidget);
    });

    testWidgets('fits a small phone with larger text in Kannada', (tester) async {
      await _pumpPatient(tester, _HealthRepo(_shortWeek()),
          locale: const Locale('kn'), size: const Size(360, 1400), textScale: 1.25);
      expect(tester.takeException(), isNull);
      expect(find.text('ನೀವು ಹೇಗಿದ್ದೀರಿ'), findsOneWidget);
    });

    testWidgets('stays hidden until the band has shared something this week', (tester) async {
      await _pumpPatient(tester, _HealthRepo([_night('2026-12-01', 450)]));
      expect(find.text('How you are doing'), findsNothing);
    });

    testWidgets('says when last night has not arrived yet', (tester) async {
      await _pumpPatient(tester, _HealthRepo(_shortWeek().sublist(0, 4)));
      expect(find.text('Last night\'s sleep has not arrived yet. Open your band\'s app to update it.'), findsOneWidget);
    });
  });

  group('caregiver and doctor report', () {
    testWidgets('rates last night in colour against the usual and lists the vitals', (tester) async {
      final days = _shortWeek()
        ..add(DailyHealth(
          patientId: 'pat_1',
          date: '2026-12-17',
          syncedAt: _now,
          heartRateAvg: 78,
          heartRateMin: 58,
          heartRateMax: 120,
        ));
      // Two rows for one day can't happen in Firestore; keep the richer one.
      final merged = [...days.sublist(0, 4), _merge(days[4], days[5])];
      await _pumpCaregiver(tester, CaregiverHealthCard(patient: _patient, clock: () => _now), _HealthRepo(merged));
      expect(find.text('Sleep, Activity & Vitals'), findsOneWidget);
      expect(find.text('5 h 00 min'), findsOneWidget);
      expect(find.text('Much less than usual'), findsOneWidget);
      expect(find.text('Usual: 7 h 30 min · 2 h 30 min less'), findsOneWidget);
      expect(find.text('78 bpm'), findsOneWidget);
      expect(find.text('range 58–120'), findsOneWidget);
      expect(find.text('What the watch or band shares'), findsOneWidget);
    });

    testWidgets('the doctor sees the same card without setup steps', (tester) async {
      await _pumpCaregiver(
          tester, CaregiverHealthCard(patient: _patient, clock: () => _now, forDoctor: true), _HealthRepo(const []));
      expect(find.text('Nothing shared from Ramesh\'s watch or band in the last 7 days.'), findsOneWidget);
    });
  });

  group('weekly report', () {
    test('the suggested week is last week, or this week from Saturday', () {
      expect(defaultReportWeek(_now), DateTime(2026, 12, 7));
      expect(defaultReportWeek(DateTime(2026, 12, 19, 10)), DateTime(2026, 12, 14));
      expect(weekLabelFor(DateTime(2026, 12, 14)), 'Mon 14 – Sun 20 Dec 2026');
      expect(WeeklyReport.idFor('pat_1', DateTime(2026, 12, 14)), 'pat_1_2026-12-14');
    });

    test('figures are filled in from sleep, tasks and games, and survive saving', () {
      final snapshot = WeeklySnapshot.build(
        range: DateRangeX(DateTime(2026, 12, 14), DateTime(2026, 12, 21)),
        healthDays: _shortWeek(),
        sessions: const [],
        schedules: [
          _task('s1', DateTime(2026, 12, 15, 9), completed: true),
          _task('s2', DateTime(2026, 12, 16, 9)),
        ],
        feedback: const [],
        patientName: 'Ramesh',
        now: _now,
      );
      expect(snapshot.nightsWithSleep, 4);
      expect(snapshot.nights(SleepLevel.veryLow), 1);
      expect((snapshot.tasksDone, snapshot.tasksPlanned, snapshot.tasksMissed), (1, 2, 1));
      final back = WeeklySnapshot.fromMap(snapshot.toMap());
      expect(back.nights(SleepLevel.veryLow), 1);
      expect(back.healthNotes, snapshot.healthNotes);

      final report = _report(snapshot: snapshot, concerns: 'Seemed more confused in the evenings.');
      final again = WeeklyReport.fromMap(report.toCaregiverMap());
      expect(again.events, [WeekEvent.fall]);
      expect(again.concerns, report.concerns);
      expect(again.toCaregiverMap().containsKey('doctorComment'), isFalse,
          reason: 'saving never touches the doctor\'s reply');

      final text = again.toPlainText(patientName: 'Ramesh');
      expect(text, contains('Weekly report: Ramesh'));
      expect(text, contains('Average sleep: 6 h 53 min over 4 nights'));
      expect(text, contains('Nights: 3 good, 1 very low'));
      expect(text, contains('Daily tasks: 1 of 2 done, 1 missed'));
      expect(text, contains('• Fall'));
      expect(text, contains('CONCERNS\nSeemed more confused in the evenings.'));
    });

    testWidgets('a caregiver prepares the week and shares it with the doctor', (tester) async {
      final reports = _ReportsRepo();
      await _pumpCaregiver(
        tester,
        Builder(
          builder: (context) => FilledButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => WeeklyReportEditor(
                patientId: 'pat_1',
                patientName: 'Ramesh',
                weekStart: DateTime(2026, 12, 14),
                clock: () => _now,
              ),
            )),
            child: const Text('open'),
          ),
        ),
        _HealthRepo(_shortWeek()),
        reports: reports,
        scroll: false,
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('Filled in for you'), findsOneWidget);
      expect(find.text('Very low: 1 night'), findsOneWidget);

      await tester.tap(find.text('Difficult week'));
      await tester.tap(find.text('Fall'));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextField, 'What happened?'), 'Slipped in the bathroom on Tuesday.');
      final concerns = find.widgetWithText(TextField, 'Anything that worried you or is new this week.');
      await tester.scrollUntilVisible(concerns, 300, scrollable: find.byType(Scrollable).first);
      await tester.enterText(concerns, 'More confused in the evenings.');
      final share = find.text('Share with the doctor');
      await tester.scrollUntilVisible(share, 300, scrollable: find.byType(Scrollable).first);
      await tester.tap(share);
      await tester.pumpAndSettle();
      final save = find.text('Save & Share with Doctor');
      await tester.scrollUntilVisible(save, 300, scrollable: find.byType(Scrollable).first);
      await tester.tap(save);
      await tester.pumpAndSettle();

      final saved = reports.saved.single;
      expect(saved.id, 'pat_1_2026-12-14');
      expect(saved.authorName, 'Asha Caregiver');
      expect(saved.sharedWithDoctor, isTrue);
      expect(saved.overall, WeekOverall.difficult);
      expect(saved.events, [WeekEvent.fall]);
      expect(saved.eventNotes, 'Slipped in the bathroom on Tuesday.');
      expect(saved.concerns, 'More confused in the evenings.');
      expect(saved.snapshot.nightsWithSleep, 4);
      expect(find.text('open'), findsOneWidget, reason: 'the editor closes after saving');
    });

    testWidgets('the doctor sees only shared reports and can reply', (tester) async {
      final reports = _ReportsRepo()
        ..saved.addAll([
          _report(weekStart: DateTime(2026, 12, 7), shared: true, concerns: 'Poor appetite.'),
          _report(weekStart: DateTime(2026, 12, 14), shared: false),
        ]);
      await _pumpCaregiver(
        tester,
        WeeklyReportsScreen(patientId: 'pat_1', patientName: 'Ramesh', forDoctor: true, clock: () => _now),
        _HealthRepo(const []),
        reports: reports,
        role: UserRole.healthcare,
        scroll: false,
      );
      expect(find.text('Mon 7 – Sun 13 Dec 2026'), findsOneWidget);
      expect(find.text('Mon 14 – Sun 20 Dec 2026'), findsNothing, reason: 'drafts stay with the caregivers');
      expect(find.text('Prepare Weekly Report'), findsNothing);

      await tester.tap(find.text('Mon 7 – Sun 13 Dec 2026'));
      await tester.pumpAndSettle();
      expect(find.text('Poor appetite.'), findsOneWidget);
      final reply = find.byType(TextField);
      await tester.scrollUntilVisible(reply, 300, scrollable: find.byType(Scrollable).first);
      await tester.enterText(reply, 'Offer small meals often; we will review at the next visit.');
      await tester.tap(find.text('Send Reply'));
      await tester.pumpAndSettle();
      expect(reports.replies,
          [('pat_1_2026-12-07', 'Offer small meals often; we will review at the next visit.', 'Dr Rao')]);
      expect(find.text('Update Reply'), findsOneWidget);
    });
  });
}

DailyHealth _merge(DailyHealth a, DailyHealth b) => DailyHealth(
      patientId: a.patientId,
      date: a.date,
      syncedAt: a.syncedAt,
      sleepMinutes: a.sleepMinutes,
      steps: a.steps,
      heartRateAvg: b.heartRateAvg,
      heartRateMin: b.heartRateMin,
      heartRateMax: b.heartRateMax,
    );

ScheduleActivity _task(String id, DateTime at, {bool completed = false}) => ScheduleActivity(
      scheduleId: id,
      patientId: 'pat_1',
      title: 'Walk',
      scheduledAt: at,
      status: completed ? 'completed' : 'pending',
      completedAt: completed ? at : null,
      createdByUid: 'uid_cg',
      updatedAt: at,
      idempotencyKey: id,
    );

WeeklyReport _report({
  DateTime? weekStart,
  WeeklySnapshot snapshot = const WeeklySnapshot(),
  bool shared = false,
  String concerns = '',
}) =>
    WeeklyReport(
      patientId: 'pat_1',
      weekStart: weekStart ?? DateTime(2026, 12, 14),
      authorUid: 'uid_cg',
      authorName: 'Asha Caregiver',
      snapshot: snapshot,
      createdAt: _now,
      updatedAt: _now,
      overall: WeekOverall.mixed,
      events: const [WeekEvent.fall],
      concerns: concerns,
      sharedWithDoctor: shared,
    );

final _patient = PatientProfile(
  patientId: 'pat_1',
  patientUid: 'uid_p',
  fullName: 'Ramesh Kumar',
  preferredName: 'Ramesh',
  primaryCaregiverUid: 'uid_cg',
  caregiverUids: const ['uid_cg'],
  createdAt: _now,
  updatedAt: _now,
);

Future<void> _pumpPatient(
  WidgetTester tester,
  HealthRepository repo, {
  Locale locale = const Locale('en'),
  Size size = const Size(1000, 2400),
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MultiProvider(
    providers: [
      ChangeNotifierProvider<SessionController>.value(
        value: SessionController(pairingStore: PatientPairingStore(store: _MemStore())),
      ),
      Provider<HealthRepository?>.value(value: repo),
    ],
    child: MaterialApp(
      theme: AppTheme.buildTheme(highContrast: false),
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Scaffold(
        body: SingleChildScrollView(child: PatientSleepCard(patientId: 'pat_1', clock: () => _now)),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

Future<void> _pumpCaregiver(
  WidgetTester tester,
  Widget child,
  HealthRepository health, {
  WeeklyReportRepository? reports,
  UserRole role = UserRole.caregiver,
  bool scroll = true,
}) async {
  tester.view.physicalSize = const Size(1000, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final session = SessionController(authService: _Auth(role), pairingStore: PatientPairingStore(store: _MemStore()));
  await session.signInWithEmail(email: 'x@test', password: 'x', role: role);
  await tester.pumpWidget(MultiProvider(
    providers: [
      ChangeNotifierProvider<SessionController>.value(value: session),
      Provider<HealthRepository?>.value(value: health),
      Provider<CaregiverRepository?>.value(value: _Care()),
      Provider<WeeklyReportRepository?>.value(value: reports),
    ],
    child: MaterialApp(
      theme: AppTheme.buildTheme(highContrast: false),
      locale: const Locale('en'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: scroll ? Scaffold(body: SingleChildScrollView(child: child)) : Scaffold(body: child),
    ),
  ));
  await tester.pumpAndSettle();
}

class _HealthRepo implements HealthRepository {
  _HealthRepo(this.days);

  final List<DailyHealth> days;

  @override
  Stream<List<DailyHealth>> watchDays(String patientId, DateTime since) =>
      Stream.value(days.where((d) => d.date.compareTo(dayKey(since)) >= 0).toList());

  @override
  Future<void> saveDays(List<DailyHealth> days) async {}
}

class _ReportsRepo implements WeeklyReportRepository {
  final saved = <WeeklyReport>[];
  final replies = <(String, String, String)>[];

  @override
  Stream<List<WeeklyReport>> watchReports(String patientId, {bool sharedOnly = false}) => Stream.value(
        saved.where((r) => !sharedOnly || r.sharedWithDoctor).toList()
          ..sort((a, b) => b.weekStart.compareTo(a.weekStart)),
      );

  @override
  Future<void> save(WeeklyReport report) async => saved
    ..removeWhere((r) => r.id == report.id)
    ..add(report);

  @override
  Future<void> delete(String reportId) async => saved.removeWhere((r) => r.id == reportId);

  @override
  Future<void> saveDoctorComment({
    required String reportId,
    required String comment,
    required String doctorUid,
    required String doctorName,
  }) async =>
      replies.add((reportId, comment, doctorName));
}

class _Care extends Fake implements CaregiverRepository {
  @override
  Stream<List<GameSession>> watchGameSessions(String patientId) => Stream.value(const []);

  @override
  Stream<List<ScheduleActivity>> watchSchedules(String patientId) => Stream.value([
        _task('s1', DateTime(2026, 12, 15, 9), completed: true),
        _task('s2', DateTime(2026, 12, 16, 9)),
      ]);

  @override
  Stream<List<CaregiverFeedback>> watchFeedback(String patientId) => Stream.value(const []);
}

class _Auth extends Fake implements AuthService {
  _Auth(this.role);

  final UserRole role;

  @override
  Future<AuthSessionResult> signInWithEmailAndPassword({
    required String email,
    required String password,
    required UserRole expectedRole,
  }) async =>
      AuthSessionResult(
        user: AppUser(
          uid: role == UserRole.caregiver ? 'uid_cg' : 'uid_dr',
          email: email,
          displayName: role == UserRole.caregiver ? 'Asha Caregiver' : 'Dr Rao',
          role: role,
          createdAt: _now,
          updatedAt: _now,
        ),
      );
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
