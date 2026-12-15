import 'package:material_ui/material_ui.dart';
import 'package:dementia_care/shared/models/models.dart';

/// App-defined cognitive game ids. Only these ids may be stored or recommended.
class GameIds {
  GameIds._();

  static const String matchingCards = 'matching_cards';
  static const String findDifference = 'find_difference';
  static const String sequenceGame = 'sequence_game';

  static const List<String> all = [matchingCards, findDifference, sequenceGame];
}

/// Static description of a game shown in the hub and read aloud as instructions.
class GameInfo {
  const GameInfo({
    required this.id,
    required this.title,
    required this.shortDescription,
    required this.instructions,
    required this.icon,
  });

  final String id;
  final String title;
  final String shortDescription;
  final String instructions;
  final IconData icon;
}

class GameCatalog {
  GameCatalog._();

  static const List<GameInfo> games = [
    GameInfo(
      id: GameIds.matchingCards,
      title: 'Matching Cards',
      shortDescription: 'Turn over cards to find matching pairs.',
      instructions: 'Tap a card to turn it over. Then tap another card. '
          'If the two pictures are the same, they stay open. Take your time. There is no rush.',
      icon: Icons.style_rounded,
    ),
    GameInfo(
      id: GameIds.findDifference,
      title: 'Find the Difference',
      shortDescription: 'Spot what changed between two pictures.',
      instructions: 'Look at the two pictures. Some things in the second picture are different. '
          'Tap the things that changed. Take your time. There is no rush.',
      icon: Icons.compare_rounded,
    ),
    GameInfo(
      id: GameIds.sequenceGame,
      title: 'Sequence & Remember',
      shortDescription: 'Put everyday steps in the right order.',
      instructions: 'First, look at the steps in order. When you are ready, '
          'tap the steps one by one in the same order. Take your time. There is no rush.',
      icon: Icons.format_list_numbered_rounded,
    ),
  ];

  static GameInfo? byId(String? id) {
    for (final game in games) {
      if (game.id == id) return game;
    }
    return null;
  }
}

/// Difficulty helpers, including the clinician-set maximum difficulty cap.
extension DifficultyLabels on DifficultyLevel {
  String get label => switch (this) {
        DifficultyLevel.beginner => 'Easy',
        DifficultyLevel.intermediate => 'Medium',
        DifficultyLevel.advanced => 'Harder',
      };

  /// Levels allowed under a stored cap such as `'intermediate'`.
  static List<DifficultyLevel> allowedUpTo(String? maxAllowed) {
    final cap = DifficultyLevel.fromValue(maxAllowed ?? DifficultyLevel.advanced.name);
    // fromValue falls back to beginner for unknown values: the safest cap.
    return DifficultyLevel.values.where((l) => l.index <= cap.index).toList();
  }

  /// Clamps a requested level to the cap.
  static DifficultyLevel clampTo(DifficultyLevel requested, String? maxAllowed) {
    final allowed = allowedUpTo(maxAllowed);
    return requested.index <= allowed.last.index ? requested : allowed.last;
  }
}

/// A recognisable everyday object drawn as a large labelled icon.
class EverydayItem {
  const EverydayItem(this.label, this.icon, this.color);

  final String label;
  final IconData icon;
  final Color color;
}

class EverydayItems {
  EverydayItems._();

  static const List<EverydayItem> all = [
    EverydayItem('Flower', Icons.local_florist_rounded, Color(0xFFC2185B)),
    EverydayItem('Sun', Icons.wb_sunny_rounded, Color(0xFFE65100)),
    EverydayItem('Car', Icons.directions_car_rounded, Color(0xFF1565C0)),
    EverydayItem('House', Icons.home_rounded, Color(0xFF6D4C41)),
    EverydayItem('Tea Cup', Icons.coffee_rounded, Color(0xFF4E342E)),
    EverydayItem('Dog', Icons.pets_rounded, Color(0xFF795548)),
    EverydayItem('Music', Icons.music_note_rounded, Color(0xFF6A1B9A)),
    EverydayItem('Book', Icons.menu_book_rounded, Color(0xFF2E7D32)),
    EverydayItem('Umbrella', Icons.beach_access_rounded, Color(0xFF00838F)),
    EverydayItem('Key', Icons.key_rounded, Color(0xFFF9A825)),
    EverydayItem('Phone', Icons.phone_rounded, Color(0xFF37474F)),
    EverydayItem('Cake', Icons.cake_rounded, Color(0xFFD81B60)),
    EverydayItem('Star', Icons.star_rounded, Color(0xFFFFA000)),
    EverydayItem('Heart', Icons.favorite_rounded, Color(0xFFC62828)),
    EverydayItem('Bicycle', Icons.directions_bike_rounded, Color(0xFF283593)),
    EverydayItem('Leaf', Icons.eco_rounded, Color(0xFF388E3C)),
    EverydayItem('Clock', Icons.schedule_rounded, Color(0xFF455A64)),
    EverydayItem('Chair', Icons.chair_rounded, Color(0xFF8D6E63)),
  ];

  /// Alternate colours used for subtle (colour-only) differences.
  static const List<Color> altColors = [
    Color(0xFF1565C0),
    Color(0xFF2E7D32),
    Color(0xFFC62828),
    Color(0xFF6A1B9A),
    Color(0xFFE65100),
  ];
}
