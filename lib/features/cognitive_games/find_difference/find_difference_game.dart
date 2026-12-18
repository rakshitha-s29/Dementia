import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/features/cognitive_games/find_difference/find_difference_engine.dart';
import 'package:dementia_care/features/cognitive_games/presentation/game_text.dart';
import 'package:dementia_care/features/cognitive_games/presentation/game_shell.dart';
import 'package:dementia_care/shared/models/models.dart';
import 'package:dementia_care/l10n/l10n.dart';

class FindDifferenceGame extends StatefulWidget {
  const FindDifferenceGame({
    super.key,
    required this.controller,
    required this.difficulty,
    this.random,
  });

  final GameRoundController controller;
  final DifficultyLevel difficulty;
  final Random? random;

  @override
  State<FindDifferenceGame> createState() => _FindDifferenceGameState();
}

class _FindDifferenceGameState extends State<FindDifferenceGame> {
  late final FindDifferenceEngine _engine = FindDifferenceEngine(difficulty: widget.difficulty, random: widget.random);
  String? _message; // null = the starting hint
  int? _lastWrong;

  void _onTap(int index) {
    switch (_engine.tap(index)) {
      case DifferenceTap.alreadyFound:
        return;
      case DifferenceTap.found:
        widget.controller.recordCorrect();
        setState(() {
          _lastWrong = null;
          _message = _engine.isComplete
              ? context.l10n.differenceAllFound
              : context.l10n.differenceMoreToFind(_engine.remaining);
        });
        if (_engine.isComplete) widget.controller.complete();
      case DifferenceTap.wrong:
        widget.controller.recordIncorrect();
        setState(() {
          _lastWrong = index;
          _message = context.l10n.differenceSame;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        Text(
          context.l10n.differenceCount(_engine.found.length, _engine.differenceCount),
          style: textTheme.titleLarge,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 4),
        Text(_message ?? context.l10n.differenceStart, style: textTheme.bodyLarge, textAlign: TextAlign.center),
        const SizedBox(height: AppSpacing.sm),
        Text(context.l10n.differencePicture1, style: textTheme.titleMedium),
        const SizedBox(height: 4),
        _SceneGrid(
          label: 'first',
          cells: _engine.original,
          columns: _engine.columns,
          found: _engine.found,
          wrong: _lastWrong,
          onTap: _onTap,
        ),
        const SizedBox(height: AppSpacing.md),
        Text(context.l10n.differencePicture2, style: textTheme.titleMedium),
        const SizedBox(height: 4),
        _SceneGrid(
          label: 'second',
          cells: _engine.changed,
          columns: _engine.columns,
          found: _engine.found,
          wrong: _lastWrong,
          onTap: _onTap,
        ),
      ],
    );
  }
}

class _SceneGrid extends StatelessWidget {
  const _SceneGrid({
    required this.label,
    required this.cells,
    required this.columns,
    required this.found,
    required this.wrong,
    required this.onTap,
  });

  final String label;
  final List<SceneCell> cells;
  final int columns;
  final Set<int> found;
  final int? wrong;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xs),
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        border: Border.all(color: AppColors.border, width: 1.4),
      ),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: cells.length,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          mainAxisSpacing: AppSpacing.xs,
          crossAxisSpacing: AppSpacing.xs,
        ),
        itemBuilder: (context, index) {
          final cell = cells[index];
          final isFound = found.contains(index);
          final isWrong = wrong == index;
          return Semantics(
            button: true,
            label: isFound
                ? context.l10n.differenceFoundSuffix(context.l10n.item(cell.item.label))
                : context.l10n.item(cell.item.label),
            child: Material(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                key: ValueKey('${label}_cell_$index'),
                borderRadius: BorderRadius.circular(12),
                onTap: () => onTap(index),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isFound
                          ? AppColors.calmSuccess
                          : isWrong
                              ? AppColors.warmAmber
                              : Colors.transparent,
                      width: 4,
                    ),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Icon(cell.item.icon, size: 42, color: AppColors.readableOn(cell.color)),
                      if (isFound)
                        Positioned(
                          top: 2,
                          right: 2,
                          child: Icon(Icons.check_circle_rounded, size: 22, color: AppColors.calmSuccess),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
