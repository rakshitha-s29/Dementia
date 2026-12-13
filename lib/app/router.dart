import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:dementia_care/core/constants/app_routes.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/features/authentication/presentation/caregiver_auth_screen.dart';
import 'package:dementia_care/features/authentication/presentation/healthcare_auth_screen.dart';
import 'package:dementia_care/features/authentication/presentation/patient_pin_unlock_screen.dart';
import 'package:dementia_care/features/authentication/presentation/role_entry_screen.dart';
import 'package:dementia_care/features/caregiver/presentation/caregiver_dashboard_screen.dart';
import 'package:dementia_care/features/healthcare/presentation/healthcare_dashboard_screen.dart';
import 'package:dementia_care/features/patient/presentation/patient_dashboard_screen.dart';
import 'package:dementia_care/shared/models/user_role.dart';
import 'package:dementia_care/shared/widgets/placeholder_feature_screen.dart';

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
        final isCaregiverRoute =
            location.startsWith(AppRoutes.caregiverDashboard);
        final isHealthcareRoute =
            location.startsWith(AppRoutes.healthcareDashboard);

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
          builder: (context, state) => const PatientPinUnlockScreen(),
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
          builder: (context, state) => const PlaceholderFeatureScreen(
            title: 'Memory Lane',
            icon: Icons.photo_album_rounded,
            description:
                'Caregiver-approved family photo albums, life stories, and gentle memory prompts.',
            plannedPhase: 'Planned for Phase 3 (Member 1)',
          ),
        ),
        GoRoute(
          path: AppRoutes.myPeople,
          builder: (context, state) => const PlaceholderFeatureScreen(
            title: 'My People',
            icon: Icons.people_alt_rounded,
            description:
                'Large photographs of familiar family members and friends with optional audio introductions.',
            plannedPhase: 'Planned for Phase 3 (Member 1)',
          ),
        ),
        GoRoute(
          path: AppRoutes.myJournal,
          builder: (context, state) => const PlaceholderFeatureScreen(
            title: 'My Journal',
            icon: Icons.book_rounded,
            description:
                'Personal chronological timeline for text thoughts, photos, and voice notes.',
            plannedPhase: 'Planned for Phase 3 (Member 1)',
          ),
        ),
        GoRoute(
          path: AppRoutes.cognitiveGames,
          builder: (context, state) => const PlaceholderFeatureScreen(
            title: 'Cognitive Games',
            icon: Icons.extension_rounded,
            description:
                'Matching Cards, Find the Difference, and Sequence & Remember with adaptive difficulty.',
            plannedPhase: 'Planned for Phase 4 & 7 (Member 3)',
          ),
        ),
        GoRoute(
          path: AppRoutes.patientSchedule,
          builder: (context, state) => const PlaceholderFeatureScreen(
            title: 'Daily Schedule',
            icon: Icons.calendar_today_rounded,
            description:
                'Today’s activities with simple options to acknowledge, postpone, or request help.',
            plannedPhase: 'Planned for Phase 3 (Member 1)',
          ),
        ),
        GoRoute(
          path: AppRoutes.patientReminders,
          builder: (context, state) => const PlaceholderFeatureScreen(
            title: 'Reminders',
            icon: Icons.notifications_active_rounded,
            description:
                'Gentle visual and audio reminders for upcoming daily tasks.',
            plannedPhase: 'Planned for Phase 3 (Member 1)',
          ),
        ),
        GoRoute(
          path: AppRoutes.patientProfile,
          builder: (context, state) => const PlaceholderFeatureScreen(
            title: 'Profile & Accessibility',
            icon: Icons.person_rounded,
            description:
                'Manage text size, high-contrast display, speech assistance, and language.',
            plannedPhase: 'Planned for Phase 3 & 9 (Member 1)',
          ),
        ),
        GoRoute(
          path: AppRoutes.emergencyHelp,
          builder: (context, state) => const PlaceholderFeatureScreen(
            title: 'Help & Emergency Contact',
            icon: Icons.phone_in_talk_rounded,
            description:
                'One-tap access to your designated caregiver and healthcare emergency contacts.',
            plannedPhase: 'Planned for Phase 3 & 6',
          ),
        ),
        GoRoute(
          path: AppRoutes.caregiverDashboard,
          builder: (context, state) => const CaregiverDashboardScreen(),
        ),
        GoRoute(
          path: AppRoutes.healthcareDashboard,
          builder: (context, state) => const HealthcareDashboardScreen(),
        ),
      ],
    );
  }
}
