import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/features/cognitive_games/domain/game_catalog.dart';
import 'package:dementia_care/features/cognitive_games/find_difference/photo_difference_game.dart';
import 'package:dementia_care/features/cognitive_games/matching_cards/matching_cards_game.dart';
import 'package:dementia_care/features/cognitive_games/presentation/game_shell.dart';
import 'package:dementia_care/features/cognitive_games/sequence_game/sequence_game.dart';
import 'package:dementia_care/shared/models/models.dart';
import 'package:dementia_care/shared/widgets/patient_empty_state.dart';
import 'package:dementia_care/l10n/l10n.dart';

/// Route target for `/patient/cognitive-games/play/:gameId?level=...`.
class GamePlayScreen extends StatelessWidget {
  const GamePlayScreen({
    super.key,
    required this.gameId,
    required this.requestedDifficulty,
    this.random,
    this.clock,
  });

  final String gameId;
  final DifficultyLevel requestedDifficulty;

  /// Seeded randomness for tests; a new seed is derived for each round.
  final Random? random;
  final DateTime Function()? clock;

  @override
  Widget build(BuildContext context) {
    final game = GameCatalog.byId(gameId);
    if (game == null) {
      return Scaffold(
        appBar: AppBar(title: Text(context.l10n.gamesShort)),
        body: PatientEmptyState(
          icon: Icons.extension_off_rounded,
          title: context.l10n.gameNotFoundTitle,
          message: context.l10n.gameNotFoundMessage,
        ),
      );
    }

    // Never exceed the clinician's cap, even via a hand-edited link.
    final cap = context.read<SessionController>().activePatient?.maxAllowedDifficulty;
    final difficulty = DifficultyLabels.clampTo(requestedDifficulty, cap);

    return GameShell(
      game: game,
      difficulty: difficulty,
      clock: clock,
      builder: (context, controller, round) {
        final rng = random == null ? null : Random(random!.nextInt(1 << 31));
        return switch (game.id) {
          GameIds.matchingCards => MatchingCardsGame(controller: controller, difficulty: difficulty, random: rng),
          GameIds.findDifference => AdaptiveFindDifference(controller: controller, difficulty: difficulty, random: rng),
          _ => SequenceGame(controller: controller, difficulty: difficulty, random: rng),
        };
      },
    );
  }
}
