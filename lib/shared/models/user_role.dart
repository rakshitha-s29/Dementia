import 'package:dementia_care/core/constants/app_routes.dart';

/// User roles supported within the single unified application.
enum UserRole {
  patient,
  caregiver,
  healthcare;

  String get displayName {
    switch (this) {
      case UserRole.patient:
        return 'Patient';
      case UserRole.caregiver:
        return 'Caregiver';
      case UserRole.healthcare:
        return 'Healthcare Professional';
    }
  }

  String get subtitle {
    switch (this) {
      case UserRole.patient:
        return 'Memories, people, daily reminders & gentle games';
      case UserRole.caregiver:
        return 'Manage memories, schedules, safe zone & activity reports';
      case UserRole.healthcare:
        return 'Assigned patient records, appointments & medical reports';
    }
  }

  String get firestoreValue => name;

  static UserRole? fromValue(String? value) {
    if (value == null) return null;
    for (final role in UserRole.values) {
      if (role.name == value) {
        return role;
      }
    }
    return null;
  }

  String get homeRoute {
    switch (this) {
      case UserRole.patient:
        return AppRoutes.patientDashboard;
      case UserRole.caregiver:
        return AppRoutes.caregiverDashboard;
      case UserRole.healthcare:
        return AppRoutes.healthcareDashboard;
    }
  }
}
