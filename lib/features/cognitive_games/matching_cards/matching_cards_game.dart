import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/features/cognitive_games/matching_cards/matching_cards_engine.dart';
import 'package:dementia_care/features/cognitive_games/presentation/game_text.dart';
import 'package:dementia_care/features/cognitive_games/presentation/game_shell.dart';
import 'package:dementia_care/shared/models/models.dart';
import 'package:dementia_care/l10n/l10n.dart';

class MatchingCardsGame extends StatefulWidget {
  const MatchingCardsGame({
    super.key,
    required this.controller,
    required this.difficulty,
    this.random,
  });

  final GameRoundController controller;
  final DifficultyLevel difficulty;
  final Random? random;

  /// How long a non-matching pair stays visible. A short pause, not a timer.
  static const Duration mismatchPause = Duration(milliseconds: 1400);

  @override
  State<MatchingCardsGame> createState() => _MatchingCardsGameState();
}

class _MatchingCardsGameState extends State<MatchingCardsGame> {
  late final MatchingCardsEngine _engine = MatchingCardsEngine(difficulty: widget.difficulty, random: widget.random);
  Timer? _hideTimer;
  String? _message; // null = the starting hint

  @override
  void dispose() {
    _hideTimer?.cancel();
    super.dispose();
  }

  void _onTap(int index) {
    final outcome = _engine.flip(index);
    switch (outcome) {
      case FlipOutcome.ignored:
        return;
      case FlipOutcome.firstCard:
        setState(() => _message = context.l10n.matchingFindPair);
      case FlipOutcome.match:
        widget.controller.recordCorrect();
        setState(() => _message = context.l10n.matchingMatch);
        if (_engine.isComplete) widget.controller.complete();
      case FlipOutcome.mismatch:
        widget.controller.recordIncorrect();
        setState(() => _message = context.l10n.matchingNoMatch);
        _hideTimer = Timer(MatchingCardsGame.mismatchPause, () {
          if (!mounted) return;
          setState(() {
            _engine.hideMismatch();
            _message = context.l10n.matchingTapAnother;
          });
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final columns = _engine.cards.length <= 6 ? 3 : 4;
    final pairsFound = _engine.matched.length ~/ 2;

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.l10n.matchingPairsFound(pairsFound, _engine.pairCount),
            style: Theme.of(context).textTheme.titleLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(_message ?? context.l10n.matchingStart,
              style: Theme.of(context).textTheme.bodyLarge, textAlign: TextAlign.center),
          const SizedBox(height: AppSpacing.sm),
          Expanded(
            child: GridView.builder(
              itemCount: _engine.cards.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                mainAxisSpacing: AppSpacing.sm,
                crossAxisSpacing: AppSpacing.sm,
                childAspectRatio: 0.85,
              ),
              itemBuilder: (context, index) => _CardTile(
                card: _engine.cards[index],
                visible: _engine.isVisible(index),
                matched: _engine.matched.contains(index),
                position: index + 1,
                onTap: () => _onTap(index),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CardTile extends StatelessWidget {
  const _CardTile({
    required this.card,
    required this.visible,
    required this.matched,
    required this.position,
    required this.onTap,
  });

  final MatchingCard card;
  final bool visible;
  final bool matched;
  final int position;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: visible
          ? context.l10n.matchingCardFace(position, context.l10n.item(card.item.label))
          : context.l10n.matchingCardDown(position),
      child: Material(
        color: visible ? AppColors.surface : AppColors.primary,
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        child: InkWell(
          key: ValueKey('card_$position'),
          borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
              border: Border.all(
                color: matched ? AppColors.calmSuccess : AppColors.border,
                width: matched ? 3 : 1.4,
              ),
            ),
            child: visible
                ? Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(card.item.icon, size: 44, color: AppColors.readableOn(card.item.color)),
                      const SizedBox(height: 4),
                      FittedBox(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child:
                              Text(context.l10n.item(card.item.label), style: Theme.of(context).textTheme.titleMedium),
                        ),
                      ),
                    ],
                  )
                : Center(
                    child: Icon(Icons.question_mark_rounded, size: 40, color: AppColors.onPrimary),
                  ),
          ),
        ),
      ),
    );
  }
}
