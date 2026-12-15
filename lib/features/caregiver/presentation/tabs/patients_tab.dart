import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/constants/app_routes.dart';
import 'package:dementia_care/core/services/secure_pin_service.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/features/authentication/services/auth_service.dart';
import 'package:dementia_care/features/caregiver/data/caregiver_repository.dart';
import 'package:dementia_care/features/healthcare/data/healthcare_repository.dart';
import 'package:dementia_care/shared/widgets/hub_ui.dart';
import 'package:dementia_care/shared/models/models.dart';
import 'package:dementia_care/shared/widgets/text_controllers_scope.dart';
import 'package:dementia_care/shared/widgets/input_rules.dart';

/// Linked patients: create & link, select, edit details, reset PIN, curate content.
class PatientsTab extends StatelessWidget {
  const PatientsTab({
    super.key,
    required this.patients,
    required this.selected,
    required this.onSelect,
  });

  final List<PatientProfile>? patients;
  final PatientProfile? selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final repo = context.watch<CaregiverRepository?>();

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        ElevatedButton.icon(
          icon: const Icon(Icons.person_add_alt_1_rounded),
          label: const Text('Create & Link Patient Profile'),
          onPressed: session.isBusy ? null : () => _createAndLinkPatient(context, session, onSelect),
        ),
        const SizedBox(height: AppSpacing.md),
        if (repo == null)
          const OfflineSetupNotice()
        else if (patients == null)
          const Center(child: CircularProgressIndicator())
        else if (patients!.isEmpty)
          const EmptyHint('No linked patients yet. Tap "Create & Link Patient Profile" above to add one.')
        else ...[
          for (final p in patients!)
            Card(
              color: p.patientId == selected?.patientId ? AppColors.primarySoft : null,
              margin: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: ListTile(
                leading: const CircleAvatar(
                  backgroundColor: AppColors.surface,
                  child: Icon(Icons.person_rounded, color: AppColors.primary),
                ),
                title: Text(p.fullName),
                subtitle: Text('Preferred: ${p.preferredName}${p.age != null ? ' · Age ${p.age}' : ''}'),
                trailing: p.patientId == selected?.patientId
                    ? const Icon(Icons.check_circle_rounded, color: AppColors.primary)
                    : null,
                onTap: () => onSelect(p.patientId),
              ),
            ),
          if (selected != null) _SelectedPatientCard(patient: selected!, repo: repo),
          if (selected != null) _CareTeamCard(patient: selected!),
        ],
      ],
    );
  }
}

class _SelectedPatientCard extends StatelessWidget {
  const _SelectedPatientCard({required this.patient, required this.repo});

