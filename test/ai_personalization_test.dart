import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/services/patient_pairing_store.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/services/tts_service.dart';
import 'package:dementia_care/core/theme/app_theme.dart';
import 'package:dementia_care/features/ai_personalization/data/recommendation_service.dart';
import 'package:dementia_care/features/ai_personalization/domain/activity_signals.dart';
import 'package:dementia_care/features/ai_personalization/domain/recommendation.dart';
import 'package:dementia_care/features/authentication/services/auth_service.dart';
import 'package:dementia_care/features/cognitive_games/data/game_repository.dart';
import 'package:dementia_care/features/cognitive_games/domain/game_catalog.dart';
import 'package:dementia_care/features/cognitive_games/presentation/cognitive_games_screen.dart';
import 'package:dementia_care/shared/models/models.dart';
import 'package:dementia_care/l10n/app_localizations.dart';

final _now = DateTime(2026, 12, 15, 10, 0);

PatientProfile _patient({
  String id = 'pat_ramesh_42',
  String cap = 'advanced',
  List<String> assigned = const [],
  int limit = 5,
}) =>
    PatientProfile(
      patientId: id,
      patientUid: 'uid_$id',
      fullName: 'Ramesh Kumar',
      preferredName: 'Ramesh',
      primaryCaregiverUid: 'uid_caregiver',
      age: 78,
      emergencyContactName: 'Asha',
      emergencyContactPhone: '+919876543210',
      clinicianDiagnosisNote: 'Early-stage Alzheimer disease',
      clinicianSeverityCategory: 'moderate',
      clinicalInfo: const ClinicalInfo(medications: 'Donepezil 5mg'),
      maxAllowedDifficulty: cap,
      preferredActivities: assigned,
      dailyActivityLimit: limit,
      createdAt: _now,
      updatedAt: _now,
    );

GameSession _s(
  String game,
  double accuracy, {
  DifficultyLevel level = DifficultyLevel.beginner,
  Duration ago = const Duration(days: 1),
  bool stopped = false,
  bool tired = false,
}) {
  final at = _now.subtract(ago);
  final id = '${game}_${at.microsecondsSinceEpoch}';
  return GameSession(
    sessionId: id,
    patientId: 'pat_ramesh_42',
    gameId: game,
    difficulty: level,
    score: (accuracy * 100).round(),
    accuracy: accuracy,
    attempts: 10,
    completionTimeSeconds: 120,
    stoppedEarly: stopped,
    tirednessReported: tired,
    completedAt: at,
    updatedAt: at,
    idempotencyKey: id,
  );
}

CaregiverFeedback _fb(String game, String mood, {String comment = ''}) => CaregiverFeedback(
      feedbackId: 'f_$game$mood',
      patientId: 'pat_ramesh_42',
      caregiverUid: 'uid_caregiver',
      gameId: game,
      moodTag: mood,
      comment: comment,
      createdAt: _now,
    );

ActivitySignals _signals(PatientProfile p, List<GameSession> sessions, [List<CaregiverFeedback> fb = const []]) =>
    ActivitySignals.from(patient: p, sessions: sessions, feedback: fb, now: _now);

class _FakeModel implements RecommendationModel {
  _FakeModel(this.reply);

  FutureOr<String> Function(String json) reply;
  final List<String> prompts = [];

  @override
  Future<String> generate(String signalsJson) async {
    prompts.add(signalsJson);
    return reply(signalsJson);
  }
}

class _MemoryStore implements RecommendationStore {
  final List<AiRecommendation> saved = [];
  var _id = 0;

  @override
  Future<AiRecommendation?> latest(String patientId) async {
    final mine = saved.where((r) => r.patientId == patientId).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return mine.firstOrNull;
  }

  @override
  Future<void> save(AiRecommendation recommendation) async => saved.add(recommendation);

  @override
  String newId() => 'rec_${_id++}';
}

String _reply({
  String game = GameIds.matchingCards,
  String level = 'intermediate',
  String reason = 'You did well last time. Let us try a little more.',
  Object recommendBreak = false,
  String? alt,
}) =>
    jsonEncode({
      'recommendedActivityId': game,
      'recommendedDifficulty': level,
      'reason': reason,
      'recommendBreak': recommendBreak,
      if (alt != null) 'alternativeActivityId': alt,
    });

