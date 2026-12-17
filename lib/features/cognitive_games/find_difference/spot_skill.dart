import 'dart:math';

import 'package:dementia_care/features/cognitive_games/domain/game_catalog.dart';
import 'package:dementia_care/features/cognitive_games/find_difference/photo_puzzle.dart';
import 'package:dementia_care/shared/models/models.dart';

/// What one picture round records. Saved in [GameSession.details] so the
/// skill can be recalculated from history on any device.
class SpotRoundResult {
  const SpotRoundResult({
    required this.puzzleId,
    required this.puzzleDifficulty,
    required this.toFind,
    required this.found,
    required this.mistakes,
    required this.hints,
    required this.findSeconds,
    required this.totalSeconds,
    required this.skillBefore,
  });

  static const mode = 'photo';

  final String puzzleId;
  final double puzzleDifficulty;
  final int toFind;
  final int found;
  final int mistakes;
  final int hints;

  /// Seconds between finds (the first is from the start): response times.
  final List<double> findSeconds;
  final double totalSeconds;
  final double skillBefore;

  bool get completed => found >= toFind;

  double? get medianFindSeconds {
    if (findSeconds.isEmpty) return null;
    final s = [...findSeconds]..sort();
    final m = s.length ~/ 2;
    return s.length.isOdd ? s[m] : (s[m - 1] + s[m]) / 2;
  }

  Map<String, Object?> toDetails() => {
        'mode': mode,
        'puzzleId': puzzleId,
        'puzzleDifficulty': puzzleDifficulty,
        'toFind': toFind,
        'found': found,
        'mistakes': mistakes,
        'hints': hints,
        'findSeconds': [for (final s in findSeconds) double.parse(s.toStringAsFixed(1))],
        'totalSeconds': double.parse(totalSeconds.toStringAsFixed(1)),
        'skillBefore': double.parse(skillBefore.toStringAsFixed(3)),
        'skillAfter': double.parse(SpotSkill.update(skillBefore, this).toStringAsFixed(3)),
      };

  static SpotRoundResult? fromDetails(Map<String, dynamic>? d) {
    if (d == null || d['mode'] != mode) return null;
    num n(String k) => (d[k] as num?) ?? 0;
    return SpotRoundResult(
      puzzleId: d['puzzleId'] as String? ?? '',
      puzzleDifficulty: n('puzzleDifficulty').toDouble(),
      toFind: n('toFind').toInt(),
      found: n('found').toInt(),
      mistakes: n('mistakes').toInt(),
      hints: n('hints').toInt(),
      findSeconds: [for (final s in (d['findSeconds'] as List? ?? const [])) (s as num).toDouble()],
      totalSeconds: n('totalSeconds').toDouble(),
      skillBefore: n('skillBefore').toDouble(),
    );
  }
}

/// How one round is set up for the current skill.
class SpotRoundSettings {
  const SpotRoundSettings({
    required this.level,
    required this.toFind,
    required this.tolerance,
    required this.autoHintAfter,
  });

  /// 1–10, shown to the player and caregiver.
  final int level;

  /// How many of the picture's differences must be found.
  final int toFind;

  /// Tap target size (1 = the circle in the answer key).
  final double tolerance;

  /// When a gentle hint appears by itself; null = only on request.
  final Duration? autoHintAfter;
}

/// Adaptive difficulty for photo Find the Difference.
///
/// Skill is a number from 0 to 1, rebuilt by replaying the saved rounds in
/// order. After each round it moves by how the round went compared with what
/// was expected for that picture (an Elo-style update): quick finds, few
/// mistakes, no hints and a finished picture move it up; slow finds, many
/// mistakes, hints or giving up move it down. Steps are small and a tired
/// round never lowers it, so one bad day does not undo progress.
///
/// Engagement tracking only — not a medical or cognitive assessment.
abstract final class SpotSkill {
  static const double start = 0.25;

  /// The caregiver/clinician level is a ceiling the skill never exceeds.
  static double capFor(DifficultyLevel level) => switch (level) {
        DifficultyLevel.beginner => 0.4,
        DifficultyLevel.intermediate => 0.7,
        DifficultyLevel.advanced => 1.0,
      };

