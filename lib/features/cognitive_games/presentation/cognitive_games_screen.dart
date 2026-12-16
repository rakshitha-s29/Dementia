import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/constants/app_routes.dart';
import 'package:dementia_care/core/services/patient_speech.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/features/ai_personalization/data/recommendation_service.dart';
import 'package:dementia_care/features/ai_personalization/domain/recommendation.dart';
import 'package:dementia_care/features/cognitive_games/data/game_repository.dart';
import 'package:dementia_care/features/cognitive_games/domain/game_catalog.dart';
import 'package:dementia_care/features/cognitive_games/presentation/game_text.dart';
import 'package:dementia_care/shared/models/models.dart';
import 'package:dementia_care/shared/widgets/non_diagnostic_notice.dart';
import 'package:dementia_care/l10n/l10n.dart';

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

  // Personalized suggestion, refreshed whenever the session history changes.
  Future<Recommendation>? _suggestion;
  int? _suggestionForSessions;

  DateTime _now() => (widget.clock ?? DateTime.now)();

  void _refreshSuggestion(PatientProfile? patient, List<GameSession> sessions) {
    final service = context.read<RecommendationService?>();
    if (service == null || patient == null || _suggestionForSessions == sessions.length) return;
    _suggestionForSessions = sessions.length;
    // Patients can't read caregiver feedback, so it's omitted on this phone.
    _suggestion = service.recommend(
      patient: patient,
      sessions: sessions,
      now: _now(),
      languageCode: context.read<SessionController>().languageCode,
    );
  }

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
    final l = context.l10n;
    final games = GameCatalog.games.map((g) => l.gameTitle(g.id)).join(', ');
    final allowance = remaining > 0 ? l.gamesCanPlayMore(remaining) : l.gamesAllPlayed;
    context.speakAloud(l.gamesSpeech(games, allowance));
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
            title: Text(context.l10n.gamesTitle),
            actions: [
              IconButton(
                tooltip: context.l10n.readScreenAloud,
                icon: const Icon(Icons.volume_up_rounded, size: 28),
                onPressed: () => _speakIntro(remaining),
              ),
            ],
          ),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                NonDiagnosticNotice(
                  message: context.l10n.gamesNotMedical,
                ),
                const SizedBox(height: AppSpacing.md),
                _AllowanceCard(played: playedToday, limit: limit),
                if (!limitReached && snapshot.hasData) ...[
                  const SizedBox(height: AppSpacing.md),
                  Builder(builder: (context) {
                    _refreshSuggestion(patient, sessions);
                    return _SuggestionCard(
                      suggestion: _suggestion,
                      allowed: allowed,
                      onPlay: (gameId, level) => context.push(AppRoutes.gamePlayPath(gameId, level)),
                    );
                  }),
                ],
                const SizedBox(height: AppSpacing.md),
                if (allowed.length > 1) ...[
                  Text(context.l10n.gamesChooseLevel, style: textTheme.titleLarge),
                  const SizedBox(height: AppSpacing.xs),
                  SegmentedButton<DifficultyLevel>(
                    showSelectedIcon: false,
                    segments: [
                      for (final lv in allowed) ButtonSegment(value: lv, label: Text(context.l10n.level(lv))),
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
                  Text(context.l10n.gamesRecent, style: textTheme.titleLarge),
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
            done ? context.l10n.gamesAllDoneToday : context.l10n.gamesTodayCount(played.clamp(0, limit), limit),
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
            Text(context.l10n.gamesRestTomorrow, style: textTheme.bodyLarge),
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
                      Text(context.l10n.gameTitle(game.id), style: textTheme.titleLarge),
                      Text(context.l10n.gameShort(game.id), style: textTheme.bodyLarge),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            ElevatedButton.icon(
              icon: const Icon(Icons.play_arrow_rounded),
              label: Text(context.l10n.gamesPlayGame(context.l10n.gameTitle(game.id))),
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
    final when = DateFormat('d MMM, h:mm a', context.localeTag).format(session.completedAt);
    final status = session.tirednessReported
        ? context.l10n.gamesStoppedTired
        : session.stoppedEarly
            ? context.l10n.gamesStoppedEarly
            : context.l10n.gamesGoodChoices((session.accuracy * session.attempts).round(), session.attempts);
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: ListTile(
        leading: Icon(game?.icon ?? Icons.extension_rounded, size: 30, color: AppColors.primary),
        title: Text(context.l10n.gameTitle(session.gameId), style: textTheme.titleMedium),
        subtitle: Text('${context.l10n.level(session.difficulty)} · $when\n$status'),
        isThreeLine: true,
      ),
    );
  }
}

class _SuggestionCard extends StatelessWidget {
  const _SuggestionCard({required this.suggestion, required this.allowed, required this.onPlay});

  final Future<Recommendation>? suggestion;
  final List<DifficultyLevel> allowed;
  final void Function(String gameId, DifficultyLevel level) onPlay;

  @override
  Widget build(BuildContext context) {
    if (suggestion == null) return const SizedBox.shrink();
    final textTheme = Theme.of(context).textTheme;
    return FutureBuilder<Recommendation>(
      future: suggestion,
      builder: (context, snap) {
        final r = snap.data;
        if (r == null) {
          return snap.hasError ? const SizedBox.shrink() : const LinearProgressIndicator();
        }
        final game = GameCatalog.byId(r.gameId);
        // Never offer more than the clinician allows, even if a stale suggestion says so.
        final level = r.difficulty.index <= allowed.last.index ? r.difficulty : allowed.last;
        return Card(
          color: r.recommendBreak ? AppColors.calmSuccessSoft : AppColors.secondarySoft,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(
                      r.recommendBreak ? Icons.self_improvement_rounded : Icons.auto_awesome_rounded,
                      color: AppColors.secondary,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Text(
                        r.recommendBreak ? context.l10n.gamesTimeForRest : context.l10n.gamesSuggested,
                        style: textTheme.titleLarge,
                      ),
                    ),
                    IconButton(
                      tooltip: context.l10n.gamesReadSuggestion,
                      icon: const Icon(Icons.volume_up_rounded),
                      onPressed: () => context.speakAloud(r.reason),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(r.reason, style: textTheme.bodyLarge),
                if (!r.recommendBreak && game != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  ElevatedButton.icon(
                    icon: Icon(game.icon),
                    label: Text(
                        context.l10n.gamesPlayGameLevel(context.l10n.gameTitle(game.id), context.l10n.level(level))),
                    onPressed: () => onPlay(r.gameId, level),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