void main() {
  group('privacy guard', () {
    test('nothing identifying or clinical is in what Gemini receives', () {
      final p = _patient();
      final json = jsonEncode(_signals(p, [
        _s(GameIds.matchingCards, 0.9),
      ], [
        _fb(GameIds.matchingCards, 'enjoyed', comment: 'Ramesh smiled when Asha visited'),
      ]).toJson());

      for (final secret in [
        'Ramesh',
        'Kumar',
        'Asha',
        '9876543210',
        'pat_ramesh_42',
        'uid_',
        'Alzheimer',
        'Donepezil',
        'moderate',
        'severity',
        'diagnos',
        'smiled',
        '"age"',
        '78',
      ]) {
        expect(json.toLowerCase().contains(secret.toLowerCase()), isFalse, reason: 'leaked "$secret": $json');
      }
      // The clinician cap travels only as the allowed level names.
      expect(json, contains('"allowedDifficulties":["beginner","intermediate","advanced"]'));
    });

    test('the model sees only signals JSON (checked through the service)', () async {
      final model = _FakeModel((_) => _reply());
      final service = RecommendationService(store: _MemoryStore(), model: model);
      await service.recommend(patient: _patient(), sessions: [_s(GameIds.matchingCards, 0.9)], now: _now);
      expect(model.prompts.single, isNot(contains('Ramesh')));
      expect(jsonDecode(model.prompts.single), isA<Map<String, dynamic>>());
    });
  });

  group('local recommender', () {
    const local = LocalRecommender();

    test('steps difficulty up after consistent success, capped by the clinician', () {
      final sessions = [for (var i = 1; i <= 3; i++) _s(GameIds.matchingCards, 0.92, ago: Duration(hours: i))];
      final open = local.recommend(_signals(_patient(assigned: [GameIds.matchingCards]), sessions), patientSeed: 0);
      expect(open.difficulty, DifficultyLevel.intermediate);
      expect(open.reason, contains('doing very well'));

      final capped = local.recommend(_signals(_patient(assigned: [GameIds.matchingCards], cap: 'beginner'), sessions),
          patientSeed: 0);
      expect(capped.difficulty, DifficultyLevel.beginner);
    });

    test('steps difficulty down when accuracy is low', () {
      final sessions = [
        for (var i = 1; i <= 3; i++)
          _s(GameIds.sequenceGame, 0.45, level: DifficultyLevel.intermediate, ago: Duration(hours: i + 5)),
      ];
      final r = local.recommend(_signals(_patient(assigned: [GameIds.sequenceGame]), sessions), patientSeed: 0);
      expect(r.difficulty, DifficultyLevel.beginner);
      expect(r.recommendBreak, isFalse);
    });

    test('recommends a break after tiredness or at the daily limit', () {
      final tired = local.recommend(
        _signals(
            _patient(), [_s(GameIds.matchingCards, 0.8, ago: const Duration(minutes: 30), tired: true, stopped: true)]),
        patientSeed: 0,
      );
      expect(tired.recommendBreak, isTrue);
      expect(tired.difficulty, DifficultyLevel.beginner);

      final full = local.recommend(
        _signals(_patient(limit: 2), [
          _s(GameIds.matchingCards, 0.8, ago: const Duration(hours: 1)),
          _s(GameIds.findDifference, 0.8, ago: const Duration(hours: 3)),
        ]),
        patientSeed: 0,
      );
      expect(full.recommendBreak, isTrue);
      expect(full.reason, contains('all of today'));
    });

    test('avoids games the caregiver marked frustrating and prefers enjoyed ones', () {
      final r = local.recommend(
        _signals(_patient(), const [], [
          _fb(GameIds.matchingCards, 'frustrated'),
          _fb(GameIds.sequenceGame, 'enjoyed'),
        ]),
        patientSeed: 0,
      );
      expect(r.gameId, GameIds.sequenceGame);
      expect(r.alternativeGameId, isNot(GameIds.matchingCards));
    });

    test('patients with the same severity get different suggestions', () {
      // Same clinician-entered category ("moderate"), different histories.
      final a = local.recommend(
        _signals(
            _patient(id: 'pat_a'),
            [for (var i = 1; i <= 3; i++) _s(GameIds.matchingCards, 0.95, ago: Duration(hours: 30 + i))],
            [_fb(GameIds.matchingCards, 'enjoyed')]),
        patientSeed: stableHash('pat_a'),
      );
      final b = local.recommend(
        _signals(
            _patient(id: 'pat_b'),
            [for (var i = 1; i <= 3; i++) _s(GameIds.findDifference, 0.4, ago: Duration(hours: 30 + i))],
            [_fb(GameIds.sequenceGame, 'enjoyed')]),
        patientSeed: stableHash('pat_b'),
      );
      expect((a.gameId, a.difficulty), isNot((b.gameId, b.difficulty)));

      // Brand-new patients are rotated by a stable per-patient seed.
      final starts = {
        for (final id in ['p1', 'p2', 'p3', 'p4', 'p5', 'p6'])
          local.recommend(_signals(_patient(id: id), const []), patientSeed: stableHash(id)).gameId,
      };
      expect(starts.length, greaterThan(1));
      expect(stableHash('pat_a'), stableHash('pat_a'));
    });
  });

  group('model reply validation', () {
    final s =
        _signals(_patient(cap: 'intermediate', assigned: [GameIds.matchingCards, GameIds.sequenceGame]), const []);

    test('accepts a well-formed reply, even inside a code fence', () {
      final r = validateModelReply('```json\n${_reply(alt: GameIds.sequenceGame)}\n```', s)!;
      expect(r.gameId, GameIds.matchingCards);
      expect(r.difficulty, DifficultyLevel.intermediate);
      expect(r.alternativeGameId, GameIds.sequenceGame);
      expect(r.source, RecommendationSource.gemini);
    });

    test('rejects games, levels, or types outside the allowlist', () {
      expect(validateModelReply(_reply(game: GameIds.findDifference), s), isNull, reason: 'not assigned');
      expect(validateModelReply(_reply(game: 'chess'), s), isNull);
      expect(validateModelReply(_reply(level: 'expert'), s), isNull);
      expect(validateModelReply(_reply(recommendBreak: 'yes'), s), isNull);
      expect(validateModelReply('not json', s), isNull);
      expect(validateModelReply('[1,2]', s), isNull);
      expect(validateModelReply(_reply(reason: ''), s), isNull);
    });

    test('rejects medical language', () {
      for (final reason in [
        'Your dementia seems better.',
        'This helps treat memory loss.',
        'Your severity is improving.',
        'Ask your doctor first.',
      ]) {
        expect(validateModelReply(_reply(reason: reason), s), isNull, reason: reason);
      }
    });

    test('applies the clinician cap and the daily limit locally', () {
      expect(validateModelReply(_reply(level: 'advanced'), s)!.difficulty, DifficultyLevel.intermediate);
      final full = _signals(_patient(limit: 1), [_s(GameIds.matchingCards, 0.9, ago: const Duration(hours: 1))]);
      expect(validateModelReply(_reply(), full)!.recommendBreak, isTrue);
      expect(validateModelReply(_reply(alt: GameIds.matchingCards), s)!.alternativeGameId, isNull, reason: 'same game');
    });
  });

  group('recommendation service', () {
    test('uses Gemini when it answers well and stores the result', () async {
      final store = _MemoryStore();
      final service = RecommendationService(store: store, model: _FakeModel((_) => _reply()));
      final r = await service.recommend(patient: _patient(), sessions: [_s(GameIds.matchingCards, 0.9)], now: _now);
      expect(r.source, RecommendationSource.gemini);
      expect(store.saved.single.source, 'gemini');
      expect(store.saved.single.patientId, 'pat_ramesh_42');
    });

    test('falls back to local rules on errors, invalid replies, and timeouts', () async {
      for (final model in [
        _FakeModel((_) => throw StateError('offline')),
        _FakeModel((_) => _reply(game: 'chess')),
        _FakeModel((_) => Completer<String>().future),
      ]) {
        final store = _MemoryStore();
        final service = RecommendationService(store: store, model: model, timeout: const Duration(milliseconds: 20));
        final r = await service.recommend(patient: _patient(), sessions: const [], now: _now);
        expect(r.source, RecommendationSource.localFallback);
        expect(store.saved.single.source, 'local_fallback');
      }
      final noModel = RecommendationService(store: _MemoryStore());
      expect((await noModel.recommend(patient: _patient(), sessions: const [], now: _now)).source,
          RecommendationSource.localFallback);
    });

    test('reuses a fresh suggestion until a new game is played', () async {
      final model = _FakeModel((_) => _reply());
      final service = RecommendationService(store: _MemoryStore(), model: model);
      final history = [_s(GameIds.matchingCards, 0.9)];
      await service.recommend(patient: _patient(), sessions: history, now: _now);
      await service.recommend(patient: _patient(), sessions: history, now: _now.add(const Duration(hours: 1)));
      expect(model.prompts, hasLength(1), reason: 'reused');

      final later = _now.add(const Duration(hours: 2));
      await service.recommend(
        patient: _patient(),
        sessions: [...history, _s(GameIds.sequenceGame, 0.7, ago: Duration.zero).withTime(later)],
        now: later.add(const Duration(minutes: 1)),
      );
      expect(model.prompts, hasLength(2), reason: 'new game played');

      // A clinician lowering the cap invalidates a stored higher-level suggestion.
      await service.recommend(
        patient: _patient(cap: 'beginner'),
        sessions: [...history, _s(GameIds.sequenceGame, 0.7).withTime(later)],
        now: later.add(const Duration(minutes: 2)),
      );
      expect(model.prompts, hasLength(3));
    });
  });

  testWidgets('Patient games hub shows the personalized suggestion', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    final session =
        SessionController(authService: _PatientAuth(), pairingStore: PatientPairingStore(store: _MemStore()));
    await session.signInWithEmail(email: 'p@test', password: 'x', role: UserRole.patient);
    final service = RecommendationService(
      store: _MemoryStore(),
      model: _FakeModel(
          (_) => _reply(game: GameIds.sequenceGame, level: 'beginner', reason: 'Let us put a morning in order.')),
    );

    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<SessionController>.value(value: session),
        Provider<TtsService>.value(value: _SilentTts()),
        Provider<GameRepository?>.value(value: _Games()),
        Provider<RecommendationService?>.value(value: service),
      ],
      child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.buildTheme(highContrast: false),
          home: CognitiveGamesScreen(clock: () => _now)),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Suggested for You'), findsOneWidget);
    expect(find.text('Let us put a morning in order.'), findsOneWidget);
    expect(find.text('Play Sequence & Remember (Easy)'), findsOneWidget);
  });
}

extension on GameSession {
  GameSession withTime(DateTime at) => GameSession(
        sessionId: '${sessionId}_$at',
        patientId: patientId,
        gameId: gameId,
        difficulty: difficulty,
        score: score,
        accuracy: accuracy,
        attempts: attempts,
        completionTimeSeconds: completionTimeSeconds,
        stoppedEarly: stoppedEarly,
        tirednessReported: tirednessReported,
        completedAt: at,
        updatedAt: at,
        idempotencyKey: '${sessionId}_$at',
      );
}

class _MemStore implements KeyValueSecureStore {
  final Map<String, String> _data = {};

  @override
  Future<void> delete(String key) async => _data.remove(key);

  @override
  Future<String?> read(String key) async => _data[key];

  @override
  Future<void> write(String key, String value) async => _data[key] = value;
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
          uid: 'uid_pat_ramesh_42',
          email: email,
          displayName: 'Ramesh',
          role: UserRole.patient,
          linkedPatientId: 'pat_ramesh_42',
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

class _Games implements GameRepository {
  @override
  Stream<List<GameSession>> watchSessions(String patientId) => Stream.value([_s(GameIds.matchingCards, 0.7)]);

  @override
  Future<void> saveSession(GameSession session) async {}
}
