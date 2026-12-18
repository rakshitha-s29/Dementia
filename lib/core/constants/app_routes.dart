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
  static const String gamePlay = '/patient/cognitive-games/play/:gameId';
  static const String patientSchedule = '/patient/schedule';
  static const String patientReminders = '/patient/reminders';
  static const String patientProfile = '/patient/profile';
  static const String emergencyHelp = '/patient/help';

  // Caregiver module routes
  static const String caregiverDashboard = '/caregiver';
  static const String caregiverMemories = '/caregiver/patients/:patientId/memories';
  static const String caregiverPeople = '/caregiver/patients/:patientId/people';
  static const String caregiverReports = '/caregiver/patients/:patientId/reports';
  static const String caregiverAppointments = '/caregiver/patients/:patientId/appointments';
  static const String caregiverActivityReports = '/caregiver/patients/:patientId/activity-reports';
  static const String caregiverWeeklyReports = '/caregiver/patients/:patientId/weekly-reports';

  // Healthcare module routes
  static const String healthcareDashboard = '/healthcare';
  static const String healthcarePatient = '/healthcare/patients/:patientId';
  static const String healthcareReports = '/healthcare/patients/:patientId/reports';
  static const String healthcareAppointments = '/healthcare/patients/:patientId/appointments';
  static const String healthcareWeeklyReports = '/healthcare/patients/:patientId/weekly-reports';

  static String caregiverMemoriesPath(String patientId) => '/caregiver/patients/$patientId/memories';
  static String caregiverPeoplePath(String patientId) => '/caregiver/patients/$patientId/people';
  static String caregiverReportsPath(String patientId) => '/caregiver/patients/$patientId/reports';
  static String caregiverAppointmentsPath(String patientId) => '/caregiver/patients/$patientId/appointments';
  static String caregiverActivityReportsPath(String patientId, String name) =>
      '/caregiver/patients/$patientId/activity-reports?name=${Uri.encodeQueryComponent(name)}';
  static String caregiverWeeklyReportsPath(String patientId, String name) =>
      '/caregiver/patients/$patientId/weekly-reports?name=${Uri.encodeQueryComponent(name)}';
  static String healthcareWeeklyReportsPath(String patientId, String name) =>
      '/healthcare/patients/$patientId/weekly-reports?name=${Uri.encodeQueryComponent(name)}';
  static String healthcarePatientPath(String patientId) => '/healthcare/patients/$patientId';
  static String healthcareReportsPath(String patientId) => '/healthcare/patients/$patientId/reports';
  static String healthcareAppointmentsPath(String patientId) => '/healthcare/patients/$patientId/appointments';

  /// Location for a specific game at a requested difficulty level.
  static String gamePlayPath(String gameId, Enum level) => '/patient/cognitive-games/play/$gameId?level=${level.name}';
}
