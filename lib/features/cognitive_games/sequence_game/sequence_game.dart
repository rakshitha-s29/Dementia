import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:dementia_care/core/services/patient_speech.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/features/cognitive_games/presentation/game_shell.dart';
import 'package:dementia_care/features/cognitive_games/presentation/game_text.dart';
import 'package:dementia_care/features/cognitive_games/sequence_game/sequence_engine.dart';
import 'package:dementia_care/shared/models/models.dart';
import 'package:dementia_care/l10n/l10n.dart';

class SequenceGame extends StatefulWidget {
  const SequenceGame({
    super.key,
    required this.controller,
    required this.difficulty,
    this.random,
  });

  final GameRoundController controller;
  final DifficultyLevel difficulty;
  final Random? random;

  @override
  State<SequenceGame> createState() => _SequenceGameState();
}

class _SequenceGameState extends State<SequenceGame> {
  late final SequenceEngine _engine = SequenceEngine(difficulty: widget.difficulty, random: widget.random);
  bool _remembering = true;
  String _message = '';

  void _speakSteps() {
    final steps = [
      for (var i = 0; i < _engine.steps.length; i++)
        context.l10n.sequenceStepSpeech(i + 1, context.l10n.routine(_engine.steps[i].label)),
    ].join(' ');
    context.speakAloud('${context.l10n.routine(_engine.title)}. $steps');
  }

  void _onPick(SequenceStep step) {
    switch (_engine.pick(step)) {
      case StepPick.ignored:
        return;
      case StepPick.correct:
        widget.controller.recordCorrect();
        setState(() => _message = _engine.isComplete ? context.l10n.sequenceAllInOrder : context.l10n.sequenceWhatNext);
        if (_engine.isComplete) widget.controller.complete();
      case StepPick.wrong:
        widget.controller.recordIncorrect();
        setState(() => _message = context.l10n.sequenceNotQuite);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _remembering ? _buildRemember(context) : _buildArrange(context);
  }

  Widget _buildRemember(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        Text(context.l10n.routine(_engine.title), style: textTheme.headlineSmall, textAlign: TextAlign.center),
        const SizedBox(height: 4),
        Text(
          context.l10n.sequenceLookAtSteps,
          style: textTheme.bodyLarge,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.md),
        for (var i = 0; i < _engine.steps.length; i++) _StepTile(step: _engine.steps[i], number: i + 1),
        const SizedBox(height: AppSpacing.sm),
        OutlinedButton.icon(
          icon: const Icon(Icons.volume_up_rounded),
          label: Text(context.l10n.sequenceListen),
          onPressed: _speakSteps,
        ),
        const SizedBox(height: AppSpacing.sm),
        ElevatedButton.icon(
          icon: const Icon(Icons.check_rounded),
          label: Text(context.l10n.sequenceReady),
          onPressed: () => setState(() {
            _remembering = false;
            _message = context.l10n.sequenceTapFirst;
          }),
        ),
      ],
    );
  }

  Widget _buildArrange(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        Text(context.l10n.routine(_engine.title), style: textTheme.titleLarge, textAlign: TextAlign.center),
        const SizedBox(height: 4),
        Text(_message, style: textTheme.bodyLarge, textAlign: TextAlign.center),
        const SizedBox(height: AppSpacing.sm),
        Text(context.l10n.sequenceYourOrder, style: textTheme.titleMedium),
        const SizedBox(height: 4),
        for (var i = 0; i < _engine.length; i++)
          i < _engine.placed.length
              ? _StepTile(step: _engine.placed[i], number: i + 1, done: true)
              : _EmptySlot(number: i + 1),
        if (!_engine.isComplete) ...[
          const SizedBox(height: AppSpacing.md),
          Text(context.l10n.sequenceChoose, style: textTheme.titleMedium),
          const SizedBox(height: 4),
          for (final step in _engine.shuffled)
            if (!_engine.isPlaced(step))
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                child: SizedBox(
                  height: 64,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(alignment: Alignment.centerLeft),
                    icon: Icon(step.icon, size: 30),
                    label: Text(context.l10n.routine(step.label)),
                    onPressed: () => _onPick(step),
                  ),
                ),
              ),
          if (_engine.allowsHint) ...[
            const SizedBox(height: AppSpacing.xs),
            TextButton.icon(
              icon: const Icon(Icons.visibility_rounded),
              label: Text(context.l10n.sequenceShowAgain),
              onPressed: () => setState(() => _remembering = true),
            ),
          ],
        ],
      ],
    );
  }
}

class _StepTile extends StatelessWidget {
  const _StepTile({required this.step, required this.number, this.done = false});

  final SequenceStep step;
  final int number;
  final bool done;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: done ? AppColors.calmSuccessSoft : null,
      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: ListTile(
        minVerticalPadding: AppSpacing.sm,
        leading: CircleAvatar(
          backgroundColor: done ? AppColors.calmSuccess : AppColors.primary,
          foregroundColor: AppColors.onPrimary,
          child: Text('$number'),
        ),
        title: Text(context.l10n.routine(step.label), style: Theme.of(context).textTheme.titleMedium),
        trailing: Icon(step.icon, size: 32, color: AppColors.primary),
      ),
    );
  }
}

class _EmptySlot extends StatelessWidget {
  const _EmptySlot({required this.number});

  final int number;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 56,
      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border, width: 1.4),
      ),
      child: Text(context.l10n.sequenceStepSlot(number),
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: AppColors.textSecondary)),
    );
  }
}
