import 'package:go_router/go_router.dart';
import 'package:dementia_care/core/constants/app_routes.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/features/authentication/presentation/caregiver_auth_screen.dart';
import 'package:dementia_care/features/authentication/presentation/healthcare_auth_screen.dart';
import 'package:dementia_care/features/authentication/presentation/patient_unlock_screen.dart';
import 'package:dementia_care/features/authentication/presentation/role_entry_screen.dart';
import 'package:dementia_care/features/appointments/presentation/appointments_screen.dart';
import 'package:dementia_care/features/caregiver/presentation/caregiver_dashboard_screen.dart';
import 'package:dementia_care/features/caregiver/presentation/memory_curation_screen.dart';
import 'package:dementia_care/features/caregiver/presentation/people_curation_screen.dart';
import 'package:dementia_care/features/cognitive_games/presentation/cognitive_games_screen.dart';
import 'package:dementia_care/features/cognitive_games/presentation/game_play_screen.dart';
import 'package:dementia_care/features/emergency_help/presentation/emergency_help_screen.dart';
import 'package:dementia_care/features/healthcare/presentation/healthcare_dashboard_screen.dart';
import 'package:dementia_care/features/healthcare/presentation/patient_clinical_screen.dart';
import 'package:dementia_care/features/medical_reports/presentation/medical_reports_screen.dart';
import 'package:dementia_care/features/memory_lane/presentation/memory_lane_screen.dart';
import 'package:dementia_care/features/my_journal/presentation/my_journal_screen.dart';
import 'package:dementia_care/features/my_people/presentation/my_people_screen.dart';
import 'package:dementia_care/features/patient/presentation/patient_dashboard_screen.dart';
import 'package:dementia_care/features/reports/presentation/reports_screen.dart';
import 'package:dementia_care/features/weekly_reports/presentation/weekly_reports_screen.dart';
import 'package:dementia_care/features/profile/presentation/patient_profile_screen.dart';
import 'package:dementia_care/features/reminders/presentation/reminders_screen.dart';
import 'package:dementia_care/features/schedule/presentation/daily_schedule_screen.dart';
import 'package:dementia_care/shared/models/models.dart';

/// Builds the role-guarded application router.
class AppRouter {
  AppRouter._();

