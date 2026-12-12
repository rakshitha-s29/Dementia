import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/shared/models/user_role.dart';
import 'package:dementia_care/shared/widgets/non_diagnostic_notice.dart';
import 'package:dementia_care/shared/widgets/role_badge.dart';

/// Role-based dashboard shell for caregivers (Phase 1 foundation).
class CaregiverDashboardScreen extends StatefulWidget {
  const CaregiverDashboardScreen({super.key});

  @override
  State<CaregiverDashboardScreen> createState() =>
      _CaregiverDashboardScreenState();
}

class _CaregiverDashboardScreenState extends State<CaregiverDashboardScreen> {
  int _selectedIndex = 0;

  static const List<_CaregiverTabData> _tabs = [
    _CaregiverTabData(
      title: 'Caregiver Overview',
      summary:
          'Monitor linked patient activity completion, missed reminders, and safety alerts.',
      plannedPhase: 'Connected in Phase 5 & Phase 9',
      icon: Icons.dashboard_rounded,
    ),
    _CaregiverTabData(
      title: 'Patients & Memories',
      summary:
          'Manage linked patient profiles, Memory Lane albums, and My People contacts.',
      plannedPhase: 'Connected in Phase 2 & Phase 5',
      icon: Icons.group_rounded,
    ),
    _CaregiverTabData(
      title: 'Activities & AI',
      summary:
          'Assign cognitive games, configure daily limits, review scores, and inspect Gemini recommendations.',
      plannedPhase: 'Connected in Phase 4, Phase 5 & Phase 7',
      icon: Icons.psychology_rounded,
    ),
    _CaregiverTabData(
      title: 'Schedules',
      summary:
          'Create daily schedules, configure audio reminders, and track missed activities.',
      plannedPhase: 'Connected in Phase 5',
      icon: Icons.event_note_rounded,
    ),
    _CaregiverTabData(
      title: 'Safe Zone',
      summary:
          'Define a phone-based geofence boundary, radius, and boundary alerts.',
      plannedPhase: 'Connected in Phase 8',
      icon: Icons.location_on_rounded,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final currentTab = _tabs[_selectedIndex];
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Caregiver Hub'),
        actions: [
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: RoleBadge(role: UserRole.caregiver),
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
                        backgroundColor: AppColors.secondarySoft,
                        child: Icon(currentTab.icon, color: AppColors.secondary),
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
                    backgroundColor: AppColors.primarySoft,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          const NonDiagnosticNotice(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() => _selectedIndex = index);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard_rounded),
            label: 'Overview',
          ),
          NavigationDestination(
            icon: Icon(Icons.group_outlined),
            selectedIcon: Icon(Icons.group_rounded),
            label: 'Patients',
          ),
          NavigationDestination(
            icon: Icon(Icons.psychology_outlined),
            selectedIcon: Icon(Icons.psychology_rounded),
            label: 'Activities',
          ),
          NavigationDestination(
            icon: Icon(Icons.event_note_outlined),
            selectedIcon: Icon(Icons.event_note_rounded),
            label: 'Schedule',
          ),
          NavigationDestination(
            icon: Icon(Icons.location_on_outlined),
            selectedIcon: Icon(Icons.location_on_rounded),
            label: 'Safe Zone',
          ),
        ],
      ),
    );
  }
}

class _CaregiverTabData {
  const _CaregiverTabData({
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
