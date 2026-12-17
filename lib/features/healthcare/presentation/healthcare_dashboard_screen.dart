import 'package:go_router/go_router.dart';
import 'package:dementia_care/shared/widgets/dark_mode_toggle.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/constants/app_routes.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/features/appointments/presentation/appointments_screen.dart';
import 'package:dementia_care/features/healthcare/data/healthcare_repository.dart';
import 'package:dementia_care/shared/models/models.dart';
import 'package:dementia_care/shared/widgets/hub_ui.dart';
import 'package:dementia_care/shared/widgets/input_rules.dart';
import 'package:dementia_care/shared/widgets/non_diagnostic_notice.dart';
import 'package:dementia_care/shared/widgets/role_badge.dart';
import 'package:dementia_care/shared/widgets/text_controllers_scope.dart';

/// Healthcare portal: assigned patients, appointments, and the doctor's profile.
class HealthcareDashboardScreen extends StatefulWidget {
  const HealthcareDashboardScreen({super.key, this.clock});

  final DateTime Function()? clock;

  @override
  State<HealthcareDashboardScreen> createState() => _HealthcareDashboardScreenState();
}

class _HealthcareDashboardScreenState extends State<HealthcareDashboardScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final repo = context.watch<HealthcareRepository?>();
    final user = session.currentUser;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Healthcare Portal'),
        actions: [
          const DarkModeButton(),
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
          Material(
            color: AppColors.secondarySoft,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
              // The role badge lives here: it doesn't fit in a phone's app bar.
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      user != null ? 'Signed in as ${user.displayName}' : 'Healthcare professional',
                      style: Theme.of(context).textTheme.titleMedium,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const RoleBadge(role: UserRole.healthcare),
                ],
              ),
            ),
          ),
          Expanded(
            child: repo == null || user == null
                ? const Padding(padding: EdgeInsets.all(AppSpacing.md), child: OfflineSetupNotice())
                : KeyedStreamBuilder<List<PatientProfile>>(
                    streamKey: user.uid,
                    create: () => repo.watchAssignedPatients(user.uid),
                    builder: (context, snap) => switch (_tab) {
                      0 => _PatientsTab(snapshot: snap, email: user.email),
                      1 => _AppointmentsTab(patients: snap.data, repo: repo, clock: widget.clock),
                      _ => _ProfileTab(uid: user.uid, email: user.email, repo: repo),
                    },
                  ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.assignment_ind_outlined),
            selectedIcon: Icon(Icons.assignment_ind_rounded),
            label: 'Patients',
          ),
          NavigationDestination(
            icon: Icon(Icons.event_outlined),
            selectedIcon: Icon(Icons.event_rounded),
            label: 'Appointments',
          ),
          NavigationDestination(
            icon: Icon(Icons.badge_outlined),
            selectedIcon: Icon(Icons.badge_rounded),
            label: 'My Profile',
          ),
        ],
      ),
    );
  }
}

class _PatientsTab extends StatelessWidget {
  const _PatientsTab({required this.snapshot, required this.email});

  final AsyncSnapshot<List<PatientProfile>> snapshot;
  final String email;

  @override
  Widget build(BuildContext context) {
    if (!snapshot.hasData) {
      return Center(
        child: snapshot.hasError
            ? Text('Could not load assigned patients: ${snapshot.error}')
            : const CircularProgressIndicator(),
      );
    }
    final patients = snapshot.data!;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        if (patients.isEmpty)
          SectionCard(
            title: 'No Patients Yet',
            icon: Icons.assignment_ind_rounded,
            child: Text(
              'A caregiver adds you to their patient\'s care team from the Caregiver Hub, using your sign-in email: $email',
            ),
          ),
        for (final p in patients)
          Card(
            margin: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: AppColors.primarySoft,
                child: Icon(Icons.person_rounded, color: AppColors.primary),
              ),
              title: Text(p.fullName),
              subtitle: Text([
                if (p.age != null) 'Age ${p.age}',
                'Severity: ${SeverityCategories.label(p.clinicianSeverityCategory)}',
              ].join(' · ')),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => context.push(AppRoutes.healthcarePatientPath(p.patientId)),
            ),
          ),
        const SizedBox(height: AppSpacing.sm),
        const NonDiagnosticNotice(),
      ],
    );
  }
}

class _AppointmentsTab extends StatelessWidget {
  const _AppointmentsTab({required this.patients, required this.repo, this.clock});

  final List<PatientProfile>? patients;
  final HealthcareRepository repo;
  final DateTime Function()? clock;

