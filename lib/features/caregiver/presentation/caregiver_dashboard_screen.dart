import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/services/secure_pin_service.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/features/authentication/services/auth_service.dart';
import 'package:dementia_care/shared/models/models.dart';
import 'package:dementia_care/shared/repositories/firestore_user_repository.dart';
import 'package:dementia_care/shared/widgets/non_diagnostic_notice.dart';
import 'package:dementia_care/shared/widgets/role_badge.dart';

/// Role-based dashboard shell for caregivers (Phase 2 linked patient management + Phase 5 tab shells).
class CaregiverDashboardScreen extends StatefulWidget {
  const CaregiverDashboardScreen({super.key, this.userRepository});

  final UserRepository? userRepository;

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
      plannedPhase: 'Patient linking active (Phase 2) • Memories in Phase 5',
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

  UserRepository? _resolveRepository(SessionController session) {
    if (widget.userRepository != null) return widget.userRepository;
    if (!session.isFirebaseReady) return null;
    try {
      return FirestoreUserRepository();
    } catch (_) {
      return null;
    }
  }

  Future<void> _openAddPatientDialog(SessionController session) async {
    final formKey = GlobalKey<FormState>();
    final fullNameController = TextEditingController();
    final preferredNameController = TextEditingController();
    final relationshipController = TextEditingController(text: 'Parent');
    final ageController = TextEditingController();
    final pinController = TextEditingController();
    final emergencyNameController = TextEditingController(
      text: session.currentUser?.displayName ?? '',
    );
    final emergencyPhoneController = TextEditingController(
      text: session.currentUser?.phoneNumber ?? '',
    );

    final created = await showDialog<PatientProvisioningResult>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Create & Link Patient'),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: fullNameController,
                    decoration: const InputDecoration(
                      labelText: 'Patient Full Name (Dummy/Test)',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) =>
                        v == null || v.trim().length < 2 ? 'Required' : null,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextFormField(
                    controller: preferredNameController,
                    decoration: const InputDecoration(
                      labelText: 'Preferred Name',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextFormField(
                    controller: relationshipController,
                    decoration: const InputDecoration(
                      labelText: 'Your Relationship (e.g. Daughter, Son)',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextFormField(
                    controller: ageController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Age (optional)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextFormField(
                    controller: pinController,
                    keyboardType: TextInputType.number,
                    maxLength: 4,
                    decoration: const InputDecoration(
                      labelText: '4-Digit Patient PIN',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) =>
                        v != null && SecurePinService.isValidPin(v)
                            ? null
                            : 'Enter 4 digits',
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextFormField(
                    controller: emergencyNameController,
                    decoration: const InputDecoration(
                      labelText: 'Emergency Contact Name',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextFormField(
                    controller: emergencyPhoneController,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Emergency Contact Phone',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (!(formKey.currentState?.validate() ?? false)) return;
                final result = await session.createAndLinkPatient(
                  fullName: fullNameController.text,
                  preferredName: preferredNameController.text,
                  pin: pinController.text,
                  relationship: relationshipController.text,
                  age: int.tryParse(ageController.text.trim()),
                  emergencyContactName:
                      emergencyNameController.text.trim().isEmpty
                          ? null
                          : emergencyNameController.text,
                  emergencyContactPhone:
                      emergencyPhoneController.text.trim().isEmpty
                          ? null
                          : emergencyPhoneController.text,
                );
                if (dialogContext.mounted) {
                  Navigator.of(dialogContext).pop(result);
                }
              },
              child: const Text('Create Patient'),
            ),
          ],
        );
      },
    );

    final pin = pinController.text;
    fullNameController.dispose();
    preferredNameController.dispose();
    relationshipController.dispose();
    ageController.dispose();
    pinController.dispose();
    emergencyNameController.dispose();
    emergencyPhoneController.dispose();

    if (created != null && mounted) {
      await _showProvisionedDialog(session, created, pin);
    } else if (session.errorMessage != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(session.errorMessage!)),
      );
    }
  }

  Future<void> _showProvisionedDialog(
    SessionController session,
    PatientProvisioningResult result,
    String pin,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Patient Linked Successfully'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Use these assisted setup details on ${result.patientProfile.preferredName}\'s phone:',
            ),
            const SizedBox(height: AppSpacing.sm),
            SelectableText('Login Email: ${result.patientLoginEmail}'),
            const SizedBox(height: 4),
            SelectableText('Assisted Passcode: ${result.assistedCredential}'),
            const SizedBox(height: 4),
            SelectableText('4-Digit PIN: $pin'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Done'),
          ),
          ElevatedButton(
            onPressed: () async {
              await session.pairProvisionedPatientOnThisDevice(
                provisioned: result,
                pin: pin,
              );
              if (dialogContext.mounted) {
                Navigator.of(dialogContext).pop();
              }
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'This device is now paired for ${result.patientProfile.preferredName}\'s PIN unlock.',
                    ),
                  ),
                );
              }
            },
            child: const Text('Pair This Device'),
          ),
        ],
      ),
    );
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
        title: const Text('Caregiver Hub'),
        actions: [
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
          if (_selectedIndex == 1) ...[
            const SizedBox(height: AppSpacing.md),
            ElevatedButton.icon(
              icon: const Icon(Icons.person_add_alt_1_rounded),
              label: const Text('Create & Link Patient Profile'),
              onPressed:
                  session.isBusy ? null : () => _openAddPatientDialog(session),
            ),
            const SizedBox(height: AppSpacing.md),
            if (user != null && repository != null)
              StreamBuilder<List<PatientProfile>>(
                stream: repository.watchPatientsForCaregiver(user.uid),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return Text('Could not load patients: ${snapshot.error}');
                  }
                  final patients = snapshot.data ?? const [];
                  if (patients.isEmpty) {
                    return const Card(
                      child: Padding(
                        padding: EdgeInsets.all(AppSpacing.md),
                        child: Text(
                          'No linked patients yet. Tap "Create & Link Patient Profile" above to add a dummy/test patient.',
                        ),
                      ),
                    );
                  }
                  return Column(
                    children: patients
                        .map(
                          (p) => Padding(
                            padding:
                                const EdgeInsets.only(bottom: AppSpacing.sm),
                            child: Card(
                              child: ListTile(
                                leading: const CircleAvatar(
                                  backgroundColor: AppColors.primarySoft,
                                  child: Icon(
                                    Icons.person_rounded,
                                    color: AppColors.primary,
                                  ),
                                ),
                                title: Text(p.fullName),
                                subtitle: Text(
                                  'Preferred: ${p.preferredName} • '
                                  'Daily limit: ${p.dailyActivityLimit} games',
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
