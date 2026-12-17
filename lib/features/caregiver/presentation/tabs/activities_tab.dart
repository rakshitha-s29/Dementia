import 'package:intl/intl.dart';
import 'package:dementia_care/features/health_data/presentation/caregiver_health_card.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/constants/firestore_collections.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/features/ai_personalization/data/recommendation_service.dart';
import 'package:dementia_care/features/ai_personalization/domain/recommendation.dart';
import 'package:dementia_care/features/caregiver/data/caregiver_repository.dart';
import 'package:dementia_care/shared/widgets/hub_ui.dart';
import 'package:dementia_care/features/cognitive_games/domain/game_catalog.dart';
import 'package:dementia_care/shared/models/models.dart';
import 'package:dementia_care/shared/widgets/text_controllers_scope.dart';
import 'package:dementia_care/shared/widgets/non_diagnostic_notice.dart';

const _moods = {
  'enjoyed': ('Enjoyed it', Icons.sentiment_very_satisfied_rounded),
  'calm': ('Calm', Icons.sentiment_satisfied_rounded),
  'frustrated': ('Frustrated', Icons.sentiment_dissatisfied_rounded),
  'tired': ('Tired', Icons.bedtime_rounded),
};

/// Daily game limit, assigned games, AI suggestions, and game history with feedback.
class ActivitiesTab extends StatelessWidget {
  const ActivitiesTab({super.key, required this.patient});