  static GoRouter create(SessionController session) {
    return GoRouter(
      initialLocation: AppRoutes.roleEntry,
      refreshListenable: session,
      redirect: (context, state) {
        final role = session.activeRole;
        final location = state.matchedLocation;
        final isAuthRoute = location.startsWith(AppRoutes.roleEntry);

        if (role == null) {
          return isAuthRoute ? null : AppRoutes.roleEntry;
        }

        if (isAuthRoute) {
          return role.homeRoute;
        }

        final isPatientRoute = location.startsWith(AppRoutes.patientDashboard);
        final isCaregiverRoute = location.startsWith(AppRoutes.caregiverDashboard);
        final isHealthcareRoute = location.startsWith(AppRoutes.healthcareDashboard);

        if (role == UserRole.patient && !isPatientRoute) {
          return UserRole.patient.homeRoute;
        }
        if (role == UserRole.caregiver && !isCaregiverRoute) {
          return UserRole.caregiver.homeRoute;
        }
        if (role == UserRole.healthcare && !isHealthcareRoute) {
          return UserRole.healthcare.homeRoute;
        }

        return null;
      },
      routes: [
        GoRoute(
          path: AppRoutes.roleEntry,
          builder: (context, state) => const RoleEntryScreen(),
        ),
        GoRoute(
          path: AppRoutes.patientAuth,
          builder: (context, state) => const PatientUnlockScreen(),
        ),
        GoRoute(
          path: AppRoutes.caregiverAuth,
          builder: (context, state) => const CaregiverAuthScreen(),
        ),
        GoRoute(
          path: AppRoutes.healthcareAuth,
          builder: (context, state) => const HealthcareAuthScreen(),
        ),
        GoRoute(
          path: AppRoutes.patientDashboard,
          builder: (context, state) => const PatientDashboardScreen(),
        ),
        GoRoute(
          path: AppRoutes.memoryLane,
          builder: (context, state) => const MemoryLaneScreen(),
        ),
        GoRoute(
          path: AppRoutes.myPeople,
          builder: (context, state) => const MyPeopleScreen(),
        ),
        GoRoute(
          path: AppRoutes.myJournal,
          builder: (context, state) => const MyJournalScreen(),
        ),
        GoRoute(
          path: AppRoutes.cognitiveGames,
          builder: (context, state) => const CognitiveGamesScreen(),
        ),
        GoRoute(
          path: AppRoutes.gamePlay,
          builder: (context, state) => GamePlayScreen(
            gameId: state.pathParameters['gameId'] ?? '',
            requestedDifficulty: DifficultyLevel.fromValue(state.uri.queryParameters['level']),
          ),
        ),
        GoRoute(
          path: AppRoutes.patientSchedule,
          builder: (context, state) => const DailyScheduleScreen(),
        ),
        GoRoute(
          path: AppRoutes.patientReminders,
          builder: (context, state) => const RemindersScreen(),
        ),
        GoRoute(
          path: AppRoutes.patientProfile,
          builder: (context, state) => const PatientProfileScreen(),
        ),
        GoRoute(
          path: AppRoutes.emergencyHelp,
          builder: (context, state) => const EmergencyHelpScreen(),
        ),
        GoRoute(
          path: AppRoutes.caregiverDashboard,
          builder: (context, state) => const CaregiverDashboardScreen(),
        ),
        GoRoute(
          path: AppRoutes.caregiverMemories,
          builder: (context, state) => MemoryCurationScreen(patientId: state.pathParameters['patientId'] ?? ''),
        ),
        GoRoute(
          path: AppRoutes.caregiverPeople,
          builder: (context, state) => PeopleCurationScreen(patientId: state.pathParameters['patientId'] ?? ''),
        ),
        GoRoute(
          path: AppRoutes.caregiverReports,
          builder: (context, state) => MedicalReportsScreen(patientId: state.pathParameters['patientId'] ?? ''),
        ),
        GoRoute(
          path: AppRoutes.caregiverActivityReports,
          builder: (context, state) => ReportsScreen(
            patientId: state.pathParameters['patientId'] ?? '',
            patientName: state.uri.queryParameters['name'],
          ),
        ),
        GoRoute(
          path: AppRoutes.caregiverWeeklyReports,
          builder: (context, state) => WeeklyReportsScreen(
            patientId: state.pathParameters['patientId'] ?? '',
            patientName: state.uri.queryParameters['name'],
          ),
        ),
        GoRoute(
          path: AppRoutes.healthcareWeeklyReports,
          builder: (context, state) => WeeklyReportsScreen(
            patientId: state.pathParameters['patientId'] ?? '',
            patientName: state.uri.queryParameters['name'],
            forDoctor: true,
          ),
        ),
        GoRoute(
          path: AppRoutes.caregiverAppointments,
          builder: (context, state) => AppointmentsScreen(patientId: state.pathParameters['patientId'] ?? ''),
        ),
        GoRoute(
          path: AppRoutes.healthcareDashboard,
          builder: (context, state) => const HealthcareDashboardScreen(),
        ),
        GoRoute(
          path: AppRoutes.healthcarePatient,
          builder: (context, state) => PatientClinicalScreen(patientId: state.pathParameters['patientId'] ?? ''),
        ),
        GoRoute(
          path: AppRoutes.healthcareReports,
          builder: (context, state) => MedicalReportsScreen(patientId: state.pathParameters['patientId'] ?? ''),
        ),
        GoRoute(
          path: AppRoutes.healthcareAppointments,
          builder: (context, state) => AppointmentsScreen(patientId: state.pathParameters['patientId'] ?? ''),
        ),
      ],
    );
  }
}
