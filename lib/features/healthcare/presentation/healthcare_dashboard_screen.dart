import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/shared/models/models.dart';
import 'package:dementia_care/shared/repositories/firestore_user_repository.dart';
import 'package:dementia_care/shared/widgets/non_diagnostic_notice.dart';
import 'package:dementia_care/shared/widgets/role_badge.dart';

/// Role-based dashboard shell for authorized healthcare professionals.
class HealthcareDashboardScreen extends StatefulWidget {
  const HealthcareDashboardScreen({super.key, this.userRepository});

  final UserRepository? userRepository;

  @override
  State<HealthcareDashboardScreen> createState() =>
      _HealthcareDashboardScreenState();
}

class _HealthcareDashboardScreenState extends State<HealthcareDashboardScreen> {
  int _selectedIndex = 0;

  static const List<_HealthcareTabData> _tabs = [
    _HealthcareTabData(
      title: 'Assigned Patients',
      summary:
          'Access only patients explicitly assigned to your account. Review clinician-entered severity categories and local difficulty constraints.',
      plannedPhase: 'Assignment scope active (Phase 2) • Details in Phase 6',
      icon: Icons.assignment_ind_rounded,
    ),
    _HealthcareTabData(
      title: 'Clinical Notes & Limits',
      summary:
          'Enter structured clinical notes, clinician-verified severity category, and safe cognitive activity difficulty boundaries.',
      plannedPhase: 'Connected in Phase 6',
      icon: Icons.medical_services_rounded,
    ),
    _HealthcareTabData(
      title: 'Medical Reports',
      summary:
          'Upload and review authorized PDF and image medical reports organized by date.',
      plannedPhase: 'Connected in Phase 6',
      icon: Icons.description_rounded,
    ),
    _HealthcareTabData(
      title: 'Appointments & Contacts',
      summary:
          'Manage doctor profile details, upcoming appointments, reminders, and emergency contacts.',
      plannedPhase: 'Connected in Phase 6',
      icon: Icons.calendar_month_rounded,
    ),
  ];

  UserRepository? _resolveRepository(SessionController session) {
    if (widget.userRepository != null) return widget.userRepository;
    if (!session.isFirebaseReady) return null;
    try {
      return FirestoreUserRepository();
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final currentTab = _tabs[_selectedIndex];
    final textTheme = Theme.of(context).textTheme;
    final user = session.currentUser;
    final repository = _resolveRepository(session);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Healthcare Portal'),
        actions: [
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: RoleBadge(role: UserRole.healthcare),
          ),
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout_rounded),
            onPressed: () => session.signOut(),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          if (user != null) ...[
            Text(
              'Signed in as ${user.displayName}',
              style: textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: AppColors.warmAmberSoft,
                        child: Icon(currentTab.icon, color: AppColors.warmAmber),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(currentTab.title, style: textTheme.titleLarge),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(currentTab.summary, style: textTheme.bodyLarge),
                  const SizedBox(height: AppSpacing.sm),
                  Chip(
                    label: Text(currentTab.plannedPhase),
                    backgroundColor: AppColors.secondarySoft,
                  ),
                ],
              ),
            ),
          ),
          if (_selectedIndex == 0 && user != null && repository != null) ...[
            const SizedBox(height: AppSpacing.md),
            StreamBuilder<List<PatientProfile>>(
              stream: repository.watchPatientsForHealthcare(user.uid),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Text('Could not load assigned patients: ${snapshot.error}');
                }
                final patients = snapshot.data ?? const [];
                if (patients.isEmpty) {
                  return const Card(
                    child: Padding(
                      padding: EdgeInsets.all(AppSpacing.md),
                      child: Text(
                        'No patients assigned to your healthcare account yet.',
                      ),
                    ),
                  );
                }
                return Column(
                  children: patients
                      .map(
                        (p) => Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                          child: Card(
                            child: ListTile(
                              leading: const CircleAvatar(
                                backgroundColor: AppColors.warmAmberSoft,
                                child: Icon(
                                  Icons.assignment_ind_rounded,
                                  color: AppColors.warmAmber,
                                ),
                              ),
                              title: Text(p.fullName),
                              subtitle: Text(
                                'Max game difficulty: ${p.maxAllowedDifficulty}',
                              ),
                            ),
                          ),
                        ),
                      )
                      .toList(),
                );
              },
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          const NonDiagnosticNotice(
            message:
                'Only assigned patients are visible. Game engagement data is observational and never replaces clinical diagnosis.',
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() => _selectedIndex = index);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.assignment_ind_outlined),
            selectedIcon: Icon(Icons.assignment_ind_rounded),
            label: 'Patients',
          ),
          NavigationDestination(
            icon: Icon(Icons.medical_services_outlined),
            selectedIcon: Icon(Icons.medical_services_rounded),
            label: 'Clinical',
          ),
          NavigationDestination(
            icon: Icon(Icons.description_outlined),
            selectedIcon: Icon(Icons.description_rounded),
            label: 'Reports',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month_rounded),
            label: 'Visits',
          ),
        ],
      ),
    );
  }
}

class _HealthcareTabData {
  const _HealthcareTabData({
    required this.title,
    required this.summary,
    required this.plannedPhase,
    required this.icon,
  });

  final String title;
  final String summary;
  final String plannedPhase;
  final IconData icon;
}
