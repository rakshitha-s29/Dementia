import 'package:dementia_care/features/cognitive_games/domain/game_catalog.dart';
import 'package:dementia_care/l10n/l10n.dart';
import 'package:dementia_care/shared/models/models.dart';

/// Translated game text for the patient's screens. The game domain keeps its
/// English strings (used by the caregiver hub, tests, and AI suggestions);
/// these helpers map them to the patient's language.
extension GameText on AppLocalizations {
  String gameTitle(String id) => switch (id) {
        GameIds.matchingCards => gameMatchingTitle,
        GameIds.findDifference => gameDifferenceTitle,
        GameIds.sequenceGame => gameSequenceTitle,
        _ => id,
      };

  String gameShort(String id) => switch (id) {
        GameIds.matchingCards => gameMatchingShort,
        GameIds.findDifference => gameDifferenceShort,
        GameIds.sequenceGame => gameSequenceShort,
        _ => '',
      };

  String gameInstructions(String id) => switch (id) {
        GameIds.matchingCards => gameMatchingInstructions,
        GameIds.findDifference => gameDifferenceInstructions,
        GameIds.sequenceGame => gameSequenceInstructions,
        _ => '',
      };

  String level(DifficultyLevel l) => switch (l) {
        DifficultyLevel.beginner => levelEasy,
        DifficultyLevel.intermediate => levelMedium,
        DifficultyLevel.advanced => levelHarder,
      };

  /// Everyday object names (EverydayItems), keyed by their English label.
  String item(String english) => switch (english) {
        'Flower' => itemFlower,
        'Sun' => itemSun,
        'Car' => itemCar,
        'House' => itemHouse,
        'Tea Cup' => itemTeaCup,
        'Dog' => itemDog,
        'Music' => itemMusic,
        'Book' => itemBook,
        'Umbrella' => itemUmbrella,
        'Key' => itemKey,
        'Phone' => itemPhone,
        'Cake' => itemCake,
        'Star' => itemStar,
        'Heart' => itemHeart,
        'Bicycle' => itemBicycle,
        'Leaf' => itemLeaf,
        'Clock' => itemClock,
        'Chair' => itemChair,
        _ => english,
      };

  /// Routine titles and steps (EverydaySequences), keyed by their English text.
  String routine(String english) => switch (english) {
        'Making Tea' => routineTea,
        'Fill the kettle' => stepFillKettle,
        'Boil the water' => stepBoilWater,
        'Add tea leaves' => stepAddTea,
        'Pour into a cup' => stepPourCup,
        'Sip and enjoy' => stepSipEnjoy,
        'Morning Routine' => routineMorning,
        'Wake up' => stepWakeUp,
        'Brush teeth' => stepBrushTeeth,
        'Take a bath' => stepBath,
        'Get dressed' => stepDressed,
        'Eat breakfast' => stepBreakfast,
        'Planting a Flower' => routinePlanting,
        'Dig a hole' => stepDigHole,
        'Place the seed' => stepPlaceSeed,
        'Cover with soil' => stepCoverSoil,
        'Water the soil' => stepWaterSoil,
        'Flower blooms' => stepFlowerBlooms,
        'Going for a Walk' => routineWalk,
        'Put on shoes' => stepShoes,
        'Lock the door' => stepLockDoor,
        'Walk in the park' => stepWalkPark,
        'Come back home' => stepComeHome,
        'Drink some water' => stepDrinkWater,
        'Calling Family' => routineCalling,
        'Pick up the phone' => stepPickPhone,
        'Find the name' => stepFindName,
        'Press call' => stepPressCall,
        'Say hello' => stepSayHello,
        'Say goodbye' => stepSayGoodbye,
        _ => english,
      };
}
