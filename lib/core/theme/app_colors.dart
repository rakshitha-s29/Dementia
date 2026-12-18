import 'package:material_ui/material_ui.dart';

/// Warm, calm, high-contrast color palette designed for elderly readability.
///
/// Every colour has a light and a dark value. [dark] is set by the app from
/// the Dark Mode setting before the tree builds, so screens that read these
/// colours follow it without a theme lookup.
class AppColors {
  AppColors._();

  /// True while the app shows its dark theme.
  static bool dark = false;

  static Color _pick(int light, int darkValue) => Color(dark ? darkValue : light);

  // Primary calm sage-teal
  static Color get primary => _pick(0xFF23645A, 0xFF7CC8B8);
  static Color get primarySoft => _pick(0xFFE1F0EC, 0xFF1D3A34);
  static Color get onPrimary => _pick(0xFFFFFFFF, 0xFF06231E);

  // Secondary warm slate-blue (used for caregiver/healthcare clarity)
  static Color get secondary => _pick(0xFF2E5A78, 0xFF93BEDD);
  static Color get secondarySoft => _pick(0xFFE3EEF5, 0xFF1C2F3D);

  // Warm cream surfaces (avoids sterile clinical white glare); dark mode uses
  // soft charcoal rather than pure black, which is easier on older eyes.
  static Color get background => _pick(0xFFFAF7F2, 0xFF121614);
  static Color get surface => _pick(0xFFFFFFFF, 0xFF1C211F);
  static Color get surfaceMuted => _pick(0xFFF1ECE3, 0xFF262C29);

  // High-contrast text colors
  static Color get textPrimary => _pick(0xFF1A2226, 0xFFE9EEEC);
  static Color get textSecondary => _pick(0xFF4B5960, 0xFFB2BDB9);

  // Borders and dividers
  static Color get border => _pick(0xFFD5CFC4, 0xFF3B4441);

  // Semantic accents
  static Color get warmAmber => _pick(0xFFB45309, 0xFFF3B562);
  static Color get warmAmberSoft => _pick(0xFFFEF3C7, 0xFF3A2A12);
  static Color get gentleCoral => _pick(0xFFB83B3B, 0xFFF28E8E);
  static Color get gentleCoralSoft => _pick(0xFFFDE8E8, 0xFF3D1F1F);
  static Color get calmSuccess => _pick(0xFF1F6E43, 0xFF72D29C);
  static Color get calmSuccessSoft => _pick(0xFFE2F5EA, 0xFF16301F);

  // Sleep traffic light: green, yellow, orange, red. Always shown with an icon
  // and words too, so the level never depends on colour alone.
  //
  // Use these for icons, bars, borders and tints only — never for text. They
  // reach at least 3:1 on the cream background (enough for graphics); words
  // next to them use [textPrimary].
  static Color get sleepGreen => _pick(0xFF15803D, 0xFF4ADE80);
  static Color get sleepYellow => _pick(0xFF9A7400, 0xFFFACC15);
  static Color get sleepOrange => _pick(0xFFE0610E, 0xFFFB923C);
  static Color get sleepRed => _pick(0xFFC62828, 0xFFF87171);

  // High-contrast mode overrides
  static Color get highContrastBackground => _pick(0xFFFFFFFF, 0xFF000000);
  static Color get highContrastText => _pick(0xFF000000, 0xFFFFFFFF);
  static Color get highContrastPrimary => _pick(0xFF0E3F38, 0xFF9FE3D4);

  /// [color] nudged just enough to stand out on [background] (default:
  /// [surface]) with at least [minContrast]:1 — darker in light mode, lighter
  /// in dark mode. Used for fixed "real world" colours such as the game
  /// pictures (a brown tea cup, a yellow key) so they stay visible in both
  /// themes. Colours that already pass are returned unchanged.
  static Color readableOn(Color color, {Color? background, double minContrast = 3.0}) {
    final bg = background ?? surface;
    final target = dark ? const Color(0xFFFFFFFF) : const Color(0xFF000000);
    var result = color;
    for (var t = 0.1; contrast(result, bg) < minContrast && t <= 1.0; t += 0.1) {
      result = Color.lerp(color, target, t)!;
    }
    return result;
  }

  /// WCAG contrast ratio between two colours (1 to 21).
  static double contrast(Color a, Color b) {
    final la = a.computeLuminance();
    final lb = b.computeLuminance();
    final hi = la > lb ? la : lb;
    final lo = la > lb ? lb : la;
    return (hi + 0.05) / (lo + 0.05);
  }
}
