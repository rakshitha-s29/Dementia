/// Centralized Cloud Firestore collection names used across all SmritiCare modules.
class FirestoreCollections {
  FirestoreCollections._();

  static const String users = 'users';
  static const String patients = 'patients';
  static const String caregiverLinks = 'caregiverLinks';
  static const String healthcareAssignments = 'healthcareAssignments';

  static const String memoryAlbums = 'memoryAlbums';
  static const String memories = 'memories';
  static const String familiarPeople = 'familiarPeople';
  static const String journalEntries = 'journalEntries';

  static const String schedules = 'schedules';
  static const String reminders = 'reminders';
  static const String cognitiveGames = 'cognitiveGames';
  static const String gameSessions = 'gameSessions';

  static const String aiRecommendations = 'aiRecommendations';
  static const String caregiverFeedback = 'caregiverFeedback';
  static const String safeZone = 'safeZone';
  static const String locationEvents = 'locationEvents';

  /// Movement trail points from the patient's phone (kept for the live map).
  static const String locationTrail = 'locationTrail';

  /// Latest location + sharing consent, written only by the patient's phone.
  static const String patientLocations = 'patientLocations';

  static const String doctors = 'doctors';
  static const String appointments = 'appointments';
  static const String medicalReports = 'medicalReports';
  static const String notifications = 'notifications';

  /// Patient sign-in email + passcode, readable only by linked caregivers.
  static const String patientLogins = 'patientLogins';

  /// One sleep-and-activity summary per patient per day, from the patient's
  /// phone (Health Connect). `{patientId}_{yyyy-MM-dd}`.
  static const String healthDaily = 'healthDaily';

  /// A caregiver's report on one week, `{patientId}_{monday yyyy-MM-dd}`.
  /// Assigned doctors read it only once it is shared with them.
  static const String weeklyReports = 'weeklyReports';
}
