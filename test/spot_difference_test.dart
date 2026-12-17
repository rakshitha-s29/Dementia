import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:dementia_care/core/theme/app_theme.dart';
import 'package:dementia_care/features/cognitive_games/domain/game_catalog.dart';
import 'package:dementia_care/features/cognitive_games/find_difference/photo_difference_game.dart';
import 'package:dementia_care/features/cognitive_games/find_difference/photo_puzzle.dart';
import 'package:dementia_care/features/cognitive_games/find_difference/spot_skill.dart';
import 'package:dementia_care/features/cognitive_games/presentation/game_shell.dart';
import 'package:dementia_care/l10n/app_localizations.dart';
import 'package:dementia_care/shared/models/models.dart';

PhotoPuzzle _puzzle(String id, double difficulty, {int n = 5}) => PhotoPuzzle(
      id: id,
      width: 400,
      height: 500,
      difficulty: difficulty,
      differences: [
        for (var i = 0; i < n; i++) PuzzleDifference(x: 0.1 + 0.18 * i, y: 0.2 + 0.12 * i, r: 0.05, hardness: i / n),
      ],
    );

final _pack = [
  for (var i = 0; i < 12; i++) _puzzle('p$i', 0.35 + 0.04 * i),
];

SpotRoundResult _round({
  double difficulty = 0.5,
  int toFind = 4,
  int found = 4,
  int mistakes = 0,
  int hints = 0,
  double findEach = 8,
  double skill = SpotSkill.start,
  String id = 'p0',
}) =>
    SpotRoundResult(
      puzzleId: id,
      puzzleDifficulty: difficulty,
      toFind: toFind,
      found: found,
      mistakes: mistakes,
      hints: hints,
      findSeconds: List.filled(found, findEach),
      totalSeconds: findEach * found,
      skillBefore: skill,
    );

GameSession _session(SpotRoundResult r, DateTime at, {bool tired = false}) => GameSession(
      sessionId: 's$at',
      patientId: 'pat',
      gameId: GameIds.findDifference,
      difficulty: DifficultyLevel.advanced,
      score: 0,
      accuracy: 1,
      attempts: r.found + r.mistakes,
      completionTimeSeconds: r.totalSeconds.round(),
      completedAt: at,
      updatedAt: at,
      idempotencyKey: 's$at',
      tirednessReported: tired,
      details: Map<String, dynamic>.from(r.toDetails()),
    );

