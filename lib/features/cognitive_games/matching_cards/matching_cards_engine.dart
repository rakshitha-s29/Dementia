import 'dart:math';

import 'package:dementia_care/features/cognitive_games/domain/game_catalog.dart';
import 'package:dementia_care/shared/models/models.dart';

enum FlipOutcome { ignored, firstCard, match, mismatch }

class MatchingCard {
  const MatchingCard(this.pairId, this.item);

  final int pairId;
  final EverydayItem item;
}

/// Rules for Matching Cards: flip two cards, keep them open when they match.
class MatchingCardsEngine {
  MatchingCardsEngine({required DifficultyLevel difficulty, Random? random})
      : pairCount = pairsFor(difficulty) {
    final rng = random ?? Random();
    final items = [...EverydayItems.all]..shuffle(rng);
    cards = [
      for (var i = 0; i < pairCount; i++) ...[
        MatchingCard(i, items[i]),
        MatchingCard(i, items[i]),
      ],
    ]..shuffle(rng);
  }

  static int pairsFor(DifficultyLevel difficulty) => switch (difficulty) {
        DifficultyLevel.beginner => 3,
        DifficultyLevel.intermediate => 4,
        DifficultyLevel.advanced => 6,
      };

  final int pairCount;
  late final List<MatchingCard> cards;
  final Set<int> matched = {};
  final List<int> faceUp = [];

  bool get isComplete => matched.length == cards.length;

  /// True while two unmatched cards are showing and must be hidden first.
  bool get awaitingHide => faceUp.length == 2;

  bool isVisible(int index) => matched.contains(index) || faceUp.contains(index);

  FlipOutcome flip(int index) {
    if (index < 0 || index >= cards.length || awaitingHide || isVisible(index)) {
      return FlipOutcome.ignored;
    }
    faceUp.add(index);
    if (faceUp.length == 1) return FlipOutcome.firstCard;

    final first = faceUp[0];
    if (cards[first].pairId == cards[index].pairId) {
      matched.addAll(faceUp);
      faceUp.clear();
      return FlipOutcome.match;
    }
    return FlipOutcome.mismatch;
  }

  /// Turns a mismatched pair face down again.
  void hideMismatch() => faceUp.clear();
}
