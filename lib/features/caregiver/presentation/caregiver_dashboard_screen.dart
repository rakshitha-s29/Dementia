import 'package:dementia_care/shared/widgets/dark_mode_toggle.dart';
import 'package:dementia_care/features/assistant/presentation/assistant_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/services/push_notification_service.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/features/caregiver/data/caregiver_repository.dart';
import 'package:dementia_care/shared/widgets/hub_ui.dart';
import 'package:dementia_care/features/caregiver/presentation/tabs/activities_tab.dart';
import 'package:dementia_care/features/caregiver/presentation/tabs/overview_tab.dart';
import 'package:dementia_care/features/caregiver/presentation/tabs/patients_tab.dart';
import 'package:dementia_care/features/caregiver/presentation/tabs/schedule_tab.dart';
import 'package:dementia_care/features/safe_zone/presentation/safe_zone_tab.dart';
import 'package:dementia_care/shared/models/models.dart';
import 'package:dementia_care/shared/widgets/role_badge.dart';

/// Caregiver hub: alerts, linked patients, activities, schedules, safe zone.
class CaregiverDashboardScreen extends StatefulWidget {
  const CaregiverDashboardScreen({super.key, this.clock});

  /// Optional clock override for tests.
  final DateTime Function()? clock;

  @override
  State<CaregiverDashboardScreen> createState() => _CaregiverDashboardScreenState();
}

class _CaregiverDashboardScreenState extends State<CaregiverDashboardScreen> {
  int _tab = 0;
  String? _selectedPatientId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final uid = context.read<SessionController>().currentUser?.uid;
      final push = context.read<PushNotificationService?>();
      if (uid != null) push?.registerDevice(uid);
    });
  }

  PatientProfile? _selected(List<PatientProfile>? patients) {
    if (patients == null || patients.isEmpty) return null;
    return patients.firstWhere(
      (p) => p.patientId == _selectedPatientId,
      orElse: () => patients.first,
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final repo = context.watch<CaregiverRepository?>();
    final user = session.currentUser;
    final uid = user?.uid ?? '';

    Widget shell(List<PatientProfile>? patients, int unread) {
      final selected = _selected(patients);
      return Scaffold(
        appBar: AppBar(
          title: const Text('Caregiver Hub'),
          actions: [
            const DarkModeButton(),
            IconButton(
              tooltip: unread == 0 ? 'Alerts' : '$unread new alerts',
              icon: Badge(
                isLabelVisible: unread > 0,
                label: Text('$unread'),
                child: const Icon(Icons.notifications_rounded),
              ),
              onPressed: () => setState(() => _tab = 0),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: RoleBadge(role: UserRole.caregiver),
            ),
            IconButton(
              tooltip: 'Sign out',
              icon: const Icon(Icons.logout_rounded),
              onPressed: () => session.signOut(),
            ),
          ],
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Header(
              userName: user?.displayName,
              patients: patients,
              selected: selected,
              onSelect: (id) => setState(() => _selectedPatientId = id),
            ),
            Expanded(child: _buildTab(patients, selected, uid)),
          ],
        ),
        floatingActionButton: selected == null ? null : AskSmritiButton(patient: selected),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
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

    if (repo == null || user == null) return shell(repo == null ? const [] : null, 0);

    return KeyedStreamBuilder<List<PatientProfile>>(
      streamKey: uid,
      create: () => repo.watchPatients(uid),
      builder: (context, patientSnap) => KeyedStreamBuilder<List<AppNotification>>(
        streamKey: uid,
        create: () => repo.watchNotifications(uid),
        builder: (context, alertSnap) => shell(
          patientSnap.data,
          (alertSnap.data ?? const <AppNotification>[]).where((n) => !n.isRead).length,
        ),
      ),
    );
  }

  Widget _buildTab(List<PatientProfile>? patients, PatientProfile? selected, String uid) {
    Widget needsPatient(Widget Function(PatientProfile p) build) => selected == null
        ? const Padding(
            padding: EdgeInsets.all(AppSpacing.md),
            child: EmptyHint('Create or link a patient in the Patients tab first.'),
          )
        : build(selected);

    return switch (_tab) {
      0 => OverviewTab(caregiverUid: uid, patient: selected, clock: widget.clock),
      1 => PatientsTab(
          patients: patients,
          selected: selected,
          onSelect: (id) => setState(() => _selectedPatientId = id),
        ),
      2 => needsPatient((p) => ActivitiesTab(key: ValueKey('act_${p.patientId}'), patient: p)),
      3 => needsPatient((p) => ScheduleTab(key: ValueKey('sch_${p.patientId}'), patient: p, clock: widget.clock)),
      _ => needsPatient((p) => SafeZoneTab(key: ValueKey('sz_${p.patientId}'), patient: p, clock: widget.clock)),
    };
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.userName,
    required this.patients,
    required this.selected,
    required this.onSelect,
  });

  final String? userName;
  final List<PatientProfile>? patients;
  final PatientProfile? selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final list = patients ?? const <PatientProfile>[];
    return Material(
      color: AppColors.secondarySoft,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.sm),
        child: Row(
          children: [
            Expanded(
              child: Text(
                userName != null ? 'Signed in as $userName' : 'Caregiver',
                style: textTheme.titleMedium,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (list.length > 1)
              DropdownButton<String>(
                value: selected?.patientId,
                underline: const SizedBox.shrink(),
                items: [
                  for (final p in list) DropdownMenuItem(value: p.patientId, child: Text(p.preferredName)),
                ],
                onChanged: (id) {
                  if (id != null) onSelect(id);
                },
              )
            else if (selected != null)
              Chip(
                avatar: const Icon(Icons.person_rounded, size: 18),
                label: Text(selected!.preferredName),
              ),
          ],
        ),
      ),
    );
  }
}
