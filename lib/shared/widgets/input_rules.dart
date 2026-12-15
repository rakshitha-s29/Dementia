import 'package:flutter/services.dart';

/// Shared keyboard filters and validators for numeric form fields, so letters
/// can't be typed into ages, PINs, or phone numbers anywhere in the app.
class InputRules {
  InputRules._();

  static final List<TextInputFormatter> age = [
    FilteringTextInputFormatter.digitsOnly,
    LengthLimitingTextInputFormatter(3),
  ];

  static final List<TextInputFormatter> pin = [
    FilteringTextInputFormatter.digitsOnly,
    LengthLimitingTextInputFormatter(4),
  ];

  /// Digits, with an optional single leading `+` for a country code.
  static final List<TextInputFormatter> phone = [
    FilteringTextInputFormatter.allow(RegExp(r'[0-9+]')),
    TextInputFormatter.withFunction((oldValue, newValue) {
      final text = newValue.text;
      final valid = !text.contains('+') || (text.indexOf('+') == 0 && text.lastIndexOf('+') == 0);
      return valid ? newValue : oldValue;
    }),
    LengthLimitingTextInputFormatter(16),
  ];

  /// Optional age between 1 and 120.
  static String? optionalAge(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return null;
    final n = int.tryParse(text);
    return n == null || n < 1 || n > 120 ? 'Enter an age between 1 and 120' : null;
  }

  /// Phone number with 10–15 digits (optional leading +).
  static String? phoneNumber(String? value, {bool required = false}) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return required ? 'Required' : null;
    if (!RegExp(r'^\+?[0-9]{10,15}$').hasMatch(text)) {
      return 'Enter 10–15 digits (a leading + is allowed)';
    }
    return null;
  }
}
