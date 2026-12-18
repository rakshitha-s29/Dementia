import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/services/patient_pairing_store.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/theme/app_theme.dart';
import 'package:dementia_care/features/health_data/data/health_background.dart';
import 'package:dementia_care/features/health_data/data/health_repository.dart';
import 'package:dementia_care/features/health_data/data/health_source.dart';
import 'package:dementia_care/features/health_data/data/health_sync.dart';
import 'package:dementia_care/features/health_data/domain/daily_health.dart';
import 'package:dementia_care/features/health_data/domain/health_metrics.dart';
import 'package:dementia_care/features/health_data/presentation/caregiver_health_card.dart';
import 'package:dementia_care/features/health_data/presentation/patient_health_card.dart';
import 'package:dementia_care/l10n/app_localizations.dart';
import 'package:dementia_care/shared/models/models.dart';

final _now = DateTime(2026, 12, 17, 15, 0);

HealthSample _s(HealthKind kind, DateTime from, Duration length, {num value = 0, String source = 'Fitbit'}) =>
    HealthSample(kind: kind, from: from, to: from.add(length), value: value, source: source);

/// A night from 22:30 on the 16th to 06:30 on the 17th with stages.
List<HealthSample> _night() {
  final bed = DateTime(2026, 12, 16, 22, 30);
  return [
    _s(HealthKind.sleepSession, bed, const Duration(hours: 8)),
    _s(HealthKind.lightSleep, bed, const Duration(hours: 3)),
    _s(HealthKind.deepSleep, bed.add(const Duration(hours: 3)), const Duration(hours: 1, minutes: 30)),
    _s(HealthKind.awake, bed.add(const Duration(hours: 4, minutes: 30)), const Duration(minutes: 20)),
    _s(HealthKind.remSleep, bed.add(const Duration(hours: 4, minutes: 50)), const Duration(hours: 1, minutes: 10)),
    _s(HealthKind.lightSleep, bed.add(const Duration(hours: 6)), const Duration(hours: 2)),
  ];
}

List<DailyHealth> _summarize(List<HealthSample> samples, {Map<String, int> steps = const {}}) =>
    const HealthSummarizer().summarize(
      patientId: 'pat_1',
      samples: samples,
      stepsByDay: steps,
      from: DateTime(2026, 12, 11),
      to: _now,
      now: _now,
    );

DailyHealth _day(String date, {int sleep = 0, int steps = 0, DateTime? bedtime}) => DailyHealth(
      patientId: 'pat_1',
      date: date,
      syncedAt: _now,
      sleepMinutes: sleep,
      steps: steps,
      bedtime: bedtime,
      wakeTime: bedtime?.add(Duration(minutes: sleep)),
    );