void main() {
  group('round performance', () {
    test('quick, accurate, unaided rounds score high; slow, error-prone, hinted ones low', () {
      final great = SpotSkill.performance(_round(findEach: 6));
      final slow = SpotSkill.performance(_round(findEach: 60));
      final sloppy = SpotSkill.performance(_round(findEach: 6, mistakes: 8));
      final hinted = SpotSkill.performance(_round(findEach: 6, hints: 3));
      final gaveUp = SpotSkill.performance(_round(found: 1, findEach: 30));
      expect(great, greaterThan(0.9));
      for (final worse in [slow, sloppy, hinted, gaveUp]) {
        expect(worse, lessThan(great));
      }
      expect(gaveUp, lessThan(0.4));
    });

    test('expected find time allows longer on harder pictures', () {
      // 20 s per find is slow on an easy picture but fine on a hard one.
      final easy = SpotSkill.performance(_round(difficulty: 0.2, findEach: 20));
      final hard = SpotSkill.performance(_round(difficulty: 0.9, findEach: 20));
      expect(hard, greaterThan(easy));
    });
  });

  group('skill updates', () {
    test('good rounds raise skill, poor rounds lower it, in small steps', () {
      final up = SpotSkill.update(0.4, _round(difficulty: 0.4, findEach: 5));
      final down = SpotSkill.update(0.4, _round(difficulty: 0.4, found: 1, mistakes: 6, findEach: 50));
      expect(up, greaterThan(0.4));
      expect(down, lessThan(0.4));
      expect(up - 0.4, lessThanOrEqualTo(0.10 + 1e-9));
      expect(0.4 - down, lessThanOrEqualTo(0.08 + 1e-9));
    });

    test('a tired round never lowers skill', () {
      final poor = _round(found: 1, mistakes: 5, findEach: 50);
      expect(SpotSkill.update(0.5, poor, tired: true), 0.5);
    });

    test('doing well on a harder picture counts for more than on an easy one', () {
      final r = _round(findEach: 9);
      final onHard = SpotSkill.update(0.4, _round(difficulty: 0.7, findEach: 9)) - 0.4;
      final onEasy = SpotSkill.update(0.4, _round(difficulty: 0.2, findEach: 9)) - 0.4;
      expect(onHard, greaterThan(onEasy));
      expect(r.medianFindSeconds, 9);
    });

    test('skill is rebuilt from saved sessions in time order, ignoring other games', () {
      final t0 = DateTime(2026, 12, 1);
      final sessions = [
        for (var i = 0; i < 6; i++)
          _session(_round(difficulty: 0.4, findEach: 5, id: 'p$i'), t0.add(Duration(days: i))),
        GameSession(
          sessionId: 'other',
          patientId: 'pat',
          gameId: GameIds.matchingCards,
          difficulty: DifficultyLevel.beginner,
          score: 0,
          accuracy: 0,
          attempts: 5,
          completionTimeSeconds: 600,
          completedAt: t0,
          updatedAt: t0,
          idempotencyKey: 'other',
        ),
      ];
      final skill = SpotSkill.fromHistory(sessions.reversed);
      expect(skill, greaterThan(SpotSkill.start + 0.2));
      expect(SpotSkill.recentPuzzles(sessions).take(2), ['p5', 'p4']);

      // Old sessions without picture details are skipped.
      expect(SpotSkill.fromHistory([sessions.last]), SpotSkill.start);
    });

    test('saved details round-trip, including the skill before and after', () {
      final r = _round(findEach: 7, mistakes: 1, hints: 1);
      final d = r.toDetails();
      expect(d['mode'], 'photo');
      expect((d['skillAfter']! as double) > 0, isTrue);
      final back = SpotRoundResult.fromDetails(Map<String, dynamic>.from(jsonDecode(jsonEncode(d)) as Map))!;
      expect((back.found, back.mistakes, back.hints, back.findSeconds.length), (4, 1, 1, 4));
      expect(SpotRoundResult.fromDetails({'mode': 'grid'}), isNull);
    });
  });

  group('getting tougher', () {
    test('as a player keeps doing well, pictures get harder and rounds stricter', () {
      var skill = SpotSkill.start;
      final recent = <String>[];
      final rng = Random(3);
      final picked = <double>[];
      final settings = <SpotRoundSettings>[];
      for (var round = 0; round < 25; round++) {
        final p = SpotSkill.choose(_pack, skill: skill, recent: recent, random: rng);
        final s = SpotSkill.settingsFor(skill, p);
        picked.add(p.difficulty);
        settings.add(s);
        expect(recent.take(4), isNot(contains(p.id)), reason: 'no repeats of the last 4 pictures');
        recent.insert(0, p.id);
        skill = SpotSkill.update(
            skill, _round(difficulty: p.difficulty, toFind: s.toFind, found: s.toFind, findEach: 5, skill: skill));
      }
      expect(picked.last, greaterThan(picked.first));
      expect(settings.last.level, greaterThan(settings.first.level));
      expect(settings.last.toFind, greaterThan(settings.first.toFind));
      expect(settings.last.tolerance, lessThan(settings.first.tolerance));
      expect(settings.first.autoHintAfter, isNotNull);
      expect(settings.last.autoHintAfter, isNull);
    });

    test('struggling brings it back down', () {
      var skill = 0.8;
      for (var i = 0; i < 8; i++) {
        skill = SpotSkill.update(skill, _round(difficulty: 0.7, found: 1, mistakes: 6, hints: 2, findEach: 80));
      }
      expect(skill, lessThan(0.4));
    });

    test('the caregiver level is a ceiling', () {
      expect(SpotSkill.capFor(DifficultyLevel.beginner), lessThan(SpotSkill.capFor(DifficultyLevel.intermediate)));
      final settings = SpotSkill.settingsFor(min(0.95, SpotSkill.capFor(DifficultyLevel.beginner)), _pack.last);
      expect(settings.level, lessThanOrEqualTo(5));
      expect(settings.autoHintAfter, isNotNull);
    });
  });

  test('tap targets: the circle, widened by tolerance, ignoring found ones', () {
    final p = _puzzle('t', 0.5);
    final d = p.differences[2];
    expect(p.hitTest(d.x, d.y, {}, 1), 2);
    expect(p.hitTest(d.x + 0.07, d.y, {}, 1), isNull);
    expect(p.hitTest(d.x + 0.07, d.y, {}, 1.7), 2);
    expect(p.hitTest(d.x, d.y, {2}, 1.7), isNull);
  });

  test('puzzle pack keeps only puzzles whose pictures are bundled', () async {
    final bundle = _FakeBundle({
      'assets/spot_difference/puzzles.json': jsonEncode({
        'puzzles': [
          {'id': 'a', 'width': 400, 'height': 500, 'difficulty': 0.4, 'differences': []},
          {'id': 'b', 'width': 400, 'height': 500, 'difficulty': 0.6, 'differences': []},
        ],
      }),
    }, assets: [
      'assets/spot_difference/images/a_a.jpg',
      'assets/spot_difference/images/a_b.jpg',
      'assets/spot_difference/images/b_a.jpg', // b's changed picture missing
    ]);
    final puzzles = await AssetPuzzlePackLoader(bundle: bundle).load();
    expect(puzzles.map((p) => p.id), ['a']);
  });

  testWidgets('a picture round: finds, a mistake, a hint, then completion with saved timings', (tester) async {
    tester.view.physicalSize = const Size(1080, 3200);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final controller = _Recorder();
    var now = Duration.zero;
    final puzzle = _puzzle('t', 0.5);
    const settings = SpotRoundSettings(level: 3, toFind: 3, tolerance: 1.5, autoHintAfter: Duration(seconds: 20));
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: AppTheme.buildTheme(highContrast: false),
      home: Scaffold(
        body: PhotoDifferenceRound(
            controller: controller, puzzle: puzzle, skill: 0.3, settings: settings, clock: () => now),
      ),
    ));
    await tester.pump();
    expect(find.text('0 of 3 differences found'), findsOneWidget);
    expect(find.text('Picture level 3 of 10'), findsOneWidget);

    final picture = find.bySemanticsLabel(RegExp(r'^Picture 2')).first;
    Future<void> tapAt(double x, double y) async {
      final box = tester.getRect(picture);
      await tester.tapAt(Offset(box.left + x * box.width, box.top + y * box.height));
      await tester.pump();
    }

    now = const Duration(seconds: 6);
    await tapAt(puzzle.differences[0].x, puzzle.differences[0].y);
    expect(controller.correct, 1);
    expect(find.text('1 of 3 differences found'), findsOneWidget);

    now = const Duration(seconds: 9);
    await tapAt(0.95, 0.05); // nothing changed there
    expect(controller.incorrect, 1);
    expect(find.text('That one is the same in both pictures. Keep looking.'), findsOneWidget);

    // No find for 20 s: a gentle hint appears by itself.
    await tester.pump(const Duration(seconds: 21));
    expect(find.text('Look inside the glowing circle.'), findsOneWidget);

    now = const Duration(seconds: 30);
    await tapAt(puzzle.differences[1].x, puzzle.differences[1].y);
    now = const Duration(seconds: 36);
    await tapAt(puzzle.differences[3].x, puzzle.differences[3].y);
    expect(controller.completed, isTrue);
    expect(find.text('You found them all!'), findsOneWidget);

    final saved = SpotRoundResult.fromDetails(Map<String, dynamic>.from(controller.details!))!;
    expect((saved.found, saved.mistakes, saved.hints, saved.toFind), (3, 1, 1, 3));
    expect(saved.findSeconds, [6, 24, 6]);
    await tester.pumpWidget(const SizedBox()); // stop timers and the hint animation
  });
}

class _Recorder implements GameRoundController {
  int correct = 0;
  int incorrect = 0;
  bool completed = false;
  Map<String, Object?>? details;

  @override
  void recordCorrect() => correct++;

  @override
  void recordIncorrect() => incorrect++;

  @override
  void complete() => completed = true;

  @override
  void setDetails(Map<String, Object?> d) => details = d;
}

class _FakeBundle extends CachingAssetBundle {
  _FakeBundle(this.strings, {required this.assets});

  final Map<String, String> strings;
  final List<String> assets;

  @override
  Future<ByteData> load(String key) async {
    if (key == 'AssetManifest.bin') {
      final manifest = {
        for (final a in assets)
          a: [
            <String, Object>{'asset': a}
          ],
      };
      return const StandardMessageCodec().encodeMessage(manifest)!;
    }
    final s = strings[key];
    if (s == null) throw FlutterError('missing $key');
    return ByteData.sublistView(Uint8List.fromList(utf8.encode(s)));
  }
}
