import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/features/cognitive_games/data/game_repository.dart';
import 'package:dementia_care/features/cognitive_games/find_difference/find_difference_game.dart';
import 'package:dementia_care/features/cognitive_games/find_difference/photo_puzzle.dart';
import 'package:dementia_care/features/cognitive_games/find_difference/spot_skill.dart';
import 'package:dementia_care/features/cognitive_games/presentation/game_shell.dart';
import 'package:dementia_care/l10n/l10n.dart';
import 'package:dementia_care/shared/models/models.dart';

/// Find the Difference with real photographs, adapted to the player.
///
/// Picks the picture and the round settings from the player's past rounds
/// (see [SpotSkill]). Falls back to the built-in picture grid when no photo
/// pack is bundled (fresh checkout, tests).
class AdaptiveFindDifference extends StatefulWidget {
  const AdaptiveFindDifference({
    super.key,
    required this.controller,
    required this.difficulty,
    this.random,
  });

  final GameRoundController controller;

  /// The level chosen in the games hub (already capped by the clinician):
  /// a ceiling for the adaptive skill.
  final DifficultyLevel difficulty;
  final Random? random;

  @override
  State<AdaptiveFindDifference> createState() => _AdaptiveFindDifferenceState();
}

class _AdaptiveFindDifferenceState extends State<AdaptiveFindDifference> {
  late final Future<_RoundPlan?> _plan = _makePlan();

  Future<_RoundPlan?> _makePlan() async {
    final loader = context.read<PuzzlePackLoader?>();
    final repository = context.read<GameRepository?>();
    final patientId = context.read<SessionController>().activePatientId;
    if (loader == null) return null;
    final puzzles = await loader.load();
    if (puzzles.isEmpty) return null;

    var history = const <GameSession>[];
    if (repository != null && patientId != null) {
      try {
        history = await repository.watchSessions(patientId).first.timeout(const Duration(seconds: 5));
      } catch (_) {
        // Offline with an empty cache: start from the default skill.
      }
    }
    final learned = SpotSkill.fromHistory(history);
    final skill = min(learned, SpotSkill.capFor(widget.difficulty));
    final puzzle = SpotSkill.choose(
      puzzles,
      skill: skill,
      recent: SpotSkill.recentPuzzles(history),
      random: widget.random,
    );
    return _RoundPlan(puzzle: puzzle, skill: skill, settings: SpotSkill.settingsFor(skill, puzzle));
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_RoundPlan?>(
      future: _plan,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(),
                const SizedBox(height: AppSpacing.sm),
                Text(context.l10n.photoGettingReady),
              ],
            ),
          );
        }
        final plan = snap.data;
        if (plan == null) {
          return FindDifferenceGame(
              controller: widget.controller, difficulty: widget.difficulty, random: widget.random);
        }
        return PhotoDifferenceRound(
          controller: widget.controller,
          puzzle: plan.puzzle,
          skill: plan.skill,
          settings: plan.settings,
        );
      },
    );
  }
}

class _RoundPlan {
  const _RoundPlan({required this.puzzle, required this.skill, required this.settings});

  final PhotoPuzzle puzzle;
  final double skill;
  final SpotRoundSettings settings;
}

/// One photo round. Public for tests.
class PhotoDifferenceRound extends StatefulWidget {
  const PhotoDifferenceRound({
    super.key,
    required this.controller,
    required this.puzzle,
    required this.skill,
    required this.settings,
    this.clock,
  });

  final GameRoundController controller;
  final PhotoPuzzle puzzle;
  final double skill;
  final SpotRoundSettings settings;

  /// Elapsed time source for tests.
  final Duration Function()? clock;

  @override
  State<PhotoDifferenceRound> createState() => _PhotoDifferenceRoundState();
}