void main() {
  group('daily summary', () {
    test('a night with stages counts on the morning it ended', () {
      final days = _summarize(_night(), steps: {'2026-12-17': 4200});
      expect(days.map((d) => d.date), containsAllInOrder(['2026-12-11', '2026-12-17']));
      final day = days.last;
      expect(day.date, '2026-12-17');
      expect(day.lightMinutes, 300);
      expect(day.deepMinutes, 90);
      expect(day.remMinutes, 70);
      expect(day.awakeMinutes, 20);
      expect(day.sleepMinutes, 460, reason: 'stages only, not the time awake');
      expect(day.bedtime, DateTime(2026, 12, 16, 22, 30));
      expect(day.wakeTime, DateTime(2026, 12, 17, 6, 30));
      expect(day.wakeUps, 1);
      expect(day.steps, 4200);
      expect(days.firstWhere((d) => d.date == '2026-12-16').hasSleep, isFalse);
    });

    test('a session without stages counts its length minus time awake', () {
      final bed = DateTime(2026, 12, 16, 23);
      final days = _summarize([
        _s(HealthKind.sleepSession, bed, const Duration(hours: 7)),
        _s(HealthKind.awake, bed.add(const Duration(hours: 2)), const Duration(minutes: 30)),
      ]);
      expect(days.last.sleepMinutes, 390);
      expect(days.last.hasStages, isFalse);
    });

    test('the same night from two apps is not counted twice; naps add sleep but not bedtime', () {
      final bed = DateTime(2026, 12, 16, 22);
      final days = _summarize([
        _s(HealthKind.sleepSession, bed, const Duration(hours: 8), source: 'Fitbit'),
        _s(HealthKind.sleepSession, bed.add(const Duration(minutes: 10)), const Duration(hours: 8), source: 'Phone'),
        _s(HealthKind.sleepSession, DateTime(2026, 12, 17, 13), const Duration(minutes: 40)),
      ]);
      final day = days.last;
      expect(day.sleepMinutes, 8 * 60 + 10 + 40);
      expect(day.bedtime, bed);
      expect(day.sources, ['Fitbit', 'Phone']);
    });

    test('stages without a session still count, and activity is per day', () {
      final days = _summarize([
        _s(HealthKind.deepSleep, DateTime(2026, 12, 16, 1), const Duration(hours: 2)),
        _s(HealthKind.lightSleep, DateTime(2026, 12, 16, 3), const Duration(hours: 4)),
        _s(HealthKind.workout, DateTime(2026, 12, 16, 9), const Duration(minutes: 30)),
        _s(HealthKind.workout, DateTime(2026, 12, 16, 9, 20), const Duration(minutes: 20)),
        _s(HealthKind.activeCalories, DateTime(2026, 12, 16, 9), const Duration(minutes: 30), value: 120),
        _s(HealthKind.activeCalories, DateTime(2026, 12, 16, 9), const Duration(minutes: 30),
            value: 150, source: 'Phone'),
        _s(HealthKind.distance, DateTime(2026, 12, 16, 9), const Duration(minutes: 30), value: 1800),
        HealthSample(
          kind: HealthKind.restingHeartRate,
          from: DateTime(2026, 12, 16, 7),
          to: DateTime(2026, 12, 16, 7),
          value: 64,
        ),
      ]);
      final day = days.firstWhere((d) => d.date == '2026-12-16');
      expect(day.sleepMinutes, 360);
      expect(day.bedtime, DateTime(2026, 12, 16, 1));
      expect(day.activeMinutes, 40, reason: 'overlapping workouts are merged');
      expect(day.activeCalories, 150, reason: 'the app with the larger total, not both added');
      expect(day.distanceMeters, 1800);
      expect(day.restingHeartRate, 64);
    });

    test('notes flag short sleep, a late bedtime and a quiet day', () {
      final days = [
        for (var i = 11; i <= 15; i++)
          _day('2026-12-$i', sleep: 450, steps: 5000, bedtime: DateTime(2026, 12, i - 1, 22)),
        _day('2026-12-16', sleep: 250, steps: 900, bedtime: DateTime(2026, 12, 16, 1, 30)),
        _day('2026-12-17', steps: 300),
      ];
      final notes = healthNotes(days, name: 'Ramesh', now: _now);
      expect(notes, contains('Ramesh slept 4 h 10 min last night: much less than usual (usual 7 h 30 min).'));
      expect(notes.any((n) => n.startsWith('Bedtime last night was about 4 hours later')), isTrue);
      expect(notes.any((n) => n.contains('walked much less than usual on 2026-12-16')), isTrue);
      expect(healthNotes(days.sublist(0, 5), name: 'Ramesh', now: _now), isEmpty);
    });
  });

  group('sync', () {
    test('connecting asks for access, then saves the week without empty days', () async {
      final source = _FakeSource(samples: _night(), steps: {'2026-12-17': 4200});
      final repo = _FakeRepo();
      final store = PatientPairingStore(store: _MemStore());
      final sync = HealthSync(source: source, repository: repo, store: store, clock: () => _now);

      await sync.load();
      expect(sync.sharing, isFalse);
      expect(await sync.connect('pat_1'), isTrue);
      expect(source.requested, 1);
      expect(await store.readHealthSharing(), isTrue);
      expect(repo.saved.map((d) => d.docId), ['pat_1_2026-12-17']);
      expect(sync.lastNight?.sleepMinutes, 460);

      // Opening the app again soon doesn't read again; later it does.
      await sync.maybeSync('pat_1');
      expect(source.reads, 1);
      final later = HealthSync(
        source: source,
        repository: repo,
        store: store,
        clock: () => _now.add(const Duration(hours: 1)),
      );
      await later.maybeSync('pat_1');
      expect(later.sharing, isTrue, reason: 'the choice is remembered on the phone');
      expect(source.reads, 2);
    });

    test('refused access is reported and nothing is saved', () async {
      final repo = _FakeRepo();
      final sync = HealthSync(
        source: _FakeSource(allow: false),
        repository: repo,
        store: PatientPairingStore(store: _MemStore()),
        clock: () => _now,
      );
      expect(await sync.connect('pat_1'), isFalse);
      expect(sync.error, 'notAllowed');
      expect(repo.saved, isEmpty);
    });

    test('a phone connected before the newer readings is offered them once', () async {
      final mem = _MemStore();
      final store = PatientPairingStore(store: mem);
      await store.saveHealthSharing(true);
      final source = _FakeSource(samples: _night(), allReadings: false);
      await source.requestAccess(); // connected long ago, sleep and steps only
      source.allReadings = false;
      final background = _FakeBackground();
      final sync = HealthSync(
        source: source,
        repository: _FakeRepo(),
        store: store,
        clock: () => _now,
        background: background,
      );
      await sync.load();
      expect(sync.sharing, isTrue);
      expect(background.enabled, isTrue, reason: 'hourly updates start for phones that connected earlier');
      expect(sync.offerMoreReadings, isTrue);

      await sync.allowMoreReadings('pat_1');
      expect(source.requested, 2);
      expect(sync.offerMoreReadings, isFalse);

      // Even if some readings stay off (the band doesn't record them), it isn't asked again.
      source.allReadings = false;
      final later = HealthSync(source: source, repository: _FakeRepo(), store: store, clock: () => _now);
      await later.load();
      expect(later.offerMoreReadings, isFalse);

      await sync.stop();
      expect(background.enabled, isFalse);
    });
  });

  group('screens', () {
    testWidgets('patient connects from Profile and sees last night', (tester) async {
      final sync = HealthSync(
        source: _FakeSource(samples: _night(), steps: {'2026-12-17': 4200}),
        repository: _FakeRepo(),
        store: PatientPairingStore(store: _MemStore()),
        clock: () => _now,
      );
      await _pump(tester, const PatientHealthCard(patientId: 'pat_1'), sync: sync);
      expect(find.text('Sleep & Activity'), findsOneWidget);
      await tester.tap(find.text('Connect'));
      await tester.pumpAndSettle();
      expect(find.text('Last night: 7 h 40 min of sleep'), findsOneWidget);
      expect(find.text('Today: 4,200 steps'), findsOneWidget);
      expect(find.text('Update Now'), findsOneWidget);
    });

    testWidgets('a computer or a phone without Health Connect says so', (tester) async {
      final sync = HealthSync(
        source: _FakeSource(storeStatus: HealthStoreStatus.unsupported),
        repository: _FakeRepo(),
        store: PatientPairingStore(store: _MemStore()),
      );
      await _pump(tester, const PatientHealthCard(patientId: 'pat_1'), sync: sync);
      expect(find.text('This works on Android phones that have Health Connect.'), findsOneWidget);
      expect(find.text('Connect'), findsNothing);
    });

    testWidgets('caregiver sees last night, stages, notes and the week', (tester) async {
      final days = _summarize(_night(), steps: {'2026-12-17': 4200, '2026-12-16': 6100});
      final repo = _FakeRepo()..saved.addAll(days.where((d) => !d.isEmpty));
      await _pump(tester, CaregiverHealthCard(patient: _patient, clock: () => _now), repo: repo);
      expect(find.text('Sleep, Activity & Vitals'), findsOneWidget);
      expect(find.text('7 h 40 min'), findsOneWidget);
      // The time format puts a narrow space before AM/PM; match around it.
      expect(find.textContaining(RegExp(r'10:30\sPM → 6:30\sAM · woke 1×')), findsOneWidget);
      expect(find.text('4,200'), findsOneWidget);
      expect(find.text('Deep 1 h 30 min'), findsOneWidget);
      expect(find.text('Sleep · last 7 nights'), findsOneWidget);
      expect(find.textContaining('from Fitbit'), findsOneWidget);
    });

    testWidgets('caregiver is told how to start when nothing is shared', (tester) async {
      await _pump(tester, CaregiverHealthCard(patient: _patient, clock: () => _now), repo: _FakeRepo());
      expect(
          find.textContaining("On Ramesh's Android phone, open Profile → Sleep & Activity → Connect"), findsOneWidget);
    });
  });
}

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

