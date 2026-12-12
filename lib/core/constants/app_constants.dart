/// Application-wide non-sensitive configuration constants.
class AppConstants {
  AppConstants._();

  static const String appName = 'SmritiCare';
  static const String appTagline = 'Memory Assistance & Cognitive Engagement';

  static const String nonDiagnosticDisclaimer =
      'Cognitive games are designed for daily engagement and activity tracking only. '
      'They do not diagnose, treat, or cure dementia.';

  /// Minimum interactive touch target size in logical pixels for elderly accessibility.
  static const double minPatientTouchTarget = 56.0;
}
