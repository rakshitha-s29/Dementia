import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:dementia_care/shared/models/models.dart';

class SequenceStep {
  const SequenceStep(this.label, this.icon);

  final String label;
  final IconData icon;
}

class EverydaySequence {
  const EverydaySequence(this.title, this.steps);

  final String title;
  final List<SequenceStep> steps;
}

enum StepPick { correct, wrong, ignored }

/// Familiar daily routines; every prefix is itself a sensible routine.
class EverydaySequences {
  EverydaySequences._();

  static const List<EverydaySequence> all = [
    EverydaySequence('Making Tea', [
      SequenceStep('Fill the kettle', Icons.water_drop_rounded),
      SequenceStep('Boil the water', Icons.local_fire_department_rounded),
      SequenceStep('Add tea leaves', Icons.eco_rounded),
      SequenceStep('Pour into a cup', Icons.coffee_rounded),
      SequenceStep('Sip and enjoy', Icons.sentiment_satisfied_alt_rounded),
    ]),
    EverydaySequence('Morning Routine', [
      SequenceStep('Wake up', Icons.alarm_rounded),
      SequenceStep('Brush teeth', Icons.wash_rounded),
      SequenceStep('Take a bath', Icons.bathtub_rounded),
      SequenceStep('Get dressed', Icons.checkroom_rounded),
      SequenceStep('Eat breakfast', Icons.breakfast_dining_rounded),
    ]),
    EverydaySequence('Planting a Flower', [
      SequenceStep('Dig a hole', Icons.agriculture_rounded),
      SequenceStep('Place the seed', Icons.grain_rounded),
      SequenceStep('Cover with soil', Icons.landscape_rounded),
      SequenceStep('Water the soil', Icons.water_drop_rounded),
      SequenceStep('Flower blooms', Icons.local_florist_rounded),
    ]),
    EverydaySequence('Going for a Walk', [
      SequenceStep('Put on shoes', Icons.hiking_rounded),
      SequenceStep('Lock the door', Icons.lock_rounded),
      SequenceStep('Walk in the park', Icons.park_rounded),
      SequenceStep('Come back home', Icons.home_rounded),
      SequenceStep('Drink some water', Icons.local_drink_rounded),
    ]),
    EverydaySequence('Calling Family', [
      SequenceStep('Pick up the phone', Icons.phone_android_rounded),
      SequenceStep('Find the name', Icons.contacts_rounded),
      SequenceStep('Press call', Icons.call_rounded),
      SequenceStep('Say hello', Icons.record_voice_over_rounded),
      SequenceStep('Say goodbye', Icons.waving_hand_rounded),
    ]),
  ];
}

/// Remember a routine, then tap its steps back in order.
class SequenceEngine {
  SequenceEngine({required DifficultyLevel difficulty, Random? random})
      : length = lengthFor(difficulty),
        allowsHint = difficulty == DifficultyLevel.beginner {
    final rng = random ?? Random();
    final routine = EverydaySequences.all[rng.nextInt(EverydaySequences.all.length)];
    title = routine.title;
    steps = routine.steps.take(length).toList();
    // Shuffle until the order differs from the answer so there is a task.
    var order = [...steps]..shuffle(rng);
    while (_sameOrder(order, steps)) {
      order = [...steps]..shuffle(rng);
    }
    shuffled = order;
  }

  static int lengthFor(DifficultyLevel difficulty) => switch (difficulty) {
        DifficultyLevel.beginner => 3,
        DifficultyLevel.intermediate => 4,
        DifficultyLevel.advanced => 5,
      };

  final int length;

  /// Easy level may look at the steps again mid-game.
  final bool allowsHint;
  late final String title;
  late final List<SequenceStep> steps;
  late final List<SequenceStep> shuffled;
  final List<SequenceStep> placed = [];

  bool get isComplete => placed.length == steps.length;
  bool isPlaced(SequenceStep step) => placed.contains(step);

  StepPick pick(SequenceStep step) {
    if (isComplete || isPlaced(step)) return StepPick.ignored;
    if (steps[placed.length] == step) {
      placed.add(step);
      return StepPick.correct;
    }
    return StepPick.wrong;
  }

  static bool _sameOrder(List<SequenceStep> a, List<SequenceStep> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