  @override
  Widget build(BuildContext context) {
    final list = patients;
    if (list == null) return const Center(child: CircularProgressIndicator());
    if (list.isEmpty) {
      return const Padding(padding: EdgeInsets.all(AppSpacing.md), child: EmptyHint('No assigned patients yet.'));
    }
    final names = {for (final p in list) p.patientId: p.fullName};
    final key = list.map((p) => p.patientId).join(',');
    return KeyedStreamBuilder<List<AppointmentRecord>>(
      streamKey: key,
      // firestore.rules need one query per patient; merge them here.
      create: () => mergeListStreams(
        [for (final p in list) repo.watchAppointments(p.patientId)],
        (a, b) => a.scheduledAt.compareTo(b.scheduledAt),
      ),
      builder: (context, snap) {
        if (!snap.hasData) {
          return Center(child: snap.hasError ? Text('${snap.error}') : const CircularProgressIndicator());
        }
        final now = (clock ?? DateTime.now)();
        final upcoming = snap.data!.where((a) => a.status == 'upcoming').toList();
        return ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            Text('Upcoming Appointments', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: AppSpacing.sm),
            if (upcoming.isEmpty) const EmptyHint('Nothing booked. Open a patient to add an appointment.'),
            for (final a in upcoming)
              AppointmentTile(
                appointment: a,
                patientName: names[a.patientId],
                pastDue: a.scheduledAt.isBefore(now),
                onTap: () => context.push(AppRoutes.healthcareAppointmentsPath(a.patientId)),
              ),
          ],
        );
      },
    );
  }
}

class _ProfileTab extends StatelessWidget {
  const _ProfileTab({required this.uid, required this.email, required this.repo});

  final String uid;
  final String email;
  final HealthcareRepository repo;

  Future<void> _edit(BuildContext context, DoctorProfile? current, String fallbackName) async {
    final formKey = GlobalKey<FormState>();
    final values = await showDialog<List<String>>(
      context: context,
      builder: (_) => TextControllersScope(
        initialValues: [
          current?.name ?? fallbackName,
          current?.specialization ?? '',
          current?.contactPhone ?? '',
          current?.hospitalOrClinic ?? '',
        ],
        builder: (dialogContext, c) => AlertDialog(
          title: const Text('Edit Profile'),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                      controller: c[0], decoration: const InputDecoration(labelText: 'Name'), validator: requiredText),
                  TextFormField(
                    controller: c[1],
                    decoration: const InputDecoration(labelText: 'Specialization'),
                    validator: requiredText,
                  ),
                  TextFormField(
                    controller: c[2],
                    keyboardType: TextInputType.phone,
                    inputFormatters: InputRules.phone,
                    decoration: const InputDecoration(labelText: 'Contact phone'),
                    validator: (v) => InputRules.phoneNumber(v, required: true),
                  ),
                  TextFormField(
                    controller: c[3],
                    decoration: const InputDecoration(labelText: 'Hospital or clinic'),
                    validator: requiredText,
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  Navigator.of(dialogContext).pop([for (final x in c) x.text.trim()]);
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (values == null || !context.mounted) return;
    await runWrite(
      context,
      repo.saveDoctor(DoctorProfile(
        doctorUid: uid,
        name: values[0],
        specialization: values[1],
        contactPhone: values[2],
        hospitalOrClinic: values[3],
        email: email.trim().toLowerCase(),
        updatedAt: DateTime.now(),
      )),
      success: 'Profile saved.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final fallbackName = context.read<SessionController>().currentUser?.displayName ?? '';
    return KeyedStreamBuilder<DoctorProfile?>(
      streamKey: uid,
      create: () => repo.watchDoctor(uid),
      builder: (context, snap) {
        final d = snap.data;
        final textTheme = Theme.of(context).textTheme;
        Widget row(IconData icon, String label, String? value) => ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(icon, color: AppColors.secondary),
              title: Text(label, style: textTheme.labelLarge),
              subtitle: Text((value?.isNotEmpty ?? false) ? value! : 'Not set', style: textTheme.bodyLarge),
            );
        return ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            SectionCard(
              title: 'Doctor Information',
              icon: Icons.badge_rounded,
              trailing: TextButton.icon(
                icon: const Icon(Icons.edit_rounded),
                label: const Text('Edit'),
                onPressed: () => _edit(context, d, fallbackName),
              ),
              child: Column(
                children: [
                  row(Icons.person_rounded, 'Name', d?.name ?? fallbackName),
                  row(Icons.medical_services_rounded, 'Specialization', d?.specialization),
                  row(Icons.phone_rounded, 'Contact phone', d?.contactPhone),
                  row(Icons.local_hospital_rounded, 'Hospital or clinic', d?.hospitalOrClinic),
                  row(Icons.email_rounded, 'Email (caregivers use this to add you)', d?.email ?? email),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
