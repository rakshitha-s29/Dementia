import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/constants/app_routes.dart';
import 'package:dementia_care/core/services/patient_speech.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/features/cognitive_games/data/game_repository.dart';
import 'package:dementia_care/features/cognitive_games/domain/game_catalog.dart';
import 'package:dementia_care/shared/models/models.dart';
import 'package:dementia_care/shared/widgets/non_diagnostic_notice.dart';

/// Games hub: choose a game and level, see today's allowance and recent play.
class CognitiveGamesScreen extends StatefulWidget {
  const CognitiveGamesScreen({super.key, this.clock});

  /// Optional clock override for tests.
  final DateTime Function()? clock;

  @override
  State<CognitiveGamesScreen> createState() => _CognitiveGamesScreenState();
}

class _CognitiveGamesScreenState extends State<CognitiveGamesScreen> {
  GameRepository? _repository;
  String? _patientId;
  Stream<List<GameSession>>? _stream;
  DifficultyLevel? _chosenLevel;

  DateTime _now() => (widget.clock ?? DateTime.now)();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final repository = context.watch<GameRepository?>();
    final patientId = context.watch<SessionController>().activePatientId;
    if (repository != _repository || patientId != _patientId) {
      _repository = repository;
      _patientId = patientId;
      _stream = (repository != null && patientId != null) ? repository.watchSessions(patientId) : null;
    }
  }

  void _speakIntro(int remaining) {
    final games = GameCatalog.games.map((g) => g.title).join(', ');
    final allowance = remaining > 0
        ? 'You can play $remaining more ${remaining == 1 ? 'game' : 'games'} today.'
        : 'You have played all of today\'s games. Time to rest.';
    context.speakAloud(
      'Games. Choose Easy, Medium or Harder, then tap Play on a game. The games are $games. '
      '$allowance These games are for fun, not a medical test.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final patient = session.activePatient;
    final allowed = DifficultyLabels.allowedUpTo(patient?.maxAllowedDifficulty);
    final level = (_chosenLevel != null && allowed.contains(_chosenLevel)) ? _chosenLevel! : allowed.first;
    final limit = patient?.dailyActivityLimit ?? 5;
    final textTheme = Theme.of(context).textTheme;

    return StreamBuilder<List<GameSession>>(
      stream: _stream,
      builder: (context, snapshot) {
        final sessions = snapshot.data ?? const <GameSession>[];
        final playedToday = sessionsPlayedOn(sessions, _now());
        final remaining = (limit - playedToday).clamp(0, limit);
        final limitReached = remaining == 0;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Cognitive Games'),
            actions: [
              IconButton(
                tooltip: 'Read screen aloud',
                icon: const Icon(Icons.volume_up_rounded, size: 28),
                onPressed: () => _speakIntro(remaining),
              ),
            ],
          ),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                const NonDiagnosticNotice(
                  message: 'These games are for enjoyment and gentle practice. They are not a medical test.',
                ),
                const SizedBox(height: AppSpacing.md),
                _AllowanceCard(played: playedToday, limit: limit),
                const SizedBox(height: AppSpacing.md),
                if (allowed.length > 1) ...[
                  Text('Choose a Level', style: textTheme.titleLarge),
                  const SizedBox(height: AppSpacing.xs),
                  SegmentedButton<DifficultyLevel>(
                    showSelectedIcon: false,
                    segments: [
                      for (final l in allowed) ButtonSegment(value: l, label: Text(l.label)),
                    ],
                    selected: {level},
                    onSelectionChanged: (s) => setState(() => _chosenLevel = s.first),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                for (final game in GameCatalog.games)
                  if (patient == null ||
                      patient.preferredActivities.isEmpty ||
                      patient.preferredActivities.contains(game.id))
                  _GameCard(
                    game: game,
                    enabled: !limitReached,
                    onPlay: () => context.push(AppRoutes.gamePlayPath(game.id, level)),
                  ),
                if (sessions.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.md),
                  Text('Recent Games', style: textTheme.titleLarge),
                  const SizedBox(height: AppSpacing.xs),
                  for (final s in sessions.take(8)) _HistoryTile(session: s),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _AllowanceCard extends StatelessWidget {
  const _AllowanceCard({required this.played, required this.limit});

  final int played;
  final int limit;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final done = played >= limit;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: done ? AppColors.calmSuccessSoft : AppColors.primarySoft,
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            done ? 'All done for today' : 'Games today: ${played.clamp(0, limit)} of $limit',
            style: textTheme.titleLarge,
          ),
          const SizedBox(height: AppSpacing.xs),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: limit == 0 ? 1 : (played / limit).clamp(0, 1).toDouble(),
              minHeight: 12,
              backgroundColor: AppColors.surface,
              color: done ? AppColors.calmSuccess : AppColors.primary,
            ),
          ),
          if (done) ...[
            const SizedBox(height: AppSpacing.xs),
            Text('Lovely effort. Time to rest — you can play again tomorrow.', style: textTheme.bodyLarge),
          ],
        ],
      ),
    );
  }
}

class _GameCard extends StatelessWidget {
  const _GameCard({required this.game, required this.enabled, required this.onPlay});

  final GameInfo game;
  final bool enabled;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 30,
                  backgroundColor: AppColors.primarySoft,
                  child: Icon(game.icon, size: 32, color: AppColors.primary),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(game.title, style: textTheme.titleLarge),
                      Text(game.shortDescription, style: textTheme.bodyLarge),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            ElevatedButton.icon(
              icon: const Icon(Icons.play_arrow_rounded),
              label: Text('Play ${game.title}'),
              onPressed: enabled ? onPlay : null,
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({required this.session});

  final GameSession session;

  @override
  Widget build(BuildContext context) {
    final game = GameCatalog.byId(session.gameId);
    final textTheme = Theme.of(context).textTheme;
    final when = DateFormat('d MMM, h:mm a').format(session.completedAt);
    final status = session.tirednessReported
        ? 'Stopped — felt tired'
        : session.stoppedEarly
            ? 'Stopped early'
            : '${(session.accuracy * session.attempts).round()} good choices in ${session.attempts} tries';
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: ListTile(
        leading: Icon(game?.icon ?? Icons.extension_rounded, size: 30, color: AppColors.primary),
        title: Text(game?.title ?? session.gameId, style: textTheme.titleMedium),
        subtitle: Text('${session.difficulty.label} · $when\n$status'),
        isThreeLine: true,
      ),
    );
  }
}
