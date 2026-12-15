import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/constants/firestore_collections.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/features/healthcare/data/healthcare_repository.dart';
import 'package:dementia_care/shared/models/models.dart';
import 'package:dementia_care/shared/widgets/hub_ui.dart';
import 'package:dementia_care/shared/widgets/text_controllers_scope.dart';

/// How long before an appointment the patient's reminder sounds.
const Duration appointmentReminderLead = Duration(hours: 1);

/// One patient's appointments: upcoming, history, add / edit / complete / cancel.
/// Shared by the healthcare portal and the caregiver hub.
class AppointmentsScreen extends StatelessWidget {
  const AppointmentsScreen({super.key, required this.patientId, this.clock});

  final String patientId;
  final DateTime Function()? clock;

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<HealthcareRepository?>();
    if (repo == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Appointments')),
        body: const Padding(padding: EdgeInsets.all(AppSpacing.md), child: OfflineSetupNotice()),
      );
    }
    return KeyedStreamBuilder<PatientProfile?>(
      streamKey: patientId,
      create: () => repo.watchPatient(patientId),
      builder: (context, patientSnap) => KeyedStreamBuilder<List<AppointmentRecord>>(
        streamKey: patientId,
        create: () => repo.watchAppointments(patientId),
        builder: (context, snap) {
          final patient = patientSnap.data;
          final now = (clock ?? DateTime.now)();
          final all = snap.data ?? const <AppointmentRecord>[];
          final upcoming = all.where((a) => a.status == 'upcoming').toList();
          final history = all.where((a) => a.status != 'upcoming').toList().reversed.toList();

          return Scaffold(
            appBar: AppBar(title: Text(patient == null ? 'Appointments' : 'Appointments · ${patient.preferredName}')),
            floatingActionButton: patient == null
                ? null
                : FloatingActionButton.extended(
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Add Appointment'),
                    onPressed: () => editAppointment(context, repo: repo, patient: patient, now: now),
                  ),
            body: !snap.hasData
                ? Center(
                    child: snap.hasError
                        ? Text('Could not load appointments: ${snap.error}')
                        : const CircularProgressIndicator(),
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md, 96),
                    children: [
                      SectionCard(
                        title: 'Upcoming',
                        icon: Icons.event_rounded,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (upcoming.isEmpty) const EmptyHint('No upcoming appointments.'),
                            for (final a in upcoming)
                              AppointmentTile(
                                appointment: a,
                                pastDue: a.scheduledAt.isBefore(now),
                                onEdit: patient == null
                                    ? null
                                    : () =>
                                        editAppointment(context, repo: repo, patient: patient, now: now, existing: a),
                                onComplete: patient == null
                                    ? null
                                    : () => setAppointmentStatus(context, repo, patient, a, 'completed', now),
                                onCancel: patient == null
                                    ? null
                                    : () => setAppointmentStatus(context, repo, patient, a, 'cancelled', now),
                              ),
                          ],
                        ),
                      ),
                      SectionCard(
                        title: 'History',
                        icon: Icons.history_rounded,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (history.isEmpty) const EmptyHint('No past appointments yet.'),
                            for (final a in history) AppointmentTile(appointment: a),
                          ],
                        ),
                      ),
                    ],
                  ),
          );
        },
      ),
    );
  }
}

class AppointmentTile extends StatelessWidget {
  const AppointmentTile({
    super.key,
    required this.appointment,
    this.patientName,
    this.pastDue = false,
    this.onTap,
    this.onEdit,
    this.onComplete,
    this.onCancel,
  });