  final PatientProfile patient;

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<CaregiverRepository?>();
    if (repo == null) {
      return const Padding(padding: EdgeInsets.all(AppSpacing.md), child: OfflineSetupNotice());
    }
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        CaregiverHealthCard(patient: patient),
        _SettingsCard(patient: patient, repo: repo),
        _RecommendationsCard(patient: patient, repo: repo),
        _HistoryCard(patient: patient, repo: repo),
        const NonDiagnosticNotice(),
      ],
    );
  }
}

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({required this.patient, required this.repo});

  final PatientProfile patient;
  final CaregiverRepository repo;

  /// Empty `preferredActivities` means every game is available to the patient.
  Set<String> get _assigned =>
      patient.preferredActivities.isEmpty ? GameIds.all.toSet() : patient.preferredActivities.toSet();

  void _setLimit(BuildContext context, int value) {
    runWrite(
      context,
      repo.updatePatient(patient.patientId, {'dailyActivityLimit': value}),
      success: 'Daily limit set to $value.',
    );
  }

  void _toggleGame(BuildContext context, String gameId, bool on) {
    final next = {..._assigned};
    on ? next.add(gameId) : next.remove(gameId);
    if (next.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Keep at least one game assigned.')),
      );
      return;
    }
    runWrite(
      context,
      repo.updatePatient(patient.patientId, {
        'preferredActivities': [
          for (final id in GameIds.all)
            if (next.contains(id)) id
        ],
      }),
      success: 'Assigned games updated.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final limit = patient.dailyActivityLimit;
    final cap = DifficultyLevel.fromValue(patient.maxAllowedDifficulty);
    return SectionCard(
      title: 'Game Settings',
      icon: Icons.tune_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text('Games per day', style: textTheme.titleMedium)),
              IconButton.outlined(
                tooltip: 'Fewer games per day',
                icon: const Icon(Icons.remove_rounded),
                onPressed: limit > 1 ? () => _setLimit(context, limit - 1) : null,
              ),
              SizedBox(
                width: 48,
                child: Text('$limit', textAlign: TextAlign.center, style: textTheme.headlineSmall),
              ),
              IconButton.outlined(
                tooltip: 'More games per day',
                icon: const Icon(Icons.add_rounded),
                onPressed: limit < 10 ? () => _setLimit(context, limit + 1) : null,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text('Assigned games', style: textTheme.titleMedium),
          const SizedBox(height: 4),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              for (final game in GameCatalog.games)
                FilterChip(
                  avatar: Icon(game.icon, size: 18),
                  label: Text(game.title),
                  selected: _assigned.contains(game.id),
                  onSelected: (on) => _toggleGame(context, game.id, on),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Highest level allowed: ${cap.label}. This is set by the patient\'s healthcare professional.',
            style: textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _RecommendationsCard extends StatefulWidget {
  const _RecommendationsCard({required this.patient, required this.repo});

  final PatientProfile patient;
  final CaregiverRepository repo;

  @override
  State<_RecommendationsCard> createState() => _RecommendationsCardState();
}

class _RecommendationsCardState extends State<_RecommendationsCard> {
  bool _working = false;

  /// Asks for a fresh suggestion, including caregiver feedback mood tags.
  Future<void> _refresh(RecommendationService service) async {
    setState(() => _working = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final id = widget.patient.patientId;
      final sessions = await widget.repo.watchGameSessions(id).first;
      final feedback = await widget.repo.watchFeedback(id).first;
      final r = await service.recommend(
        patient: widget.patient,
        sessions: sessions,
        feedback: feedback,
        now: DateTime.now(),
        forceRefresh: true,
      );
      messenger.showSnackBar(SnackBar(
        content: Text(r.source == RecommendationSource.gemini
            ? 'New suggestion ready.'
            : 'New suggestion ready (built-in rules; AI was unavailable).'),
      ));
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text('Could not get a suggestion: $error')));
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final service = context.watch<RecommendationService?>();
    return SectionCard(
      title: 'Suggestions',
      icon: Icons.auto_awesome_rounded,
      trailing: service == null
          ? null
          : TextButton.icon(
              icon: _working
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.refresh_rounded),
              label: const Text('New'),
              onPressed: _working ? null : () => _refresh(service),
            ),
      child: KeyedStreamBuilder<List<AiRecommendation>>(
        streamKey: widget.patient.patientId,
        create: () => widget.repo.watchRecommendations(widget.patient.patientId),
        builder: (context, snapshot) {
          final recs = snapshot.data ?? const <AiRecommendation>[];
          if (recs.isEmpty) {
            return const EmptyHint('No suggestions yet. Tap "New" to get one.');
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final r in recs.take(3))
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(r.recommendBreak ? Icons.self_improvement_rounded : Icons.lightbulb_rounded),
                  title: Text(r.recommendBreak
                      ? 'Suggest a rest'
                      : '${GameCatalog.byId(r.recommendedActivityId)?.title ?? r.recommendedActivityId} · '
                          '${r.recommendedDifficulty.label}'),
                  subtitle: Text(
                    '${r.reason}\n${DateFormat('d MMM, h:mm a').format(r.createdAt)} · '
                    '${r.source == 'gemini' ? 'AI suggestion' : 'Built-in rules'}',
                  ),
                  isThreeLine: true,
                ),
              Text(
                'Suggestions use only game results and your feedback tags — never names, notes, photos, '
                'or medical details. They are for activity planning, not medical advice.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.textSecondary),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({required this.patient, required this.repo});

  final PatientProfile patient;
  final CaregiverRepository repo;

  Future<void> _addFeedback(BuildContext context, GameSession session) async {
    String? mood;
    final text = await showDialog<String>(
      context: context,
      builder: (dialogContext) => TextControllersScope(
        initialValues: const [''],
        builder: (dialogContext, c) => StatefulBuilder(
          builder: (dialogContext, setDialogState) => AlertDialog(
            title: const Text('How did it go?'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    for (final MapEntry(:key, :value) in _moods.entries)
                      ChoiceChip(
                        avatar: Icon(value.$2, size: 18),
                        label: Text(value.$1),
                        selected: mood == key,
                        onSelected: (_) => setDialogState(() => mood = key),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                TextField(
                  controller: c[0],
                  minLines: 2,
                  maxLines: 4,
                  decoration:
                      const InputDecoration(labelText: 'Notes', hintText: 'e.g. Smiled a lot, wanted to play again'),
                ),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: const Text('Cancel')),
              FilledButton(
                  onPressed: () => Navigator.of(dialogContext).pop(c[0].text.trim()), child: const Text('Save')),
            ],
          ),
        ),
      ),
    );
    if (text == null || !context.mounted || (text.isEmpty && mood == null)) return;
    final uid = context.read<SessionController>().currentUser?.uid ?? '';
    await runWrite(
      context,
      repo.saveFeedback(CaregiverFeedback(
        feedbackId: repo.newId(FirestoreCollections.caregiverFeedback),
        patientId: patient.patientId,
        caregiverUid: uid,
        gameId: session.gameId,
        sessionId: session.sessionId,
        moodTag: mood,
        comment: text,
        createdAt: DateTime.now(),
      )),
      success: 'Feedback saved.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: 'Game History',
      icon: Icons.history_rounded,
      child: KeyedStreamBuilder<List<GameSession>>(
        streamKey: patient.patientId,
        create: () => repo.watchGameSessions(patient.patientId),
        builder: (context, sessionSnap) => KeyedStreamBuilder<List<CaregiverFeedback>>(
          streamKey: patient.patientId,
          create: () => repo.watchFeedback(patient.patientId),
          builder: (context, feedbackSnap) {
            if (!sessionSnap.hasData) {
              return sessionSnap.hasError
                  ? EmptyHint('Could not load games: ${sessionSnap.error}')
                  : const Center(child: CircularProgressIndicator());
            }
            final sessions = sessionSnap.data!;
            if (sessions.isEmpty) return const EmptyHint('No games played yet.');
            final feedbackBySession = <String, List<CaregiverFeedback>>{};
            for (final f in feedbackSnap.data ?? const <CaregiverFeedback>[]) {
              if (f.sessionId != null) (feedbackBySession[f.sessionId!] ??= []).add(f);
            }
            return Column(
              children: [
                for (final s in sessions.take(20))
                  _SessionTile(
                    session: s,
                    feedback: feedbackBySession[s.sessionId] ?? const [],
                    onFeedback: () => _addFeedback(context, s),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SessionTile extends StatelessWidget {
  const _SessionTile({required this.session, required this.feedback, required this.onFeedback});

  final GameSession session;
  final List<CaregiverFeedback> feedback;
  final VoidCallback onFeedback;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final game = GameCatalog.byId(session.gameId);
    final minutes = session.completionTimeSeconds ~/ 60;
    final seconds = session.completionTimeSeconds % 60;
    final flags = [
      if (session.tirednessReported) 'felt tired',
      if (session.stoppedEarly && !session.tirednessReported) 'stopped early',
    ];
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(game?.icon ?? Icons.extension_rounded, color: AppColors.primary),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text('${game?.title ?? session.gameId} · ${session.difficulty.label}',
                    style: textTheme.titleMedium),
              ),
              Text(DateFormat('d MMM, h:mm a').format(session.completedAt), style: textTheme.bodySmall),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Score ${session.score} · Accuracy ${(session.accuracy * 100).round()}% · '
            '${session.attempts} tries · ${minutes}m ${seconds}s'
            '${flags.isEmpty ? '' : ' · ${flags.join(', ')}'}',
          ),
          for (final f in feedback)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Feedback: ${f.moodTag != null ? '${_moods[f.moodTag]?.$1 ?? f.moodTag}. ' : ''}${f.comment}',
                style: textTheme.bodyMedium?.copyWith(color: AppColors.secondary),
              ),
            ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              icon: const Icon(Icons.rate_review_rounded),
              label: const Text('Add Feedback'),
              onPressed: onFeedback,
            ),
          ),
        ],
      ),
    );
  }
}
