import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:dementia_care/features/cognitive_games/domain/game_catalog.dart';
import 'package:dementia_care/shared/models/models.dart';

enum DifferenceTap { found, alreadyFound, wrong }

class SceneCell {
  const SceneCell(this.item, this.color);

  final EverydayItem item;
  final Color color;
}

/// Two picture grids where a few cells differ. Harder levels use bigger grids,
/// more differences, and subtle colour-only changes.
class FindDifferenceEngine {
  FindDifferenceEngine({required DifficultyLevel difficulty, Random? random})
      : columns = _config(difficulty).$1,
        rows = _config(difficulty).$2,
        differenceCount = _config(difficulty).$3 {
    final rng = random ?? Random();
    final pool = [...EverydayItems.all]..shuffle(rng);
    final cellCount = columns * rows;
    original = [
      for (var i = 0; i < cellCount; i++) SceneCell(pool[i], pool[i].color),
    ];

    final indices = List<int>.generate(cellCount, (i) => i)..shuffle(rng);
    final chosen = indices.take(differenceCount).toList();
    differences = chosen.toSet();
    // Objects not shown in the first picture, used as replacements.
    final spare = pool.skip(cellCount).toList();

    changed = [...original];
    for (var k = 0; k < chosen.length; k++) {
      final index = chosen[k];
      final subtle = difficulty == DifficultyLevel.advanced && k.isEven;
      if (subtle) {
        // Same object, different colour.
        final cell = original[index];
        changed[index] = SceneCell(
          cell.item,
          EverydayItems.altColors.firstWhere((c) => c != cell.color),
        );
      } else {
        // A different object (spare pool always has at least two items).
        final replacement = spare[k % spare.length];
        changed[index] = SceneCell(replacement, replacement.color);
      }
    }
  }

  static (int, int, int) _config(DifficultyLevel d) => switch (d) {
        DifficultyLevel.beginner => (3, 3, 2),
        DifficultyLevel.intermediate => (3, 4, 3),
        DifficultyLevel.advanced => (4, 4, 4),
      };

  final int columns;
  final int rows;
  final int differenceCount;
  late final List<SceneCell> original;
  late final List<SceneCell> changed;
  late final Set<int> differences;
  final Set<int> found = {};

  bool get isComplete => found.length == differenceCount;
  int get remaining => differenceCount - found.length;

  DifferenceTap tap(int index) {
    if (found.contains(index)) return DifferenceTap.alreadyFound;
    if (differences.contains(index)) {
      found.add(index);
      return DifferenceTap.found;
    }
    return DifferenceTap.wrong;
  }
}
