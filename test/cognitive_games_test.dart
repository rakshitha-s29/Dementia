import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/services/patient_pairing_store.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/services/tts_service.dart';
import 'package:dementia_care/core/theme/app_theme.dart';
import 'package:dementia_care/features/authentication/services/auth_service.dart';
import 'package:dementia_care/features/cognitive_games/data/game_repository.dart';
import 'package:dementia_care/features/cognitive_games/domain/game_catalog.dart';
import 'package:dementia_care/features/cognitive_games/find_difference/find_difference_engine.dart';
import 'package:dementia_care/features/cognitive_games/find_difference/find_difference_game.dart';
import 'package:dementia_care/features/cognitive_games/matching_cards/matching_cards_engine.dart';
import 'package:dementia_care/features/cognitive_games/matching_cards/matching_cards_game.dart';
import 'package:dementia_care/features/cognitive_games/presentation/cognitive_games_screen.dart';
import 'package:dementia_care/features/cognitive_games/presentation/game_play_screen.dart';
import 'package:dementia_care/features/cognitive_games/presentation/game_shell.dart';
import 'package:dementia_care/features/cognitive_games/sequence_game/sequence_engine.dart';
import 'package:dementia_care/features/cognitive_games/sequence_game/sequence_game.dart';
import 'package:dementia_care/shared/models/models.dart';
import 'package:dementia_care/l10n/app_localizations.dart';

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

class _PatientAuth implements AuthService {
  _PatientAuth({required this.dailyLimit, required this.maxDifficulty});

  final int dailyLimit;
  final String maxDifficulty;

  @override
  Future<AuthSessionResult> signInWithEmailAndPassword({
    required String email,
    required String password,
    required UserRole expectedRole,
  }) async {
    return AuthSessionResult(
      user: AppUser(
        uid: 'uid_patient_1',
        email: email,
        displayName: 'Ramesh',
        role: UserRole.patient,
        linkedPatientId: _patientId,
        createdAt: _now,
        updatedAt: _now,
      ),
      patientProfile: PatientProfile(
        patientId: _patientId,
        patientUid: 'uid_patient_1',
        fullName: 'Ramesh Kumar',
        preferredName: 'Ramesh',
        primaryCaregiverUid: 'uid_caregiver',
        dailyActivityLimit: dailyLimit,
        maxAllowedDifficulty: maxDifficulty,
        createdAt: _now,
        updatedAt: _now,
      ),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class _FakeTts implements TtsService {
  final List<String> spoken = [];

  @override
  Future<void> speak(String text, {String languageCode = 'en'}) async => spoken.add(text);

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {}
}

class _FakeGameRepository implements GameRepository {
  _FakeGameRepository([List<GameSession>? sessions]) : sessions = sessions ?? [];

  final List<GameSession> sessions;
  final List<GameSession> saved = [];

  @override
  Stream<List<GameSession>> watchSessions(String patientId) => Stream.value(List.of(sessions));

  @override
  Future<void> saveSession(GameSession session) async => saved.add(session);
}

class _RecordingController implements GameRoundController {
  Map<String, Object?>? details;

  @override
  void setDetails(Map<String, Object?> d) => details = d;

  int correct = 0;
  int incorrect = 0;
  bool completed = false;

  @override
  void recordCorrect() => correct++;

  @override
  void recordIncorrect() => incorrect++;

  @override
  void complete() => completed = true;
}

GameSession _session(String id, DateTime at, {String gameId = GameIds.matchingCards}) => GameSession(
      sessionId: id,
      patientId: _patientId,
      gameId: gameId,
      difficulty: DifficultyLevel.beginner,
      score: 80,
      accuracy: 0.8,
      attempts: 5,
      completionTimeSeconds: 90,
      completedAt: at,
      updatedAt: at,
      idempotencyKey: id,
    );

Future<_FakeGameRepository> _pump(
  WidgetTester tester, {
  Widget? home,
  GoRouter? router,
  _FakeGameRepository? repository,
  int dailyLimit = 5,
  String maxDifficulty = 'advanced',
}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);

  final session = SessionController(
    authService: _PatientAuth(dailyLimit: dailyLimit, maxDifficulty: maxDifficulty),
    pairingStore: PatientPairingStore(store: _InMemoryStore()),
  );
  await session.signInWithEmail(email: 'p@test', password: 'x', role: UserRole.patient);
  final repo = repository ?? _FakeGameRepository();
  final theme = AppTheme.buildTheme(highContrast: false);

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<SessionController>.value(value: session),
        Provider<TtsService>.value(value: _FakeTts()),
        Provider<GameRepository?>.value(value: repo),
      ],
      child: router != null
          ? MaterialApp.router(
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              theme: theme,
              routerConfig: router)
          : MaterialApp(
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              theme: theme,
              home: home),
    ),
  );
  await tester.pumpAndSettle();
  return repo;
}