class _PhotoDifferenceRoundState extends State<PhotoDifferenceRound> with SingleTickerProviderStateMixin {
  final Stopwatch _stopwatch = Stopwatch();
  final Set<int> _found = {};
  final List<double> _findSeconds = [];
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))
    ..repeat(reverse: true);
  Timer? _hintTimer;
  Timer? _wrongTimer;
  double _lastFindAt = 0;
  int _mistakes = 0;
  int _hints = 0;
  int? _hintIndex;
  Offset? _wrongAt;
  String? _message;
  bool _done = false;

  PhotoPuzzle get _puzzle => widget.puzzle;
  double get _elapsed => (widget.clock?.call() ?? _stopwatch.elapsed).inMilliseconds / 1000;

  @override
  void initState() {
    super.initState();
    _stopwatch.start();
    _armAutoHint();
    _report();
  }

  @override
  void dispose() {
    _hintTimer?.cancel();
    _wrongTimer?.cancel();
    _pulse.dispose();
    super.dispose();
  }

  void _armAutoHint() {
    _hintTimer?.cancel();
    final after = widget.settings.autoHintAfter;
    if (after != null && !_done) _hintTimer = Timer(after, _showHint);
  }

  /// Keeps the shell's saved details current, so stopping early still records the round.
  void _report() {
    widget.controller.setDetails(SpotRoundResult(
      puzzleId: _puzzle.id,
      puzzleDifficulty: _puzzle.difficulty,
      toFind: widget.settings.toFind,
      found: _found.length,
      mistakes: _mistakes,
      hints: _hints,
      findSeconds: _findSeconds,
      totalSeconds: _elapsed,
      skillBefore: widget.skill,
    ).toDetails());
  }

  void _showHint() {
    if (_done || !mounted) return;
    // The easiest difference not yet found.
    int? pick;
    for (var i = 0; i < _puzzle.differences.length; i++) {
      if (_found.contains(i)) continue;
      if (pick == null || _puzzle.differences[i].hardness < _puzzle.differences[pick].hardness) pick = i;
    }
    if (pick == null || pick == _hintIndex) return;
    setState(() {
      _hintIndex = pick;
      _hints++;
      _message = context.l10n.photoHintShown;
    });
    _report();
  }

  void _onTap(double x, double y) {
    if (_done) return;
    final hit = _puzzle.hitTest(x, y, _found, widget.settings.tolerance);
    if (hit == null) {
      widget.controller.recordIncorrect();
      _wrongTimer?.cancel();
      setState(() {
        _mistakes++;
        _wrongAt = Offset(x, y);
        _message = context.l10n.differenceSame;
      });
      _wrongTimer = Timer(const Duration(milliseconds: 1200), () {
        if (mounted) setState(() => _wrongAt = null);
      });
      _report();
      return;
    }
    final now = _elapsed;
    _findSeconds.add(now - _lastFindAt);
    _lastFindAt = now;
    widget.controller.recordCorrect();
    final remaining = widget.settings.toFind - (_found.length + 1);
    setState(() {
      _found.add(hit);
      if (_hintIndex == hit) _hintIndex = null;
      _wrongAt = null;
      _done = remaining <= 0;
      _message = _done ? context.l10n.differenceAllFound : context.l10n.differenceMoreToFind(remaining);
    });
    _report();
    if (_done) {
      _hintTimer?.cancel();
      widget.controller.complete();
    } else {
      _armAutoHint();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final textTheme = Theme.of(context).textTheme;
    final first = _Picture(
      label: l.differencePicture1,
      asset: _puzzle.originalAsset,
      puzzle: _puzzle,
      found: _found,
      hintIndex: _hintIndex,
      wrongAt: _wrongAt,
      pulse: _pulse,
      onTap: _onTap,
    );
    final second = _Picture(
      label: l.differencePicture2,
      asset: _puzzle.changedAsset,
      puzzle: _puzzle,
      found: _found,
      hintIndex: _hintIndex,
      wrongAt: _wrongAt,
      pulse: _pulse,
      onTap: _onTap,
    );
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        Text(
          l.differenceCount(min(_found.length, widget.settings.toFind), widget.settings.toFind),
          style: textTheme.titleLarge,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 4),
        Text(
          _message ?? l.differenceStart,
          style: textTheme.bodyLarge,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 4),
        Text(
          l.photoLevel(widget.settings.level),
          style: textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.sm),
        LayoutBuilder(
          builder: (context, constraints) => constraints.maxWidth >= 720
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: first),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(child: second),
                  ],
                )
              : Column(children: [first, const SizedBox(height: AppSpacing.md), second]),
        ),
        const SizedBox(height: AppSpacing.md),
        Center(
          child: OutlinedButton.icon(
            onPressed: _done ? null : _showHint,
            icon: const Icon(Icons.lightbulb_outline_rounded),
            label: Text(l.photoShowHint),
          ),
        ),
      ],
    );
  }
}

