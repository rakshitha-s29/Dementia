import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/services/offline_write.dart';
import 'package:dementia_care/core/services/patient_speech.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/features/cognitive_games/data/game_repository.dart';
import 'package:dementia_care/features/cognitive_games/domain/game_catalog.dart';
import 'package:dementia_care/features/cognitive_games/presentation/game_text.dart';
import 'package:dementia_care/shared/models/models.dart';
import 'package:dementia_care/shared/widgets/non_diagnostic_notice.dart';
import 'package:dementia_care/l10n/l10n.dart';

/// What a game reports back to the shell. Games never see time or scores.
abstract class GameRoundController {
  void recordCorrect();
  void recordIncorrect();
  void complete();

  /// Optional round data saved with the session (e.g. picture and response
  /// times for adaptive games). Call before [complete]; the latest wins.
  void setDetails(Map<String, Object?> details);
}

typedef GameRoundBuilder = Widget Function(
  BuildContext context,
  GameRoundController controller,
  int round,
);

/// Shared frame for all cognitive games: instructions (spoken on request),
/// Take a Break / I'm Tired, hidden timing (no countdowns), scoring, saving
/// the session, daily-limit enforcement, and a gentle completion view.
class GameShell extends StatefulWidget {
  const GameShell({
    super.key,
    required this.game,
    required this.difficulty,
    required this.builder,
    this.clock,
  });

  final GameInfo game;
  final DifficultyLevel difficulty;
  final GameRoundBuilder builder;

  /// Optional clock override for tests.
  final DateTime Function()? clock;

  @override
  State<GameShell> createState() => _GameShellState();
}

enum _ShellView { playing, finished, limitReached }

class _GameShellState extends State<GameShell> implements GameRoundController {
  final Stopwatch _stopwatch = Stopwatch();
  int _round = 0;
  int _correct = 0;
  int _incorrect = 0;
  _ShellView _view = _ShellView.playing;
  bool _saving = false;
  bool? _savedToCloud;

  int? _playedTodayAtStart;
  int _savedThisVisit = 0;

  DateTime _now() => (widget.clock ?? DateTime.now)();

  int get _dailyLimit => context.read<SessionController>().activePatient?.dailyActivityLimit ?? 5;

  bool get _canPlayAgain {
    final played = _playedTodayAtStart;
    return played == null || played + _savedThisVisit < _dailyLimit;
  }