  final PatientProfile patient;
  final CaregiverRepository repo;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final contact = patient.emergencyContactName?.isNotEmpty == true
        ? '${patient.emergencyContactName} · ${patient.emergencyContactPhone ?? 'no phone'}'
        : 'Not set';
    return SectionCard(
      title: patient.preferredName,
      icon: Icons.badge_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Emergency contact: $contact', style: textTheme.bodyLarge),
          Text('Language: ${patient.preferredLanguage == 'kn' ? 'Kannada' : 'English'}', style: textTheme.bodyLarge),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              OutlinedButton.icon(
                icon: const Icon(Icons.edit_rounded),
                label: const Text('Edit Details'),
                onPressed: () => _editDetails(context, repo, patient),
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.pin_rounded),
                label: const Text('Reset PIN'),
                onPressed: () => _resetPin(context, repo, patient),
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.photo_album_rounded),
                label: const Text('Memory Lane'),
                onPressed: () => context.push(AppRoutes.caregiverMemoriesPath(patient.patientId)),
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.people_alt_rounded),
                label: const Text('My People'),
                onPressed: () => context.push(AppRoutes.caregiverPeoplePath(patient.patientId)),
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.description_rounded),
                label: const Text('Medical Reports'),
                onPressed: () => context.push(AppRoutes.caregiverReportsPath(patient.patientId)),
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.event_rounded),
                label: const Text('Appointments'),
                onPressed: () => context.push(AppRoutes.caregiverAppointmentsPath(patient.patientId)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Healthcare professionals who can see this patient, added by sign-in email.
class _CareTeamCard extends StatelessWidget {
  const _CareTeamCard({required this.patient});

  final PatientProfile patient;

  Future<void> _addDoctor(BuildContext context, HealthcareRepository repo) async {
    final formKey = GlobalKey<FormState>();
    final email = await showDialog<String>(
      context: context,
      builder: (_) => TextControllersScope(
        initialValues: const [''],
        builder: (dialogContext, c) => AlertDialog(
          title: const Text('Add a Healthcare Professional'),
          content: Form(
            key: formKey,
            child: TextFormField(
              controller: c[0],
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Their sign-in email',
                helperText: 'They must already have a Healthcare Portal account.',
              ),
              validator: (v) => v != null && v.contains('@') ? null : 'Enter an email address',
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                if (formKey.currentState!.validate()) Navigator.of(dialogContext).pop(c[0].text.trim());
              },
              child: const Text('Find'),
            ),
          ],
        ),
      ),
    );
    if (email == null || !context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    DoctorProfile? doctor;
    try {
      doctor = await repo.findDoctorByEmail(email);
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text('Could not search: $error')));
      return;
    }
    if (!context.mounted) return;
    if (doctor == null) {
      messenger.showSnackBar(SnackBar(content: Text('No Healthcare Portal account uses $email.')));
      return;
    }
    if (patient.assignedHealthcareUids.contains(doctor.doctorUid)) {
      messenger.showSnackBar(SnackBar(content: Text('${doctor.name} is already on the care team.')));
      return;
    }
    final found = doctor;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Add ${found.name}?'),
        content: Text(
          '${found.specialization} · ${found.hospitalOrClinic}\n\n'
          'They will be able to see ${patient.preferredName}\'s profile, medical reports, appointments, and game '
          'activity, and record clinical information.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: const Text('Add')),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await runWrite(
      context,
      repo.assignDoctor(
        patientId: patient.patientId,
        doctorUid: found.doctorUid,
        caregiverUid: context.read<SessionController>().currentUser?.uid ?? '',
      ),
      success: '${found.name} added to the care team.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<HealthcareRepository?>();
    if (repo == null) return const SizedBox.shrink();
    final uids = patient.assignedHealthcareUids;
    return SectionCard(
      title: 'Care Team',
      icon: Icons.medical_services_rounded,
      trailing: TextButton.icon(
        icon: const Icon(Icons.person_add_alt_rounded),
        label: const Text('Add'),
        onPressed: () => _addDoctor(context, repo),
      ),
      child: uids.isEmpty
          ? const EmptyHint('No healthcare professionals yet. Add one by their sign-in email.')
          : FutureBuilder<List<DoctorProfile>>(
              key: ValueKey(uids.join(',')),
              future: repo.getDoctors(uids),
              builder: (context, snap) {
                if (!snap.hasData) {
                  return snap.hasError
                      ? EmptyHint('Could not load the care team: ${snap.error}')
                      : const LinearProgressIndicator();
                }
                return Column(
                  children: [
                    for (final d in snap.data!)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.badge_rounded, color: AppColors.secondary),
                        title: Text(d.name),
                        subtitle: Text('${d.specialization} · ${d.hospitalOrClinic}'),
                        trailing: IconButton(
                          tooltip: 'Remove ${d.name}',
                          icon: const Icon(Icons.person_remove_rounded),
                          onPressed: () async {
                            if (await confirmDelete(
                                  context,
                                  title: 'Remove ${d.name}?',
                                  message: 'They will no longer be able to see ${patient.preferredName}\'s records.',
                                  confirmLabel: 'Remove',
                                ) &&
                                context.mounted) {
                              await runWrite(
                                context,
                                repo.unassignDoctor(patientId: patient.patientId, doctorUid: d.doctorUid),
                                success: '${d.name} removed.',
                              );
                            }
                          },
                        ),
                      ),
                  ],
                );
              },
            ),
    );
  }
}

