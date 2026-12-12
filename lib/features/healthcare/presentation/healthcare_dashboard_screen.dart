import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/shared/models/user_role.dart';
import 'package:dementia_care/shared/widgets/non_diagnostic_notice.dart';
import 'package:dementia_care/shared/widgets/role_badge.dart';

/// Role-based dashboard shell for authorized healthcare professionals.
class HealthcareDashboardScreen extends StatefulWidget {
  const HealthcareDashboardScreen({super.key});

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
      plannedPhase: 'Connected in Phase 2 & Phase 6',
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

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final currentTab = _tabs[_selectedIndex];
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Healthcare Portal'),
        actions: [
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: RoleBadge(role: UserRole.healthcare),
          ),
          IconButton(
            tooltip: 'Switch role',
            icon: const Icon(Icons.logout_rounded),
            onPressed: session.signOut,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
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