  @override
  void initState() {
    super.initState();
    _stopwatch.start();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadTodayCount());
  }

  Future<void> _loadTodayCount() async {
    final repository = context.read<GameRepository?>();
    final patientId = context.read<SessionController>().activePatientId;
    if (repository == null || patientId == null) return;
    try {
      final sessions = await repository.watchSessions(patientId).first.timeout(const Duration(seconds: 5));
      if (!mounted) return;
      final played = sessionsPlayedOn(sessions, _now());
      setState(() {
        _playedTodayAtStart = played;
        // Guard deep links: only block before the patient has started playing.
        if (played >= _dailyLimit && _correct + _incorrect == 0) {
          _view = _ShellView.limitReached;
          _stopwatch.stop();
        }
      });
    } catch (error) {
      debugPrint('Could not load today\'s game count: $error');
    }
  }

  @override
  void dispose() {
    _stopwatch.stop();
    super.dispose();
  }

  // ------------------------------------------------- GameRoundController

  @override
  void recordCorrect() => setState(() => _correct++);

  @override
  void recordIncorrect() => setState(() => _incorrect++);

  Map<String, Object?>? _details;

  @override
  void setDetails(Map<String, Object?> details) => _details = details;

  @override
  void complete() {
    if (_view != _ShellView.playing) return;
    _stopwatch.stop();
    setState(() => _view = _ShellView.finished);
    _save(stoppedEarly: false, tired: false);
    context.speakAloud(context.l10n.gameFinishedSpeech(context.l10n.gameTitle(widget.game.id)), announceWhenOff: false);
  }

  // ----------------------------------------------------------- saving

  Future<void> _save({required bool stoppedEarly, required bool tired}) async {
    final attempts = _correct + _incorrect;
    if (attempts == 0) return; // Nothing played: don't count toward the limit.
    final repository = context.read<GameRepository?>();
    final patientId = context.read<SessionController>().activePatientId;
    if (repository == null || patientId == null) {
      if (mounted) setState(() => _savedToCloud = false);
      return;
    }

    final now = _now();
    final accuracy = _correct / attempts;
    final sessionId = '${patientId}_${widget.game.id}_${now.microsecondsSinceEpoch}';
    final session = GameSession(
      sessionId: sessionId,
      patientId: patientId,
      gameId: widget.game.id,
      difficulty: widget.difficulty,
      score: (accuracy * 100).round(),
      accuracy: double.parse(accuracy.toStringAsFixed(3)),
      attempts: attempts,
      completionTimeSeconds: _stopwatch.elapsed.inSeconds,
      stoppedEarly: stoppedEarly,
      tirednessReported: tired,
      completedAt: now,
      updatedAt: now,
      idempotencyKey: sessionId,
      details: _details == null ? null : Map<String, dynamic>.from(_details!),
    );

    if (mounted) setState(() => _saving = true);
    try {
      await confirmOrQueue(repository.saveSession(session));
      _savedThisVisit++;
      if (mounted) setState(() => _savedToCloud = true);
    } catch (error) {
      debugPrint('Game session save failed: $error');
      if (mounted) setState(() => _savedToCloud = false);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  // ------------------------------------------------------ breaks / stop

  void _speakInstructions() => context.speakAloud(context.l10n.gameInstructions(widget.game.id));

  Future<void> _stop({required bool tired}) async {
    _stopwatch.stop();
    await _save(stoppedEarly: true, tired: tired);
    if (!mounted) return;
    if (tired) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(context.l10n.gameRestWell)),
      );
    }
    _leave();
  }

  void _leave() {
    final router = GoRouter.maybeOf(context);
    if (router != null && router.canPop()) {
      router.pop();
    } else {
      // pop() (not maybePop) so the in-game PopScope guard doesn't block it.
      final navigator = Navigator.of(context);
      if (navigator.canPop()) navigator.pop();
    }
  }

  Future<void> _takeBreak() async {
    _stopwatch.stop();
    final choice = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.l10n.gameBreakTitle),
        content: Text(context.l10n.gameBreakBody),
        actionsAlignment: MainAxisAlignment.center,
        actionsOverflowDirection: VerticalDirection.down,
        actions: [
          FilledButton.icon(
            icon: const Icon(Icons.play_arrow_rounded),
            label: Text(context.l10n.gameKeepPlaying),
            onPressed: () => Navigator.of(dialogContext).pop('continue'),
          ),
          OutlinedButton.icon(
            icon: const Icon(Icons.bedtime_rounded),
            label: Text(context.l10n.gameFeelTired),
            onPressed: () => Navigator.of(dialogContext).pop('tired'),
          ),
          OutlinedButton.icon(
            icon: const Icon(Icons.stop_rounded),
            label: Text(context.l10n.gameStopForNow),
            onPressed: () => Navigator.of(dialogContext).pop('stop'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    switch (choice) {
      case 'tired':
        await _stop(tired: true);
      case 'stop':
        await _stop(tired: false);
      default:
        if (_view == _ShellView.playing) _stopwatch.start();
    }
  }

  void _playAgain() {
    setState(() {
      _round++;
      _correct = 0;
      _incorrect = 0;
      _details = null;
      _savedToCloud = null;
      _view = _ShellView.playing;
    });
    _stopwatch
      ..reset()
      ..start();
  }

  // ------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final playing = _view == _ShellView.playing;
    return PopScope(
      canPop: !playing,
      onPopInvokedWithResult: (didPop, _) {
        // Leaving mid-game counts as stopping early (saved if anything was played).
        if (!didPop) _stop(tired: false);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(context.l10n.gameTitle(widget.game.id)),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.sm),
              child: Chip(label: Text(context.l10n.level(widget.difficulty))),
            ),
          ],
        ),
        body: SafeArea(
          child: switch (_view) {
            _ShellView.playing => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, 0),
                    child: Text(
                      context.l10n.gameShort(widget.game.id),
                      style: Theme.of(context).textTheme.titleMedium,
                      textAlign: TextAlign.center,
                    ),
                  ),
                  Expanded(
                    child: KeyedSubtree(
                      key: ValueKey(_round),
                      child: widget.builder(context, this, _round),
                    ),
                  ),
                  _BottomBar(onListen: _speakInstructions, onBreak: _takeBreak),
                ],
              ),
            _ShellView.finished => _FinishedView(
                game: widget.game,
                correct: _correct,
                attempts: _correct + _incorrect,
                elapsed: _stopwatch.elapsed,
                saving: _saving,
                savedToCloud: _savedToCloud,
                canPlayAgain: _canPlayAgain,
                onPlayAgain: _playAgain,
                onDone: _leave,
              ),
            _ShellView.limitReached => _LimitReachedView(onDone: _leave),
          },
        ),
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.onListen, required this.onBreak});

  final VoidCallback onListen;
  final VoidCallback onBreak;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              icon: const Icon(Icons.volume_up_rounded),
              label: Text(context.l10n.gameHowToPlay),
              onPressed: onListen,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: OutlinedButton.icon(
              icon: const Icon(Icons.pause_circle_rounded),
              label: Text(context.l10n.gameTakeBreak),
              onPressed: onBreak,
            ),
          ),
        ],
      ),
    );
  }
}

