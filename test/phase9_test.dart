import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/services/patient_media_service.dart';
import 'package:dementia_care/core/services/patient_pairing_store.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/services/tts_service.dart';
import 'package:dementia_care/core/sync/local_outbox_native.dart';
import 'package:dementia_care/core/sync/sync_outbox.dart';
import 'package:dementia_care/core/sync/sync_service.dart';
import 'package:dementia_care/core/sync/sync_status_banner.dart';
import 'package:dementia_care/core/theme/app_theme.dart';
import 'package:dementia_care/features/ai_personalization/domain/activity_signals.dart';
import 'package:dementia_care/features/ai_personalization/domain/recommendation.dart';
import 'package:dementia_care/features/authentication/services/auth_service.dart';
import 'package:dementia_care/features/caregiver/data/caregiver_repository.dart';
import 'package:dementia_care/features/cognitive_games/domain/game_catalog.dart';
import 'package:dementia_care/features/patient/presentation/patient_dashboard_screen.dart';
import 'package:dementia_care/features/reports/domain/engagement_report.dart';
import 'package:dementia_care/features/reports/presentation/reports_screen.dart';
import 'package:dementia_care/l10n/app_localizations.dart';
import 'package:dementia_care/shared/models/models.dart';
import 'package:dementia_care/shared/repositories/patient_data_repository.dart';

// Tuesday 15 Dec 2026, 18:00.
final _now = DateTime(2026, 12, 15, 18);

GameSession _game(String id, DateTime at, double accuracy,
        {DifficultyLevel level = DifficultyLevel.beginner, bool stopped = false, int attempts = 10, int secs = 120}) =>
    GameSession(
      sessionId: '${id}_${at.microsecondsSinceEpoch}',
      patientId: 'pat_1',
      gameId: id,
      difficulty: level,
      score: (accuracy * 100).round(),
      accuracy: accuracy,
      attempts: attempts,
      completionTimeSeconds: secs,
      stoppedEarly: stopped,
      completedAt: at,
      updatedAt: at,
      idempotencyKey: '${id}_$at',
    );

ScheduleActivity _task(String id, DateTime at, String status) => ScheduleActivity(
      scheduleId: id,
      patientId: 'pat_1',
      title: id,
      scheduledAt: at,
      status: status,
      createdByUid: 'cg',
      updatedAt: at,
      idempotencyKey: id,
    );

CaregiverFeedback _fb(String mood, DateTime at) => CaregiverFeedback(
      feedbackId: 'f$at',
      patientId: 'pat_1',
      caregiverUid: 'cg',
      gameId: GameIds.matchingCards,
      moodTag: mood,
      comment: '',
      createdAt: at,
    );