/// Minimal game used to drive the shell directly.
Widget _probeGame(BuildContext context, GameRoundController controller, int round) {
  return Column(
    children: [
      Text('Round $round'),
      TextButton(onPressed: controller.recordCorrect, child: const Text('right')),
      TextButton(onPressed: controller.recordIncorrect, child: const Text('wrong')),
      TextButton(onPressed: controller.complete, child: const Text('finish')),
    ],
  );
}

GameShell _shell() => GameShell(
      game: GameCatalog.byId(GameIds.matchingCards)!,
      difficulty: DifficultyLevel.intermediate,
      builder: _probeGame,
      clock: () => _now,
    );

void main() {
  group('difficulty cap', () {
    test('allowedUpTo honours the clinician cap and defaults safely', () {
      expect(DifficultyLabels.allowedUpTo('intermediate'), [DifficultyLevel.beginner, DifficultyLevel.intermediate]);
      expect(DifficultyLabels.allowedUpTo(null), DifficultyLevel.values);
      expect(DifficultyLabels.allowedUpTo('bogus'), [DifficultyLevel.beginner]);
      expect(DifficultyLabels.clampTo(DifficultyLevel.advanced, 'beginner'), DifficultyLevel.beginner);
      expect(DifficultyLabels.clampTo(DifficultyLevel.beginner, 'advanced'), DifficultyLevel.beginner);
    });

    test('sessionsPlayedOn counts only the same calendar day', () {
      final sessions = [
        _session('a', _now.subtract(const Duration(hours: 1))),
        _session('b', _now.subtract(const Duration(days: 1))),
      ];
      expect(sessionsPlayedOn(sessions, _now), 1);
    });
  });

  group('MatchingCardsEngine', () {
    test('deals pairs sized by difficulty', () {
      for (final (level, pairs) in [
        (DifficultyLevel.beginner, 3),
        (DifficultyLevel.intermediate, 4),
        (DifficultyLevel.advanced, 6),
      ]) {
        final engine = MatchingCardsEngine(difficulty: level, random: Random(1));
        expect(engine.cards, hasLength(pairs * 2));
        for (var p = 0; p < pairs; p++) {
          expect(engine.cards.where((c) => c.pairId == p), hasLength(2));
        }
      }
    });

    test('match keeps cards open, mismatch must be hidden before next flip', () {
      final engine = MatchingCardsEngine(difficulty: DifficultyLevel.beginner, random: Random(2));
      final first = engine.cards[0].pairId;
      final partner = engine.cards.indexWhere((c) => c.pairId == first, 1);
      final other = engine.cards.indexWhere((c) => c.pairId != first);

      expect(engine.flip(0), FlipOutcome.firstCard);
      expect(engine.flip(0), FlipOutcome.ignored);
      expect(engine.flip(other), FlipOutcome.mismatch);
      expect(engine.flip(partner), FlipOutcome.ignored, reason: 'blocked until hidden');
      engine.hideMismatch();
      expect(engine.flip(0), FlipOutcome.firstCard);
      expect(engine.flip(partner), FlipOutcome.match);
      expect(engine.matched, {0, partner});
    });
  });

  group('FindDifferenceEngine', () {
    test('second picture differs exactly at the difference cells', () {
      for (final level in DifficultyLevel.values) {
        final engine = FindDifferenceEngine(difficulty: level, random: Random(3));
        expect(engine.original, hasLength(engine.columns * engine.rows));
        for (var i = 0; i < engine.original.length; i++) {
          final a = engine.original[i];
          final b = engine.changed[i];
          final differs = a.item != b.item || a.color != b.color;
          expect(differs, engine.differences.contains(i), reason: '$level cell $i');
        }
      }
    });

    test('taps classify found, already found, and wrong', () {
      final engine = FindDifferenceEngine(difficulty: DifficultyLevel.beginner, random: Random(4));
      final diff = engine.differences.first;
      final same = List.generate(9, (i) => i).firstWhere((i) => !engine.differences.contains(i));
      expect(engine.tap(same), DifferenceTap.wrong);
      expect(engine.tap(diff), DifferenceTap.found);
      expect(engine.tap(diff), DifferenceTap.alreadyFound);
      expect(engine.remaining, 1);
    });
  });

  group('SequenceEngine', () {
    test('length scales with difficulty and the shuffle is never already solved', () {
      for (var seed = 0; seed < 20; seed++) {
        final engine = SequenceEngine(difficulty: DifficultyLevel.beginner, random: Random(seed));
        expect(engine.steps, hasLength(3));
        expect(engine.shuffled, isNot(orderedEquals(engine.steps)));
      }
      expect(SequenceEngine(difficulty: DifficultyLevel.advanced, random: Random(1)).steps, hasLength(5));
      expect(SequenceEngine(difficulty: DifficultyLevel.advanced, random: Random(1)).allowsHint, isFalse);
    });

    test('only the next step in order is accepted', () {
      final engine = SequenceEngine(difficulty: DifficultyLevel.intermediate, random: Random(5));
      expect(engine.pick(engine.steps[1]), StepPick.wrong);
      expect(engine.pick(engine.steps[0]), StepPick.correct);
      expect(engine.pick(engine.steps[0]), StepPick.ignored);
    });
  });

  group('GameShell', () {
    testWidgets('saves a completed session with engagement metrics', (tester) async {
      final repo = await _pump(tester, home: _shell());

      await tester.tap(find.text('right'));
      await tester.tap(find.text('right'));
      await tester.tap(find.text('right'));
      await tester.tap(find.text('wrong'));
      await tester.tap(find.text('finish'));
      await tester.pumpAndSettle();

      expect(find.text('Well Done!'), findsOneWidget);
      expect(find.text('3 good choices in 4 tries'), findsOneWidget);
      expect(find.textContaining('not a medical test'), findsOneWidget);
      final saved = repo.saved.single;
      expect(saved.patientId, _patientId);
      expect(saved.gameId, GameIds.matchingCards);
      expect(saved.difficulty, DifficultyLevel.intermediate);
      expect(saved.attempts, 4);
      expect(saved.accuracy, 0.75);
      expect(saved.score, 75);
      expect(saved.stoppedEarly, isFalse);
      expect(saved.idempotencyKey, saved.sessionId);

      await tester.tap(find.text('Play Again'));
      await tester.pumpAndSettle();
      expect(find.text('Round 1'), findsOneWidget);
    });

    testWidgets('Take a Break → I Feel Tired saves a stopped, tired session', (tester) async {
      final repo = await _pump(tester, home: _shell());

      await tester.tap(find.text('right'));
      await tester.tap(find.text('Take a Break'));
      await tester.pumpAndSettle();
      expect(find.text('Keep Playing'), findsOneWidget);
      await tester.tap(find.text('I Feel Tired'));
      await tester.pumpAndSettle();

      final saved = repo.saved.single;
      expect(saved.stoppedEarly, isTrue);
      expect(saved.tirednessReported, isTrue);
    });

    testWidgets('stopping before playing saves nothing', (tester) async {
      final repo = await _pump(tester, home: _shell());
      await tester.tap(find.text('Take a Break'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Stop for Now'));
      await tester.pumpAndSettle();
      expect(repo.saved, isEmpty);
    });

    testWidgets('daily limit blocks a new game and hides Play Again at the limit', (tester) async {
      final full = _FakeGameRepository([
        _session('a', _now.subtract(const Duration(hours: 1))),
        _session('b', _now.subtract(const Duration(hours: 2))),
      ]);
      await _pump(tester, home: _shell(), repository: full, dailyLimit: 2);
      expect(find.text('Time to Rest'), findsOneWidget);
      expect(find.text('right'), findsNothing);
    });

    testWidgets('last allowed game shows the rest message instead of Play Again', (tester) async {
      final repo = _FakeGameRepository([_session('a', _now.subtract(const Duration(hours: 1)))]);
      await _pump(tester, home: _shell(), repository: repo, dailyLimit: 2);
      await tester.tap(find.text('right'));
      await tester.tap(find.text('finish'));
      await tester.pumpAndSettle();
      expect(find.text('Play Again'), findsNothing);
      expect(find.text('That is all the games for today. Well done!'), findsOneWidget);
    });
  });

  group('games played to completion', () {
    testWidgets('Matching Cards: a mismatch flips back, all pairs completes', (tester) async {
      final controller = _RecordingController();
      final layout = MatchingCardsEngine(difficulty: DifficultyLevel.beginner, random: Random(7));
      await _pump(
        tester,
        home: Scaffold(
          body: MatchingCardsGame(controller: controller, difficulty: DifficultyLevel.beginner, random: Random(7)),
        ),
      );

      Future<void> tapCard(int index) async {
        await tester.tap(find.byKey(ValueKey('card_${index + 1}')));
        await tester.pump();
      }

      final other = layout.cards.indexWhere((c) => c.pairId != layout.cards[0].pairId);
      await tapCard(0);
      await tapCard(other);
      expect(controller.incorrect, 1);
      await tester.pump(MatchingCardsGame.mismatchPause);

      for (var pair = 0; pair < layout.pairCount; pair++) {
        final indices = [
          for (var i = 0; i < layout.cards.length; i++)
            if (layout.cards[i].pairId == pair) i
        ];
        await tapCard(indices[0]);
        await tapCard(indices[1]);
      }
      expect(controller.correct, 3);
      expect(controller.completed, isTrue);
      expect(find.text('3 of 3 pairs found'), findsOneWidget);
    });

    testWidgets('Find the Difference: wrong tap counted, all differences completes', (tester) async {
      final controller = _RecordingController();
      final layout = FindDifferenceEngine(difficulty: DifficultyLevel.beginner, random: Random(8));
      await _pump(
        tester,
        home: Scaffold(
          body: FindDifferenceGame(controller: controller, difficulty: DifficultyLevel.beginner, random: Random(8)),
        ),
      );

      final same = List.generate(9, (i) => i).firstWhere((i) => !layout.differences.contains(i));
      await tester.tap(find.byKey(ValueKey('second_cell_$same')));
      await tester.pump();
      expect(controller.incorrect, 1);

      for (final index in layout.differences) {
        final cell = find.byKey(ValueKey('second_cell_$index'));
        await tester.ensureVisible(cell);
        await tester.pumpAndSettle();
        await tester.tap(cell);
        await tester.pump();
      }
      expect(controller.correct, 2);
      expect(controller.completed, isTrue);
    });

    testWidgets('Sequence: remember, then tap steps in order', (tester) async {
      final controller = _RecordingController();
      final layout = SequenceEngine(difficulty: DifficultyLevel.beginner, random: Random(9));
      await _pump(
        tester,
        home: Scaffold(
          body: SequenceGame(controller: controller, difficulty: DifficultyLevel.beginner, random: Random(9)),
        ),
      );

      expect(find.text(layout.title), findsOneWidget);
      await tester.tap(find.text('I\'m Ready'));
      await tester.pumpAndSettle();
      expect(find.text('Show Me the Steps Again'), findsOneWidget);

      await tester.tap(find.text(layout.steps[1].label));
      await tester.pump();
      expect(controller.incorrect, 1);

      for (final step in layout.steps) {
        final button = find.widgetWithText(OutlinedButton, step.label);
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        await tester.tap(button);
        await tester.pump();
      }
      expect(controller.correct, 3);
      expect(controller.completed, isTrue);
    });
  });

  group('Games hub', () {
    GoRouter router() => GoRouter(
          initialLocation: '/patient/cognitive-games',
          routes: [
            GoRoute(
              path: '/patient/cognitive-games',
              builder: (_, __) => CognitiveGamesScreen(clock: () => _now),
            ),
            GoRoute(
              path: '/patient/cognitive-games/play/:gameId',
              builder: (_, state) => Scaffold(
                body: Text('PLAY ${state.pathParameters['gameId']} ${state.uri.queryParameters['level']}'),
              ),
            ),
          ],
        );

    testWidgets('shows allowance, caps levels, history, and launches a game', (tester) async {
      final repo = _FakeGameRepository([
        _session('a', _now.subtract(const Duration(hours: 1)), gameId: GameIds.sequenceGame),
        _session('b', _now.subtract(const Duration(days: 1))),
      ]);
      await _pump(tester, router: router(), repository: repo, maxDifficulty: 'intermediate');

      expect(find.text('Games today: 1 of 5'), findsOneWidget);
      expect(find.text('Medium'), findsOneWidget);
      expect(find.text('Harder'), findsNothing);
      await tester.tap(find.text('Medium'));
      await tester.pumpAndSettle();

      // History sits below the fold of the lazy list.
      final list = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(find.textContaining('14 Dec'), 300, scrollable: list);
      expect(find.text('Recent Games'), findsOneWidget);
      expect(find.textContaining('4 good choices in 5 tries'), findsNWidgets(2));

      await tester.scrollUntilVisible(find.text('Play Find the Difference'), -300, scrollable: list);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Play Find the Difference'));
      await tester.pumpAndSettle();
      expect(find.text('PLAY find_difference intermediate'), findsOneWidget);
    });

    testWidgets('disables play once the daily limit is reached', (tester) async {
      final repo = _FakeGameRepository([
        _session('a', _now.subtract(const Duration(hours: 1))),
      ]);
      await _pump(tester, router: router(), repository: repo, dailyLimit: 1);

      expect(find.text('All done for today'), findsOneWidget);
      final play = tester.widget<ButtonStyleButton>(
        find.ancestor(of: find.text('Play Matching Cards'), matching: find.bySubtype<ButtonStyleButton>()),
      );
      expect(play.onPressed, isNull);
    });
  });

  testWidgets('GamePlayScreen clamps a deep-linked level to the clinician cap', (tester) async {
    await _pump(
      tester,
      home: GamePlayScreen(
        gameId: GameIds.sequenceGame,
        requestedDifficulty: DifficultyLevel.advanced,
        random: Random(1),
        clock: () => _now,
      ),
      maxDifficulty: 'beginner',
    );
    expect(find.text('Easy'), findsOneWidget);
    // Beginner sequences have three steps.
    expect(find.byType(ListTile), findsNWidgets(3));
  });
}