  final AppointmentRecord appointment;
  final String? patientName;
  final bool pastDue;
  final VoidCallback? onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onComplete;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final a = appointment;
    final textTheme = Theme.of(context).textTheme;
    final (statusLabel, statusColor) = switch (a.status) {
      'completed' => ('Completed', AppColors.calmSuccess),
      'cancelled' => ('Cancelled', AppColors.textSecondary),
      _ => pastDue ? ('Past — please update', AppColors.warmAmber) : ('Upcoming', AppColors.primary),
    };
    final hasActions = onEdit != null || onComplete != null || onCancel != null;
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.medical_services_rounded, color: AppColors.secondary),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(DateFormat('EEE d MMM y, h:mm a').format(a.scheduledAt), style: textTheme.titleMedium),
                    if (patientName != null) Text(patientName!, style: textTheme.titleSmall),
                    Text('${a.doctorName}${a.hospitalOrClinic.isEmpty ? '' : ' · ${a.hospitalOrClinic}'}'),
                    if (a.reason?.isNotEmpty ?? false) Text('Reason: ${a.reason}'),
                    if (a.notes?.isNotEmpty ?? false)
                      Text(a.notes!, style: textTheme.bodySmall?.copyWith(color: AppColors.textSecondary)),
                    Text(statusLabel, style: TextStyle(color: statusColor, fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
              if (hasActions)
                PopupMenuButton<String>(
                  tooltip: 'Appointment options',
                  onSelected: (v) => switch (v) {
                    'edit' => onEdit?.call(),
                    'complete' => onComplete?.call(),
                    _ => onCancel?.call(),
                  },
                  itemBuilder: (_) => [
                    if (onEdit != null) const PopupMenuItem(value: 'edit', child: Text('Edit')),
                    if (onComplete != null) const PopupMenuItem(value: 'complete', child: Text('Mark as completed')),
                    if (onCancel != null) const PopupMenuItem(value: 'cancel', child: Text('Cancel appointment')),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Builds the patient reminder for an upcoming appointment, or null when the
/// reminder time has already passed or reminders are off.
ReminderItem? appointmentReminderFor(AppointmentRecord a,
    {required bool enabled, required String createdByUid, required DateTime now}) {
  if (!enabled || a.status != 'upcoming') return null;
  final triggerAt = a.scheduledAt.subtract(appointmentReminderLead);
  if (!triggerAt.isAfter(now)) return null;
  final clinic = a.hospitalOrClinic.isEmpty ? '' : ' at ${a.hospitalOrClinic}';
  return ReminderItem(
    reminderId: appointmentReminderId(a.appointmentId),
    patientId: a.patientId,
    title: 'Doctor appointment',
    spokenMessage: 'You have an appointment with ${a.doctorName}$clinic at ${DateFormat.jm().format(a.scheduledAt)}.',
    triggerAt: triggerAt,
    createdByUid: createdByUid,
    updatedAt: now,
  );
}

/// When a healthcare professional changes an appointment, tell the caregiver.
AppNotification? _caregiverNotice(
  BuildContext context,
  HealthcareRepository repo,
  PatientProfile patient,
  AppointmentRecord a,
  String title,
) {
  final session = context.read<SessionController>();
  if (session.activeRole != UserRole.healthcare || patient.primaryCaregiverUid.isEmpty) return null;
  return AppNotification(
    notificationId: repo.newId(FirestoreCollections.notifications),
    recipientUid: patient.primaryCaregiverUid,
    patientId: patient.patientId,
    type: 'appointment',
    title: title,
    body: '${patient.preferredName}: ${DateFormat('EEE d MMM, h:mm a').format(a.scheduledAt)} with ${a.doctorName}.',
    createdAt: DateTime.now(),
  );
}

Future<void> setAppointmentStatus(
  BuildContext context,
  HealthcareRepository repo,
  PatientProfile patient,
  AppointmentRecord a,
  String status,
  DateTime now,
) async {
  if (status == 'cancelled' &&
      !await confirmDelete(
        context,
        title: 'Cancel this appointment?',
        message: 'The patient\'s reminder for it will be removed.',
        confirmLabel: 'Cancel Appointment',
        cancelLabel: 'Keep It',
      )) {
    return;
  }
  if (!context.mounted) return;
  final updated = AppointmentRecord(
    appointmentId: a.appointmentId,
    patientId: a.patientId,
    doctorUid: a.doctorUid,
    doctorName: a.doctorName,
    hospitalOrClinic: a.hospitalOrClinic,
    scheduledAt: a.scheduledAt,
    reason: a.reason,
    notes: a.notes,
    status: status,
    updatedAt: now,
  );
  await runWrite(
    context,
    repo.saveAppointment(
      updated,
      removeReminder: true,
      notification:
          status == 'cancelled' ? _caregiverNotice(context, repo, patient, updated, 'Appointment cancelled') : null,
    ),
    success: status == 'completed' ? 'Marked as completed.' : 'Appointment cancelled.',
  );
}

/// Opens the add / edit appointment form and saves it with its reminder.
Future<void> editAppointment(
  BuildContext context, {
  required HealthcareRepository repo,
  required PatientProfile patient,
  required DateTime now,
  AppointmentRecord? existing,
}) async {
  final session = context.read<SessionController>();
  final uid = session.currentUser?.uid ?? '';
  final isDoctor = session.activeRole == UserRole.healthcare;

  // Prefill the doctor's details from their profile (doctor) or the care team (caregiver).
  final careTeam = await repo.getDoctors(
    isDoctor ? [uid] : patient.assignedHealthcareUids,
  );
  if (!context.mounted) return;

  final form = await showDialog<_AppointmentForm>(
    context: context,
    builder: (_) => _AppointmentDialog(
      existing: existing,
      careTeam: careTeam,
      isDoctor: isDoctor,
      now: now,
    ),
  );
  if (form == null || !context.mounted) return;

  final appointment = AppointmentRecord(
    appointmentId: existing?.appointmentId ?? repo.newId(FirestoreCollections.appointments),
    patientId: patient.patientId,
    doctorUid: form.doctorUid ?? existing?.doctorUid ?? '',
    doctorName: form.doctorName,
    hospitalOrClinic: form.clinic,
    scheduledAt: form.when,
    reason: form.reason,
    notes: form.notes,
    status: existing?.status ?? 'upcoming',
    updatedAt: now,
  );
  final reminder = appointmentReminderFor(appointment, enabled: form.remind, createdByUid: uid, now: now);
  await runWrite(
    context,
    repo.saveAppointment(
      appointment,
      reminder: reminder,
      removeReminder: reminder == null,
      notification: _caregiverNotice(
        context,
        repo,
        patient,
        appointment,
        existing == null ? 'New appointment booked' : 'Appointment updated',
      ),
    ),
    success:
        reminder != null ? 'Appointment saved. The patient will be reminded an hour before.' : 'Appointment saved.',
  );
}

class _AppointmentForm {
  const _AppointmentForm({
    required this.when,
    required this.doctorName,
    required this.clinic,
    required this.reason,
    required this.notes,
    required this.remind,
    required this.doctorUid,
  });

  final DateTime when;
  final String doctorName;
  final String clinic;
  final String? reason;
  final String? notes;
  final bool remind;
  final String? doctorUid;
}

class _AppointmentDialog extends StatefulWidget {
  const _AppointmentDialog({required this.existing, required this.careTeam, required this.isDoctor, required this.now});

  final AppointmentRecord? existing;
  final List<DoctorProfile> careTeam;
  final bool isDoctor;
  final DateTime now;

  @override
  State<_AppointmentDialog> createState() => _AppointmentDialogState();
}

class _AppointmentDialogState extends State<_AppointmentDialog> {
  final _formKey = GlobalKey<FormState>();
  late DateTime _when =
      widget.existing?.scheduledAt ?? DateTime(widget.now.year, widget.now.month, widget.now.day + 1, 10);
  late bool _remind = true;
  late String? _doctorUid = widget.existing?.doctorUid ??
      (widget.isDoctor && widget.careTeam.isNotEmpty ? widget.careTeam.first.doctorUid : null);

  DoctorProfile? get _prefill => widget.isDoctor && widget.careTeam.isNotEmpty ? widget.careTeam.first : null;

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _when,
      firstDate: widget.now.subtract(const Duration(days: 365)),
      lastDate: widget.now.add(const Duration(days: 730)),
    );
    if (picked != null) {
      setState(() => _when = DateTime(picked.year, picked.month, picked.day, _when.hour, _when.minute));
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_when));
    if (picked != null) {
      setState(() => _when = DateTime(_when.year, _when.month, _when.day, picked.hour, picked.minute));
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.existing;
    return TextControllersScope(
      initialValues: [
        e?.doctorName ?? _prefill?.name ?? '',
        e?.hospitalOrClinic ?? _prefill?.hospitalOrClinic ?? '',
        e?.reason ?? '',
        e?.notes ?? '',
      ],
      builder: (context, c) => AlertDialog(
        title: Text(e == null ? 'Add Appointment' : 'Edit Appointment'),
        content: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    OutlinedButton.icon(
                      icon: const Icon(Icons.calendar_month_rounded),
                      label: Text(DateFormat('EEE d MMM y').format(_when)),
                      onPressed: _pickDate,
                    ),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.schedule_rounded),
                      label: Text(DateFormat.jm().format(_when)),
                      onPressed: _pickTime,
                    ),
                  ],
                ),
                if (!widget.isDoctor && widget.careTeam.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text('Care team', style: Theme.of(context).textTheme.titleSmall),
                  Wrap(
                    spacing: AppSpacing.xs,
                    children: [
                      for (final d in widget.careTeam)
                        ChoiceChip(
                          label: Text(d.name),
                          selected: _doctorUid == d.doctorUid,
                          onSelected: (_) => setState(() {
                            _doctorUid = d.doctorUid;
                            c[0].text = d.name;
                            c[1].text = d.hospitalOrClinic;
                          }),
                        ),
                    ],
                  ),
                ],
                TextFormField(
                  controller: c[0],
                  decoration: const InputDecoration(labelText: 'Doctor'),
                  validator: requiredText,
                ),
                TextFormField(controller: c[1], decoration: const InputDecoration(labelText: 'Hospital or clinic')),
                TextFormField(controller: c[2], decoration: const InputDecoration(labelText: 'Reason (optional)')),
                TextFormField(
                  controller: c[3],
                  minLines: 1,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Notes (optional)'),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Remind the patient 1 hour before'),
                  value: _remind,
                  onChanged: (v) => setState(() => _remind = v),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              if (!_formKey.currentState!.validate()) return;
              Navigator.of(context).pop(_AppointmentForm(
                when: _when,
                doctorName: c[0].text.trim(),
                clinic: c[1].text.trim(),
                reason: trimmedOrNull(c[2].text),
                notes: trimmedOrNull(c[3].text),
                remind: _remind,
                doctorUid: _doctorUid,
              ));
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}