void main() {
  group('engagement report', () {
    test('comparisons are like-for-like', () {
      final (dCur, dPrev, _, _) = comparisonRanges(ReportPeriod.day, _now);
      expect((dCur.start, dCur.end), (DateTime(2026, 12, 14), DateTime(2026, 12, 15)));
      expect((dPrev.start, dPrev.end), (DateTime(2026, 12, 13), DateTime(2026, 12, 14)));

      // Tuesday: this week = Mon–Tue; previous = Mon–Tue of last week.
      final (wCur, wPrev, _, _) = comparisonRanges(ReportPeriod.week, _now);
      expect((wCur.start, wCur.end), (DateTime(2026, 12, 14), DateTime(2026, 12, 16)));
      expect((wPrev.start, wPrev.end), (DateTime(2026, 12, 7), DateTime(2026, 12, 9)));

      final (mCur, mPrev, _, _) = comparisonRanges(ReportPeriod.month, _now);
      expect((mCur.start, mCur.days), (DateTime(2026, 12, 1), 15));
      expect((mPrev.start, mPrev.days), (DateTime(2026, 11, 1), 15));

      // 31 March vs February: last month is clamped to its 28 days.
      final (_, marPrev, _, _) = comparisonRanges(ReportPeriod.month, DateTime(2027, 3, 31, 9));
      expect((marPrev.start, marPrev.end), (DateTime(2027, 2, 1), DateTime(2027, 3, 1)));
    });

    test('period stats, game-wise stats and series', () {
      final report = EngagementReport(
        sessions: [
          _game(GameIds.matchingCards, DateTime(2026, 12, 14, 10), 0.8, attempts: 10, secs: 100),
          _game(GameIds.matchingCards, DateTime(2026, 12, 14, 15), 0.6,
              level: DifficultyLevel.intermediate, attempts: 12, secs: 140),
          _game(GameIds.sequenceGame, DateTime(2026, 12, 14, 16), 0.5, stopped: true, attempts: 3),
          _game(GameIds.findDifference, DateTime(2026, 12, 1, 10), 0.9),
        ],
        schedules: [
          _task('a', DateTime(2026, 12, 14, 8), 'completed'),
          _task('b', DateTime(2026, 12, 14, 9), 'pending'), // overdue -> missed
          _task('c', DateTime(2026, 12, 13, 9), 'completed'),
        ],
        feedback: [_fb('enjoyed', DateTime(2026, 12, 14, 12)), _fb('tired', DateTime(2026, 12, 14, 17))],
        now: _now,
      );
      final yesterday = report.statsFor(DateRangeX(DateTime(2026, 12, 14), DateTime(2026, 12, 15)));
      expect(yesterday.gamesCompleted, 2);
      expect(yesterday.gamesStoppedEarly, 1);
      expect(yesterday.averageAccuracy, closeTo(0.7, 1e-9), reason: 'stopped games excluded');
      expect(yesterday.totalAttempts, 25);
      expect(yesterday.averageSeconds, 120);
      expect(yesterday.activeDays, 1);
      expect((yesterday.tasksDone, yesterday.tasksMissed, yesterday.tasksPlanned), (1, 1, 2));
      expect(yesterday.moods, {'enjoyed': 1, 'tired': 1});

      final month = report.gameStatsFor(DateRangeX(DateTime(2026, 12, 1), DateTime(2026, 12, 16)));
      final matching = month.firstWhere((g) => g.gameId == GameIds.matchingCards);
      expect((matching.sessions, matching.bestScore), (2, 80));
      expect(matching.averageScore, 70);
      expect(month.map((g) => g.gameId), containsAll([GameIds.findDifference, GameIds.sequenceGame]));

      final days = report.dailySeries();
      expect(days, hasLength(14));
      expect(days.last.day, DateTime(2026, 12, 15));
      final mon = days.firstWhere((d) => d.day == DateTime(2026, 12, 14));
      expect((mon.games, mon.tasksDone, mon.tasksMissed), (3, 1, 1));

      final weeks = report.weeklyAccuracy();
      expect(weeks, hasLength(8));
      expect(weeks.last.weekStart, DateTime(2026, 12, 14));
      expect(weeks.last.accuracyByGame[GameIds.matchingCards], closeTo(0.7, 1e-9));
      expect(weeks.last.accuracyByGame[GameIds.sequenceGame], isNull, reason: 'only a stopped game');
    });
  });

  testWidgets('Reports screen shows comparisons, game table and charts with table views', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final repo = _ReportsRepo()
      ..sessions = [
        _game(GameIds.matchingCards, DateTime(2026, 12, 14, 10), 0.8),
        _game(GameIds.matchingCards, DateTime(2026, 12, 7, 10), 0.6),
      ];
    await tester.pumpWidget(Provider<CaregiverRepository?>.value(
      value: repo,
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.buildTheme(highContrast: false),
        home: ReportsScreen(patientId: 'pat_1', patientName: 'Ramesh', clock: () => _now),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Activity Reports · Ramesh'), findsOneWidget);
    expect(find.textContaining('not a medical or cognitive assessment'), findsOneWidget);
    expect(find.text('This week vs same days last week'), findsOneWidget);
    expect(find.text('Games completed'), findsOneWidget);
    expect(find.text('80%'), findsWidgets);
    expect(find.textContaining('+20 pts'), findsOneWidget);

    await tester.tap(find.text('Day'));
    await tester.pumpAndSettle();
    expect(find.text('Yesterday vs day before'), findsOneWidget);

    final list = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(find.text('Games Played · Last 14 Days'), 300, scrollable: list);
    await tester.pumpAndSettle();
    expect(find.byType(BarChart), findsWidgets);
    await tester.scrollUntilVisible(find.text('Average Accuracy by Week'), 300, scrollable: list);
    await tester.pumpAndSettle();
    expect(find.byType(LineChart), findsOneWidget);
    expect(find.text('Matching Cards · 80%'), findsOneWidget, reason: 'name + latest value on screen');
    expect(find.text('View as table'), findsWidgets);
  });

  group('sync outbox', () {
    test('Drift outbox replaces duplicates, records failures, and removes', () async {
      final outbox = inMemoryDriftOutbox();
      final item = OutboxItem(
        id: OutboxItem.idFor('e1', 'photoUrl'),
        entryId: 'e1',
        patientId: 'pat_1',
        field: 'photoUrl',
        localPath: '/a.jpg',
        folder: 'photos',
        contentType: 'image/jpeg',
        createdAt: _now,
      );
      await outbox.enqueue(item);
      await outbox.enqueue(item); // same upload again: no duplicate
      expect(await outbox.count(), 1);
      await outbox.recordFailure(item.id, 'unavailable');
      final pending = await outbox.pending();
      expect((pending.single.attempts, pending.single.lastError, pending.single.createdAt), (1, 'unavailable', _now));
      await outbox.remove(item.id);
      expect(await outbox.count(), 0);
      await outbox.close();
    });

    test('back online: uploads, updates the entry, drops impossible items, keeps failures', () async {
      final dir = await Directory.systemTemp.createTemp('outbox');
      addTearDown(() => dir.delete(recursive: true));
      File okFile = File('${dir.path}/ok.jpg')..writeAsStringSync('x');
      File failFile = File('${dir.path}/fail.m4a')..writeAsStringSync('x');

      final outbox = MemorySyncOutbox();
      final media = _Media(failPaths: {failFile.path});
      final journal = _Journal();
      final online = StreamController<bool>.broadcast();
      var pendingWritesWaited = 0;
      final sync = SyncService(
        outbox: outbox,
        media: media,
        journal: journal,
        onlineChanges: online.stream,
        checkOnline: () async => false,
        waitForPendingWrites: () async => pendingWritesWaited++,
        syncedBannerDuration: Duration.zero,
      );
      await sync.start();
      expect(sync.state, SyncState.offline);

      Future<void> queue(String entry, String field, String path) => sync.enqueueJournalMedia(
            entryId: entry,
            patientId: 'pat_1',
            field: field,
            localPath: path,
            folder: field == 'photoUrl' ? 'photos' : 'voice',
            contentType: 'x',
          );
      await queue('e1', 'photoUrl', okFile.path);
      await queue('e2', 'voiceNoteUrl', failFile.path);
      await queue('e3', 'photoUrl', '${dir.path}/deleted.jpg');
      expect(sync.pendingUploads, 3);

      online.add(true);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(journal.updates, [('e1', 'photoUrl', 'https://cdn/${okFile.path.split(Platform.pathSeparator).last}')]);
      final left = await outbox.pending();
      expect(left.single.entryId, 'e2', reason: 'missing file dropped, failure kept');
      expect(left.single.attempts, 1);
      expect(pendingWritesWaited, 1);
      expect(sync.pendingUploads, 1);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(sync.state, SyncState.online);
      sync.dispose();
      await online.close();
    });

    testWidgets('sync indicator shows offline status with files waiting', (tester) async {
      final sync = SyncService(
        outbox: MemorySyncOutbox(),
        media: null,
        journal: null,
        onlineChanges: const Stream.empty(),
        checkOnline: () async => false,
        waitForPendingWrites: () async {},
      );
      await sync.enqueueJournalMedia(
        entryId: 'e1',
        patientId: 'p',
        field: 'photoUrl',
        localPath: '/x',
        folder: 'photos',
        contentType: 'x',
      );
      await tester.runAsync(sync.start);
      await tester.pumpWidget(ChangeNotifierProvider<SyncService?>.value(
        value: sync,
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: SyncStatusScope(child: Scaffold(body: Text('page'))),
        ),
      ));
      await tester.pump();
      expect(find.textContaining('Offline. Your changes are saved on this phone'), findsOneWidget);
      expect(find.textContaining('(1 file waiting)'), findsOneWidget);
      expect(find.text('page'), findsOneWidget);
    });
  });

  group('Kannada', () {
    test('every English string has a Kannada translation with the same placeholders', () {
      final en = jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync()) as Map<String, dynamic>;
      final kn = jsonDecode(File('lib/l10n/app_kn.arb').readAsStringSync()) as Map<String, dynamic>;
      final keys = en.keys.where((k) => !k.startsWith('@'));
      expect(keys.length, greaterThan(300));
      final placeholder = RegExp(r'\{(\w+)\}');
      for (final k in keys) {
        expect(kn.containsKey(k), isTrue, reason: 'missing Kannada for $k');
        expect((kn[k] as String).trim(), isNotEmpty, reason: k);
        Set<String> names(String s) => placeholder.allMatches(s).map((m) => m.group(1)!).toSet()..remove('count');
        expect(names(kn[k] as String), names(en[k] as String), reason: 'placeholders differ in $k');
      }
    });

    testWidgets('choosing Kannada shows the patient home in Kannada', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);
      final session = SessionController(authService: _PatientAuth(), pairingStore: PatientPairingStore(store: _Mem()));
      await session.signInWithEmail(email: 'p@test', password: 'x', role: UserRole.patient);
      session.setLanguageCode('kn');
      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider<SessionController>.value(value: session),
          Provider<TtsService>.value(value: _SilentTts()),
        ],
        child: MaterialApp(
          locale: Locale(session.languageCode),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const PatientDashboardScreen(),
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.text('ನನ್ನ ಮನೆ'), findsOneWidget);
      expect(find.text('ಶುಭ ದಿನ, Ramesh'), findsOneWidget);
      expect(find.text('ನೆನಪಿನ ಹಾದಿ'), findsOneWidget);
      expect(find.text('My Home'), findsNothing);
    });

    test('built-in suggestions are worded in Kannada and Gemini is told the language', () {
      final patient = _patient();
      final signals = ActivitySignals.from(
        patient: patient,
        sessions: const [],
        feedback: const [],
        now: _now,
        replyLanguage: 'kn',
      );
      expect(signals.toJson()['replyLanguage'], 'kn');
      final r = const LocalRecommender().recommend(signals, patientSeed: 0, languageCode: 'kn');
      expect(r.reason, contains('ಆಡೋಣ'));
      expect(
          validateModelReply(
            jsonEncode({
              'recommendedActivityId': GameIds.matchingCards,
              'recommendedDifficulty': 'beginner',
              'reason': 'ಇದು ಚಿಕಿತ್ಸೆಗೆ ಸಹಾಯ ಮಾಡುತ್ತದೆ',
              'recommendBreak': false,
            }),
            signals,
          ),
          isNull,
          reason: 'Kannada medical wording is rejected too');
    });
  });
}