  /// Seconds a find is expected to take on a picture of this difficulty.
  static double expectedFindSeconds(double puzzleDifficulty) => 8 + 22 * puzzleDifficulty;

  /// How well a round went, 0–1.
  static double performance(SpotRoundResult r) {
    if (r.toFind <= 0) return 0;
    final completion = min(1.0, r.found / r.toFind);
    final taps = r.found + r.mistakes;
    final accuracy = taps == 0 ? 0.0 : r.found / taps;
    final median = r.medianFindSeconds;
    final expected = expectedFindSeconds(r.puzzleDifficulty);
    // Finding in half the expected time scores 1; twice the expected time scores 0.
    final speed = median == null ? 0.0 : ((2 * expected - median) / (1.5 * expected)).clamp(0.0, 1.0);
    final hintPenalty = min(0.36, 0.12 * r.hints);
    // Accuracy and speed only count for the part of the picture actually
    // done, so one lucky tap before giving up cannot look like a good round.
    return (completion * (0.35 + 0.30 * accuracy + 0.35 * speed) - hintPenalty).clamp(0.0, 1.0);
  }

  /// Expected performance at this skill on this picture. At equal skill and
  /// difficulty about 0.68 is expected: a comfortable but real challenge.
  static double expected(double skill, double puzzleDifficulty) =>
      1 / (1 + exp(-5 * (skill - puzzleDifficulty + 0.15)));

  static double update(double skill, SpotRoundResult r, {bool tired = false}) {
    final p = performance(r);
    final e = expected(skill, r.puzzleDifficulty);
    var step = 0.3 * (p - e);
    if (tired && step < 0) step = 0; // Never penalise stopping because of tiredness.
    step = step.clamp(-0.08, 0.10);
    return (skill + step).clamp(0.0, 1.0);
  }

  /// Current skill from saved sessions (any order).
  static double fromHistory(Iterable<GameSession> sessions) {
    final rounds = sessions.where((s) => s.gameId == GameIds.findDifference).toList()
      ..sort((a, b) => a.completedAt.compareTo(b.completedAt));
    var skill = start;
    for (final s in rounds) {
      final r = SpotRoundResult.fromDetails(s.details);
      if (r != null) skill = update(skill, r, tired: s.tirednessReported);
    }
    return skill;
  }

  /// Puzzle ids from the most recent rounds, newest first.
  static List<String> recentPuzzles(Iterable<GameSession> sessions) {
    final rounds = sessions.where((s) => s.gameId == GameIds.findDifference).toList()
      ..sort((a, b) => b.completedAt.compareTo(a.completedAt));
    return [
      for (final s in rounds)
        if (SpotRoundResult.fromDetails(s.details) case final r?) r.puzzleId,
    ];
  }

  static int levelFor(double skill) => 1 + (skill.clamp(0.0, 1.0) * 9).round();

  /// Picks the picture just above the current skill, skipping recent ones.
  static PhotoPuzzle choose(
    List<PhotoPuzzle> puzzles, {
    required double skill,
    required List<String> recent,
    Random? random,
  }) {
    assert(puzzles.isNotEmpty);
    final avoid = recent.take(min(4, puzzles.length - 1)).toSet();
    final pool = puzzles.where((p) => !avoid.contains(p.id)).toList();
    final target = skill + 0.05;
    pool.sort((a, b) => (a.difficulty - target).abs().compareTo((b.difficulty - target).abs()));
    // Small variety among near-equal choices so the same picture is not always next.
    final close =
        pool.where((p) => (p.difficulty - target).abs() <= (pool.first.difficulty - target).abs() + 0.03).toList();
    return close[(random ?? Random()).nextInt(close.length)];
  }

  static SpotRoundSettings settingsFor(double skill, PhotoPuzzle puzzle) {
    final n = puzzle.differences.length;
    final s = skill.clamp(0.0, 1.0);
    return SpotRoundSettings(
      level: levelFor(s),
      toFind: (3 + s * (n - 2)).round().clamp(min(3, n), n),
      tolerance: 1.7 - 0.6 * s,
      autoHintAfter: s < 0.35
          ? const Duration(seconds: 20)
          : s < 0.7
              ? const Duration(seconds: 40)
              : null,
    );
  }
}
