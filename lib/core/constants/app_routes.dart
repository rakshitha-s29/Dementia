/// Named route paths used across the role-based router.
class AppRoutes {
  AppRoutes._();

  static const String roleEntry = '/auth';
  static const String patientAuth = '/auth/patient';
  static const String caregiverAuth = '/auth/caregiver';
  static const String healthcareAuth = '/auth/healthcare';

  // Patient module routes
  static const String patientDashboard = '/patient';
  static const String memoryLane = '/patient/memory-lane';
  static const String myPeople = '/patient/my-people';
  static const String myJournal = '/patient/my-journal';
  static const String cognitiveGames = '/patient/cognitive-games';
  static const String patientSchedule = '/patient/schedule';
  static const String patientReminders = '/patient/reminders';
  static const String patientProfile = '/patient/profile';
  static const String emergencyHelp = '/patient/help';

  // Caregiver module routes
  static const String caregiverDashboard = '/caregiver';

  // Healthcare module routes
  static const String healthcareDashboard = '/healthcare';
}