PatientProfile _patient() => PatientProfile(
      patientId: 'pat_1',
      patientUid: 'uid_p',
      fullName: 'Ramesh Kumar',
      preferredName: 'Ramesh',
      primaryCaregiverUid: 'cg',
      createdAt: _now,
      updatedAt: _now,
    );

class _ReportsRepo implements CaregiverRepository {
  List<GameSession> sessions = [];

  @override
  Stream<List<GameSession>> watchGameSessions(String patientId) => Stream.value(sessions);

  @override
  Stream<List<ScheduleActivity>> watchSchedules(String patientId) => Stream.value(const []);

  @override
  Stream<List<CaregiverFeedback>> watchFeedback(String patientId) => Stream.value(const []);

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class _Media implements PatientMediaService {
  _Media({required this.failPaths});

  final Set<String> failPaths;

  @override
  Future<String> uploadJournalFileOrThrow({
    required String patientId,
    required String localPath,
    required String folder,
    required String contentType,
  }) async {
    if (failPaths.contains(localPath)) throw StateError('network');
    return 'https://cdn/${localPath.split(Platform.pathSeparator).last}';
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class _Journal implements PatientDataRepository {
  final List<(String, String, String)> updates = [];

  @override
  Future<void> updateJournalMedia({required String entryId, required String field, required String url}) async =>
      updates.add((entryId, field, url));

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class _Mem implements KeyValueSecureStore {
  final Map<String, String> _d = {};

  @override
  Future<void> delete(String key) async => _d.remove(key);

  @override
  Future<String?> read(String key) async => _d[key];

  @override
  Future<void> write(String key, String value) async => _d[key] = value;
}

class _PatientAuth implements AuthService {
  @override
  Future<AuthSessionResult> signInWithEmailAndPassword({
    required String email,
    required String password,
    required UserRole expectedRole,
  }) async =>
      AuthSessionResult(
        user: AppUser(
          uid: 'uid_p',
          email: email,
          displayName: 'Ramesh',
          role: UserRole.patient,
          linkedPatientId: 'pat_1',
          createdAt: _now,
          updatedAt: _now,
        ),
        patientProfile: _patient(),
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class _SilentTts implements TtsService {
  @override
  Future<void> speak(String text, {String languageCode = 'en'}) async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {}
}