Future<void> _editDetails(BuildContext context, CaregiverRepository repo, PatientProfile p) async {
  final formKey = GlobalKey<FormState>();
  var language = p.preferredLanguage == 'kn' ? 'kn' : 'en';

  final fields = await showDialog<Map<String, Object?>>(
    context: context,
    builder: (dialogContext) => TextControllersScope(
      initialValues: [
        p.fullName,
        p.preferredName,
        p.age?.toString() ?? '',
        p.emergencyContactName ?? '',
        // Numbers saved before the digits-only rule may contain spaces or
        // dashes; strip them so older profiles still pass validation.
        (p.emergencyContactPhone ?? '').replaceAll(RegExp(r'[^0-9+]'), ''),
      ],
      builder: (dialogContext, c) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Edit Patient Details'),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                      controller: c[0],
                      decoration: const InputDecoration(labelText: 'Full name'),
                      validator: requiredText),
                  TextFormField(
                      controller: c[1],
                      decoration: const InputDecoration(labelText: 'Preferred name'),
                      validator: requiredText),
                  TextFormField(
                    controller: c[2],
                    keyboardType: TextInputType.number,
                    inputFormatters: InputRules.age,
                    decoration: const InputDecoration(labelText: 'Age (optional)'),
                    validator: InputRules.optionalAge,
                  ),
                  TextFormField(
                      controller: c[3], decoration: const InputDecoration(labelText: 'Emergency contact name')),
                  TextFormField(
                    controller: c[4],
                    keyboardType: TextInputType.phone,
                    inputFormatters: InputRules.phone,
                    decoration: const InputDecoration(labelText: 'Emergency contact phone'),
                    validator: InputRules.phoneNumber,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: language,
                    decoration: const InputDecoration(labelText: 'Language'),
                    items: const [
                      DropdownMenuItem(value: 'en', child: Text('English')),
                      DropdownMenuItem(value: 'kn', child: Text('Kannada')),
                    ],
                    onChanged: (v) => setDialogState(() => language = v ?? language),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                if (!formKey.currentState!.validate()) return;
                Navigator.of(dialogContext).pop(<String, Object?>{
                  'fullName': c[0].text.trim(),
                  'preferredName': c[1].text.trim(),
                  'age': int.tryParse(c[2].text.trim()),
                  'emergencyContactName': trimmedOrNull(c[3].text),
                  'emergencyContactPhone': trimmedOrNull(c[4].text),
                  'preferredLanguage': language,
                });
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    ),
  );

  if (fields != null && context.mounted) {
    await runWrite(context, repo.updatePatient(p.patientId, fields), success: 'Details saved.');
  }
}

Future<void> _resetPin(BuildContext context, CaregiverRepository repo, PatientProfile p) async {
  final formKey = GlobalKey<FormState>();
  final newPin = await showDialog<String>(
    context: context,
    builder: (dialogContext) => TextControllersScope(
      initialValues: const ['', ''],
      builder: (dialogContext, c) => AlertDialog(
        title: Text('New PIN for ${p.preferredName}'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: c[0],
                keyboardType: TextInputType.number,
                inputFormatters: InputRules.pin,
                maxLength: 4,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'New 4-digit PIN'),
                validator: (v) => v != null && SecurePinService.isValidPin(v) ? null : 'Enter 4 digits',
              ),
              TextFormField(
                controller: c[1],
                keyboardType: TextInputType.number,
                inputFormatters: InputRules.pin,
                maxLength: 4,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Type it again'),
                validator: (v) => v == c[0].text ? null : 'PINs do not match',
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) Navigator.of(dialogContext).pop(c[0].text);
            },
            child: const Text('Set PIN'),
          ),
        ],
      ),
    ),
  );
  if (newPin == null || !context.mounted) return;

  final salt = SecurePinService.generateSalt();
  final hash = SecurePinService.hashPin(newPin, salt);
  final session = context.read<SessionController>();
  final saved = await runWrite(
    context,
    repo.updatePatient(p.patientId, {'pinSalt': salt, 'pinHash': hash}),
    success: 'PIN updated.',
  );
  if (!saved) return;
  final thisPhone = await session.updatePairedPinIfPaired(patientId: p.patientId, pinSalt: salt, pinHash: hash);
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('PIN Updated'),
      content: Text(
        '${thisPhone ? 'This phone now uses the new PIN. ' : ''}'
        'Any phone paired from now on will use the new PIN. '
        'A phone that was paired earlier keeps the old PIN until it is paired again.',
      ),
      actions: [TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: const Text('OK'))],
    ),
  );
}

// ---------------------------------------------------------------------------
// Create & link (moved from the Phase 2 dashboard; controllers now outlive the
// dialog's closing animation).

