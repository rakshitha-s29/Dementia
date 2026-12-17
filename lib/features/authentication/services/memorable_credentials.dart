import 'dart:math';

/// Easy-to-read login details for patient accounts that a caregiver sets up.
///
/// The passcode is two simple words and a number ("Mango-River-42"): easy to
/// read aloud and type on a phone. Keep [words] in step with PASSCODE_WORDS in
/// functions/index.js, which makes new passcodes on a reset.
class MemorableCredentials {
  MemorableCredentials({Random? random}) : _random = random ?? Random.secure();

  final Random _random;

  static const List<String> words = [
    'Apple', 'Banana', 'Mango', 'Lotus', 'Tiger', 'River', 'Garden', 'Sunny', //
    'Coffee', 'Rose', 'Lemon', 'Cloud', 'Peacock', 'Temple', 'Silver', 'Golden',
    'Happy', 'Orange', 'Mint', 'Pearl', 'Candle', 'Rainbow', 'Morning', 'Honey',
    'Jasmine', 'Coconut', 'Parrot', 'Kite', 'Breeze', 'Ocean', 'Forest', 'Meadow',
    'Sparrow', 'Maple', 'Cherry', 'Olive', 'Ruby', 'Amber', 'Coral', 'Daisy',
    'Tulip', 'Willow', 'Pepper', 'Ginger', 'Cotton', 'Velvet', 'Marble', 'Harbor',
    'Lantern', 'Pebble', 'Saffron', 'Monsoon', 'Valley', 'Hill', 'Star', 'Moon',
    'Lake', 'Bridge', 'Island', 'Melody', 'Window', 'Basket', 'Button', 'Feather',
  ];

  /// "Word-Word-NN", with two different words and a number from 10 to 99.
  String passcode() {
    final first = _random.nextInt(words.length);
    var second = _random.nextInt(words.length - 1);
    if (second >= first) second++;
    return '${words[first]}-${words[second]}-${10 + _random.nextInt(90)}';
  }

  /// "rammu27@smriticare.local" from the preferred name. [attempt] above 1
  /// uses a three-digit number, for when the shorter address is taken.
  String email(String preferredName, {int attempt = 1}) {
    var slug = preferredName.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    if (slug.isEmpty) slug = 'patient';
    if (slug.length > 12) slug = slug.substring(0, 12);
    final number = attempt <= 1 ? 10 + _random.nextInt(90) : 100 + _random.nextInt(900);
    return '$slug$number@smriticare.local';
  }
}