class _FinishedView extends StatelessWidget {
  const _FinishedView({
    required this.game,
    required this.correct,
    required this.attempts,
    required this.elapsed,
    required this.saving,
    required this.savedToCloud,
    required this.canPlayAgain,
    required this.onPlayAgain,
    required this.onDone,
  });

  final GameInfo game;
  final int correct;
  final int attempts;
  final Duration elapsed;
  final bool saving;
  final bool? savedToCloud;
  final bool canPlayAgain;
  final VoidCallback onPlayAgain;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final minutes = elapsed.inMinutes;
    final l = context.l10n;

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        const CircleAvatar(
          radius: 48,
          backgroundColor: AppColors.calmSuccessSoft,
          child: Icon(Icons.celebration_rounded, size: 52, color: AppColors.calmSuccess),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(l.gameWellDone, style: textTheme.headlineMedium, textAlign: TextAlign.center),
        const SizedBox(height: AppSpacing.xs),
        Text(l.gameYouFinished(l.gameTitle(game.id)), style: textTheme.titleLarge, textAlign: TextAlign.center),
        const SizedBox(height: AppSpacing.md),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              children: [
                Text(l.gamesGoodChoices(correct, attempts), style: textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(minutes < 1 ? l.gamePlayedLessThanMinute : l.gamePlayedMinutes(minutes),
                    style: textTheme.bodyLarge),
                if (saving)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xs),
                    child: Text(l.saving),
                  )
                else if (savedToCloud == false)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xs),
                    child: Text(
                      l.gameNotSaved,
                      style: textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        NonDiagnosticNotice(
          message: l.gameNotMedical,
        ),
        const SizedBox(height: AppSpacing.lg),
        if (canPlayAgain) ...[
          ElevatedButton.icon(
            icon: const Icon(Icons.replay_rounded),
            label: Text(l.gamePlayAgain),
            onPressed: onPlayAgain,
          ),
          const SizedBox(height: AppSpacing.sm),
        ] else ...[
          Text(
            l.gameAllForToday,
            style: textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        OutlinedButton.icon(
          icon: const Icon(Icons.grid_view_rounded),
          label: Text(context.l10n.gameBackToGames),
          onPressed: onDone,
        ),
      ],
    );
  }
}

class _LimitReachedView extends StatelessWidget {
  const _LimitReachedView({required this.onDone});

  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        const Icon(Icons.self_improvement_rounded, size: 72, color: AppColors.primary),
        const SizedBox(height: AppSpacing.md),
        Text(context.l10n.gameTimeToRest, style: textTheme.headlineMedium, textAlign: TextAlign.center),
        const SizedBox(height: AppSpacing.xs),
        Text(
          context.l10n.gamePlayedAllToday,
          style: textTheme.bodyLarge,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.lg),
        OutlinedButton.icon(
          icon: const Icon(Icons.grid_view_rounded),
          label: Text(context.l10n.gameBackToGames),
          onPressed: onDone,
        ),
      ],
    );
  }
}
