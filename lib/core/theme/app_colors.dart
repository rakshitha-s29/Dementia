import 'package:material_ui/material_ui.dart';

/// Warm, calm, high-contrast color palette designed for elderly readability.
class AppColors {
  AppColors._();

  // Primary calm sage-teal
  static const Color primary = Color(0xFF23645A);
  static const Color primarySoft = Color(0xFFE1F0EC);
  static const Color onPrimary = Color(0xFFFFFFFF);

  // Secondary warm slate-blue (used for caregiver/healthcare clarity)
  static const Color secondary = Color(0xFF2E5A78);
  static const Color secondarySoft = Color(0xFFE3EEF5);

  // Warm cream surfaces (avoids sterile clinical white glare)
  static const Color background = Color(0xFFFAF7F2);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceMuted = Color(0xFFF1ECE3);

  // High-contrast text colors
  static const Color textPrimary = Color(0xFF1A2226);
  static const Color textSecondary = Color(0xFF4B5960);

  // Borders and dividers
  static const Color border = Color(0xFFD5CFC4);

  // Semantic accents
  static const Color warmAmber = Color(0xFFB45309);
  static const Color warmAmberSoft = Color(0xFFFEF3C7);
  static const Color gentleCoral = Color(0xFFB83B3B);
  static const Color gentleCoralSoft = Color(0xFFFDE8E8);
  static const Color calmSuccess = Color(0xFF1F6E43);
  static const Color calmSuccessSoft = Color(0xFFE2F5EA);

  // High-contrast mode overrides
  static const Color highContrastBackground = Color(0xFFFFFFFF);
  static const Color highContrastText = Color(0xFF000000);
  static const Color highContrastPrimary = Color(0xFF0E3F38);
}