Future<void> _pump(WidgetTester tester, Widget child, {HealthSync? sync, HealthRepository? repo}) async {
  tester.view.physicalSize = const Size(1000, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MultiProvider(
    providers: [
      ChangeNotifierProvider<SessionController>.value(
        value: SessionController(pairingStore: PatientPairingStore(store: _MemStore())),
      ),
      ChangeNotifierProvider<HealthSync?>.value(value: sync),
      Provider<HealthRepository?>.value(value: repo),
    ],
    child: MaterialApp(
      theme: AppTheme.buildTheme(highContrast: false),
      locale: const Locale('en'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  ));
  await tester.pumpAndSettle();
}

class _FakeSource implements HealthSource {
  _FakeSource({
    this.samples = const [],
    this.steps = const {},
    this.allow = true,
    this.storeStatus = HealthStoreStatus.available,
    this.allReadings = true,
  });

  final List<HealthSample> samples;
  final Map<String, int> steps;
  final bool allow;
  final HealthStoreStatus storeStatus;

  /// False for a phone that connected before the newer readings existed.
  bool allReadings;
  bool _granted = false;
  int requested = 0;
  int reads = 0;

  @override
  Future<HealthStoreStatus> status() async => storeStatus;

  @override
  Future<void> install() async {}

  @override
  Future<bool> requestAccess() async {
    requested++;
    _granted = allow;
    if (allow) allReadings = true;
    return allow;
  }

  @override
  Future<bool> hasAccess() async => _granted;

  @override
  Future<bool> hasAllAccess() async => _granted && allReadings;

  @override
  Future<List<HealthSample>> read(DateTime from, DateTime to) async {
    reads++;
    return samples;
  }

  @override
  Future<Map<String, int>> stepsByDay(DateTime from, DateTime to) async => steps;
}

class _FakeRepo implements HealthRepository {
  final saved = <DailyHealth>[];

  @override
  Stream<List<DailyHealth>> watchDays(String patientId, DateTime since) =>
      Stream.value(saved.where((d) => d.patientId == patientId && d.date.compareTo(dayKey(since)) >= 0).toList());

  @override
  Future<void> saveDays(List<DailyHealth> days) async => saved.addAll(days);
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

class _FakeBackground implements HealthBackgroundScheduler {
  bool enabled = false;

  @override
  Future<void> enable() async => enabled = true;

  @override
  Future<void> disable() async => enabled = false;
}