class _Picture extends StatelessWidget {
  const _Picture({
    required this.label,
    required this.asset,
    required this.puzzle,
    required this.found,
    required this.hintIndex,
    required this.wrongAt,
    required this.pulse,
    required this.onTap,
  });

  final String label;
  final String asset;
  final PhotoPuzzle puzzle;
  final Set<int> found;
  final int? hintIndex;
  final Offset? wrongAt;
  final Animation<double> pulse;
  final void Function(double x, double y) onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: AspectRatio(
            aspectRatio: puzzle.aspectRatio,
            child: LayoutBuilder(
              builder: (context, size) {
                final w = size.maxWidth, h = size.maxHeight;
                Widget ring(PuzzleDifference d, Color color, {double scale = 1, bool outlined = false}) {
                  final r = max(d.r, 0.045) * w * scale;
                  return Positioned(
                    left: d.x * w - r,
                    top: d.y * h - r,
                    width: r * 2,
                    height: r * 2,
                    child: IgnorePointer(
                      child: outlined
                          // Dark–bright–dark rings with a clear centre: visible on
                          // bright or busy photos without hiding what is inside.
                          ? DecoratedBox(
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.fromBorderSide(BorderSide(color: Colors.black87, width: 2)),
                              ),
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(color: color, width: 5),
                                ),
                                child: const DecoratedBox(
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.fromBorderSide(BorderSide(color: Colors.black87, width: 2)),
                                  ),
                                ),
                              ),
                            )
                          : DecoratedBox(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(color: color, width: 4),
                              ),
                            ),
                    ),
                  );
                }

                return Semantics(
                  label: context.l10n.photoPictureSemantics(label),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (t) => onTap(t.localPosition.dx / w, t.localPosition.dy / h),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.asset(
                          asset,
                          fit: BoxFit.fill,
                          errorBuilder: (_, __, ___) => const ColoredBox(color: AppColors.primarySoft),
                        ),
                        for (final i in found) ...[
                          ring(puzzle.differences[i], AppColors.calmSuccess),
                          Positioned(
                            left: puzzle.differences[i].x * w - 14,
                            top: puzzle.differences[i].y * h - 14,
                            child: const IgnorePointer(
                              child: CircleAvatar(
                                radius: 14,
                                backgroundColor: AppColors.calmSuccess,
                                child: Icon(Icons.check_rounded, size: 18, color: Colors.white),
                              ),
                            ),
                          ),
                        ],
                        if (hintIndex != null)
                          // A wider glowing area around the easiest difference left,
                          // so the hint guides without giving the exact spot.
                          FadeTransition(
                            opacity: Tween(begin: 0.6, end: 1.0).animate(pulse),
                            child: Stack(children: [
                              ring(puzzle.differences[hintIndex!], _hintGlow, scale: 2.2, outlined: true)
                            ]),
                          ),
                        if (wrongAt != null)
                          Positioned(
                            left: wrongAt!.dx * w - 18,
                            top: wrongAt!.dy * h - 18,
                            child: const IgnorePointer(
                              child: Icon(Icons.radio_button_unchecked_rounded, size: 36, color: Colors.white70),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

/// Bright amber: visible on both light and dark photos.
const Color _hintGlow = Color(0xFFFFE082);