Future<void> _createAndLinkPatient(
  BuildContext context,
  SessionController session,
  ValueChanged<String> onCreated,
) async {
  final formKey = GlobalKey<FormState>();

  // Errors stay inside the dialog so a failed attempt is never silent. Kept
  // out here so dialog rebuilds (e.g. the keyboard opening) don't reset them.
  String? error;
  var busy = false;

  final created = await showDialog<(PatientProvisioningResult, String)>(
    context: context,
    builder: (dialogContext) => TextControllersScope(
      initialValues: [
        '',
        '',
        'Parent',
        '',
        '',
        session.currentUser?.displayName ?? '',
        session.currentUser?.phoneNumber ?? '',
      ],
      builder: (dialogContext, c) {
        final [fullName, preferredName, relationship, age, pin, emergencyName, emergencyPhone] = c;
        return StatefulBuilder(
            builder: (dialogContext, setDialogState) => AlertDialog(
                  title: const Text('Create & Link Patient'),
                  content: SingleChildScrollView(
                    child: Form(
                      key: formKey,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TextFormField(
                            controller: fullName,
                            decoration: const InputDecoration(
                                labelText: 'Patient Full Name (Dummy/Test)', border: OutlineInputBorder()),
                            validator: (v) => v == null || v.trim().length < 2 ? 'Required' : null,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          TextFormField(
                            controller: preferredName,
                            decoration:
                                const InputDecoration(labelText: 'Preferred Name', border: OutlineInputBorder()),
                            validator: requiredText,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          TextFormField(
                            controller: relationship,
                            decoration: const InputDecoration(
                              labelText: 'Your Relationship (e.g. Daughter, Son)',
                              border: OutlineInputBorder(),
                            ),
                            validator: requiredText,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          TextFormField(
                            controller: age,
                            keyboardType: TextInputType.number,
                            inputFormatters: InputRules.age,
                            decoration:
                                const InputDecoration(labelText: 'Age (optional)', border: OutlineInputBorder()),
                            validator: InputRules.optionalAge,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          TextFormField(
                            controller: pin,
                            keyboardType: TextInputType.number,
                            inputFormatters: InputRules.pin,
                            maxLength: 4,
                            decoration:
                                const InputDecoration(labelText: '4-Digit Patient PIN', border: OutlineInputBorder()),
                            validator: (v) => v != null && SecurePinService.isValidPin(v) ? null : 'Enter 4 digits',
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          TextFormField(
                            controller: emergencyName,
                            decoration: const InputDecoration(
                                labelText: 'Emergency Contact Name', border: OutlineInputBorder()),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          TextFormField(
                            controller: emergencyPhone,
                            keyboardType: TextInputType.phone,
                            inputFormatters: InputRules.phone,
                            decoration: const InputDecoration(
                                labelText: 'Emergency Contact Phone', border: OutlineInputBorder()),
                            validator: InputRules.phoneNumber,
                          ),
                          if (error != null) ...[
                            const SizedBox(height: AppSpacing.sm),
                            Text(error!, style: const TextStyle(color: AppColors.gentleCoral)),
                          ],
                        ],
                      ),
                    ),
                  ),
                  actions: [
                    TextButton(
                        onPressed: busy ? null : () => Navigator.of(dialogContext).pop(), child: const Text('Cancel')),
                    ElevatedButton(
                      onPressed: busy
                          ? null
                          : () async {
                              if (!(formKey.currentState?.validate() ?? false)) return;
                              setDialogState(() {
                                busy = true;
                                error = null;
                              });
                              final pinValue = pin.text;
                              final result = await session.createAndLinkPatient(
                                fullName: fullName.text,
                                preferredName: preferredName.text,
                                pin: pinValue,
                                relationship: relationship.text,
                                age: int.tryParse(age.text.trim()),
                                emergencyContactName: trimmedOrNull(emergencyName.text),
                                emergencyContactPhone: trimmedOrNull(emergencyPhone.text),
                              );
                              if (!dialogContext.mounted) return;
                              if (result == null) {
                                setDialogState(() {
                                  busy = false;
                                  error = session.errorMessage ?? 'Could not create the patient. Please try again.';
                                });
                                return;
                              }
                              Navigator.of(dialogContext).pop((result, pinValue));
                            },
                      child: busy
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Text('Create Patient'),
                    ),
                  ],
                ));
      },
    ),
  );

  if (!context.mounted) return;
  if (created != null) {
    final (result, pinValue) = created;
    onCreated(result.patientProfile.patientId);
    await _showProvisionedDialog(context, session, result, pinValue);
  }
}

Future<void> _showProvisionedDialog(
  BuildContext context,
  SessionController session,
  PatientProvisioningResult result,
  String pin,
) async {
  final messenger = ScaffoldMessenger.of(context);
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Patient Linked Successfully'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Use these assisted setup details on ${result.patientProfile.preferredName}\'s phone:'),
          const SizedBox(height: AppSpacing.sm),
          SelectableText('Login Email: ${result.patientLoginEmail}'),
          const SizedBox(height: 4),
          SelectableText('Assisted Passcode: ${result.assistedCredential}'),
          const SizedBox(height: 4),
          SelectableText('4-Digit PIN: $pin'),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: const Text('Done')),
        ElevatedButton(
          onPressed: () async {
            await session.pairProvisionedPatientOnThisDevice(provisioned: result, pin: pin);
            if (dialogContext.mounted) Navigator.of(dialogContext).pop();
            messenger.showSnackBar(SnackBar(
              content: Text('This device is now paired for ${result.patientProfile.preferredName}\'s PIN unlock.'),
            ));
          },
          child: const Text('Pair This Device'),
        ),
      ],
    ),
  );
}
