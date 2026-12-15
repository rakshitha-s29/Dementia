import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/constants/firestore_collections.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/features/caregiver/data/caregiver_repository.dart';
import 'package:dementia_care/features/caregiver/presentation/caregiver_ui.dart';
import 'package:dementia_care/features/schedule/domain/patient_task_status.dart';
import 'package:dementia_care/shared/models/models.dart';

/// Create, edit, and delete daily activities and reminders; see done vs missed.
class ScheduleTab extends StatefulWidget {
  const ScheduleTab({super.key, required this.patient, this.clock});

  final PatientProfile patient;
  final DateTime Function()? clock;

  @override
  State<ScheduleTab> createState() => _ScheduleTabState();
}

class _ScheduleTabState extends State<ScheduleTab> {
  late DateTime _day = _dateOnly(_now());

  DateTime _now() => (widget.clock ?? DateTime.now)();
  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  Future<void> _pickDay() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: _day.subtract(const Duration(days: 365)),
      lastDate: _day.add(const Duration(days: 365)),
    );
    if (picked != null) setState(() => _day = _dateOnly(picked));
  }

  Future<void> _addOrEditActivity(
    CaregiverRepository repo,
    List<ReminderItem> reminders, [
    ScheduleActivity? existing,
  ]) async {
    final form = await showDialog<_ActivityForm>(
      context: context,
      builder: (_) => _ActivityDialog(existing: existing, day: _day),
    );
    if (form == null || !mounted) return;
    final uid = context.read<SessionController>().currentUser?.uid ?? '';
    final now = _now();

    if (existing != null) {
      final at = DateTime(existing.scheduledAt.year, existing.scheduledAt.month, existing.scheduledAt.day,
          form.time.hour, form.time.minute);
      final shift = at.difference(existing.scheduledAt);
      final updated = ScheduleActivity(
        scheduleId: existing.scheduleId,
        patientId: existing.patientId,
        title: form.title,
        description: form.description,
        scheduledAt: at,
        status: existing.status,
        audioPromptEnabled: form.audio,
        completedAt: existing.completedAt,
        assistanceRequested: existing.assistanceRequested,
        createdByUid: existing.createdByUid,
        updatedAt: now,
        idempotencyKey: existing.idempotencyKey,
      );
      // Keep linked reminders in step with the new time and title.
      final linked = reminders.where((r) => r.scheduleId == existing.scheduleId).map((r) => ReminderItem(
            reminderId: r.reminderId,
            patientId: r.patientId,
            scheduleId: r.scheduleId,
            title: form.title,
            spokenMessage: 'It is time to ${form.title}.',
            triggerAt: r.triggerAt.add(shift),
            status: r.status,
            postponedUntil: r.postponedUntil,
            createdByUid: r.createdByUid,
            updatedAt: now,
          ));
      await runCaregiverWrite(
        context,
        Future.wait([
          repo.saveSchedules([updated]),
          if (linked.isNotEmpty) repo.saveReminders(linked.toList())
        ]),
        success: 'Activity updated.',
      );
      return;
    }

    final activities = <ScheduleActivity>[];
    final newReminders = <ReminderItem>[];
    for (var d = 0; d < form.repeatDays; d++) {
      final date = _day.add(Duration(days: d));
      final at = DateTime(date.year, date.month, date.day, form.time.hour, form.time.minute);
      final id = repo.newId(FirestoreCollections.schedules);
      activities.add(ScheduleActivity(
        scheduleId: id,
        patientId: widget.patient.patientId,
        title: form.title,
        description: form.description,
        scheduledAt: at,
        audioPromptEnabled: form.audio,
        createdByUid: uid,
        updatedAt: now,
        idempotencyKey: id,
      ));
      if (form.remindMinutesBefore != null) {
        newReminders.add(ReminderItem(
          reminderId: repo.newId(FirestoreCollections.reminders),
          patientId: widget.patient.patientId,
          scheduleId: id,
          title: form.title,
          spokenMessage: 'It is time to ${form.title}.',
          triggerAt: at.subtract(Duration(minutes: form.remindMinutesBefore!)),
          createdByUid: uid,
          updatedAt: now,
        ));
      }
    }
    await runCaregiverWrite(
      context,
      Future.wait([repo.saveSchedules(activities), if (newReminders.isNotEmpty) repo.saveReminders(newReminders)]),
      success: form.repeatDays > 1 ? 'Added for ${form.repeatDays} days.' : 'Activity added.',
    );
  }

  Future<void> _deleteActivity(CaregiverRepository repo, ScheduleActivity a, List<ReminderItem> reminders) async {
    final linked = reminders.where((r) => r.scheduleId == a.scheduleId).toList();
    final ok = await confirmDelete(
      context,
      title: 'Delete "${a.title}"?',
      message: linked.isEmpty ? 'This activity will be removed.' : 'This also removes its reminder.',
    );
    if (!ok || !mounted) return;
    await runCaregiverWrite(
      context,
      Future.wait([repo.deleteSchedule(a.scheduleId), for (final r in linked) repo.deleteReminder(r.reminderId)]),
      success: 'Activity deleted.',
    );
  }

  Future<void> _addReminder(CaregiverRepository repo) async {
    final form = await showDialog<_ReminderForm>(context: context, builder: (_) => const _ReminderDialog());
    if (form == null || !mounted) return;
    final at = DateTime(_day.year, _day.month, _day.day, form.time.hour, form.time.minute);
    await runCaregiverWrite(
      context,
      repo.saveReminders([
        ReminderItem(
          reminderId: repo.newId(FirestoreCollections.reminders),
          patientId: widget.patient.patientId,
          title: form.title,
          spokenMessage: form.spokenMessage,
          triggerAt: at,
          createdByUid: context.read<SessionController>().currentUser?.uid ?? '',
          updatedAt: _now(),
        ),
      ]),
      success: 'Reminder added.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<CaregiverRepository?>();
    if (repo == null) {
      return const Padding(padding: EdgeInsets.all(AppSpacing.md), child: OfflineSetupNotice());
    }
    final pid = widget.patient.patientId;
    final today = _dateOnly(_now());

    return KeyedStreamBuilder<List<ScheduleActivity>>(
      streamKey: pid,
      create: () => repo.watchSchedules(pid),
      builder: (context, scheduleSnap) => KeyedStreamBuilder<List<ReminderItem>>(
        streamKey: pid,
        create: () => repo.watchReminders(pid),
        builder: (context, reminderSnap) {
          if (!scheduleSnap.hasData || !reminderSnap.hasData) {
            final error = scheduleSnap.error ?? reminderSnap.error;
            return Center(
                child: error != null ? Text('Could not load schedule: $error') : const CircularProgressIndicator());
          }
          final now = _now();
          final dayActivities = PatientTaskStatus.todaysActivities(scheduleSnap.data!, _day);
          final allReminders = reminderSnap.data!;
          final dayReminders = allReminders
              .where((r) => PatientTaskStatus.isSameDay(r.triggerAt, _day) && r.scheduleId == null)
              .toList();
          final statuses = [for (final a in dayActivities) PatientTaskStatus.effectiveScheduleStatus(a, now)];
          final done = statuses.where((s) => s == 'completed').length;
          final missed = statuses.where((s) => s == 'missed').length;

          return ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  for (final (label, offset) in [('Yesterday', -1), ('Today', 0), ('Tomorrow', 1)])
                    ChoiceChip(
                      label: Text(label),
                      selected: _day == today.add(Duration(days: offset)),
                      onSelected: (_) => setState(() => _day = today.add(Duration(days: offset))),
                    ),
                  ActionChip(
                    avatar: const Icon(Icons.calendar_month_rounded, size: 18),
                    label: Text(DateFormat('EEE d MMM').format(_day)),
                    onPressed: _pickDay,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              SectionCard(
                title: 'Activities',
                icon: Icons.event_note_rounded,
                trailing: TextButton.icon(
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Add Activity'),
                  onPressed: () => _addOrEditActivity(repo, allReminders),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (dayActivities.isNotEmpty)
                      Text(
                        '$done done · $missed missed · ${dayActivities.length - done - missed} to do',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    if (dayActivities.isEmpty) const EmptyHint('Nothing planned for this day.'),
                    for (var i = 0; i < dayActivities.length; i++)
                      _ActivityRow(
                        activity: dayActivities[i],
                        status: statuses[i],
                        hasReminder: allReminders.any((r) => r.scheduleId == dayActivities[i].scheduleId),
                        onEdit: () => _addOrEditActivity(repo, allReminders, dayActivities[i]),
                        onDelete: () => _deleteActivity(repo, dayActivities[i], allReminders),
                        onMarkDone: () => runCaregiverWrite(
                          context,
                          repo.markScheduleCompleted(dayActivities[i].scheduleId, _now()),
                          success: 'Marked as done.',
                        ),
                      ),
                  ],
                ),
              ),
              SectionCard(
                title: 'Other Reminders',
                icon: Icons.notifications_active_rounded,
                trailing: TextButton.icon(
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Add Reminder'),
                  onPressed: () => _addReminder(repo),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (dayReminders.isEmpty) const EmptyHint('No separate reminders for this day.'),
                    for (final r in dayReminders)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Text(DateFormat.jm().format(r.triggerAt)),
                        title: Text(r.title),
                        subtitle: Text(r.status == 'acknowledged'
                            ? 'Acknowledged'
                            : r.status == 'postponed'
                                ? 'Snoozed'
                                : 'Upcoming'),
                        trailing: IconButton(
                          tooltip: 'Delete reminder',
                          icon: const Icon(Icons.delete_outline_rounded),
                          onPressed: () async {
                            if (await confirmDelete(context, title: 'Delete reminder?', message: r.title) &&
                                context.mounted) {
                              await runCaregiverWrite(context, repo.deleteReminder(r.reminderId),
                                  success: 'Reminder deleted.');
                            }
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ActivityRow extends StatelessWidget {
  const _ActivityRow({
    required this.activity,
    required this.status,
    required this.hasReminder,
    required this.onEdit,
    required this.onDelete,
    required this.onMarkDone,
  });

  final ScheduleActivity activity;
  final String status;
  final bool hasReminder;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onMarkDone;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      'completed' => ('Done', AppColors.calmSuccess),
      'missed' => ('Missed', AppColors.warmAmber),
      'postponed' => ('Later', AppColors.secondary),
      _ => ('To do', AppColors.primary),
    };
    final extras = [
      if (hasReminder) 'reminder',
      if (activity.assistanceRequested) 'asked for help',
    ];
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Text(DateFormat.jm().format(activity.scheduledAt), style: Theme.of(context).textTheme.titleSmall),
      title: Text(activity.title),
      subtitle: Text.rich(TextSpan(children: [
        TextSpan(text: label, style: TextStyle(color: color, fontWeight: FontWeight.w700)),
        if (extras.isNotEmpty) TextSpan(text: ' · ${extras.join(' · ')}'),
      ])),
      trailing: PopupMenuButton<String>(
        tooltip: 'Options for ${activity.title}',
        onSelected: (v) => switch (v) {
          'done' => onMarkDone(),
          'edit' => onEdit(),
          _ => onDelete(),
        },
        itemBuilder: (_) => [
          if (status != 'completed') const PopupMenuItem(value: 'done', child: Text('Mark as done')),
          const PopupMenuItem(value: 'edit', child: Text('Edit')),
          const PopupMenuItem(value: 'delete', child: Text('Delete')),
        ],
      ),
    );
  }
}

class _ActivityForm {
  const _ActivityForm({
    required this.title,
    required this.description,
    required this.time,
    required this.audio,
    required this.remindMinutesBefore,
    required this.repeatDays,
  });

  final String title;
  final String? description;
  final TimeOfDay time;
  final bool audio;
  final int? remindMinutesBefore;
  final int repeatDays;
}

class _ActivityDialog extends StatefulWidget {
  const _ActivityDialog({required this.day, this.existing});

  final DateTime day;
  final ScheduleActivity? existing;

  @override
  State<_ActivityDialog> createState() => _ActivityDialogState();
}

class _ActivityDialogState extends State<_ActivityDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.existing?.title);
  late final _description = TextEditingController(text: widget.existing?.description);
  late TimeOfDay _time = widget.existing != null
      ? TimeOfDay.fromDateTime(widget.existing!.scheduledAt)
      : const TimeOfDay(hour: 9, minute: 0);
  late bool _audio = widget.existing?.audioPromptEnabled ?? true;
  int? _remind = 0;
  bool _repeatWeek = false;

  bool get _isEdit => widget.existing != null;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(_isEdit ? 'Edit Activity' : 'Add Activity · ${DateFormat('EEE d MMM').format(widget.day)}'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _title,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Activity', hintText: 'e.g. Take morning tablets'),
                validator: requiredText,
              ),
              TextFormField(
                controller: _description,
                textCapitalization: TextCapitalization.sentences,
                decoration:
                    const InputDecoration(labelText: 'Details (optional)', hintText: 'e.g. The blue box, with water'),
              ),
              const SizedBox(height: AppSpacing.sm),
              OutlinedButton.icon(
                icon: const Icon(Icons.schedule_rounded),
                label: Text('Time: ${_time.format(context)}'),
                onPressed: () async {
                  final picked = await showTimePicker(context: context, initialTime: _time);
                  if (picked != null) setState(() => _time = picked);
                },
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Read aloud to the patient'),
                value: _audio,
                onChanged: (v) => setState(() => _audio = v),
              ),
              if (!_isEdit) ...[
                DropdownButtonFormField<int?>(
                  isExpanded: true,
                  initialValue: _remind,
                  decoration: const InputDecoration(labelText: 'Reminder'),
                  items: const [
                    DropdownMenuItem(value: null, child: Text('No reminder')),
                    DropdownMenuItem(value: 0, child: Text('At the time')),
                    DropdownMenuItem(value: 10, child: Text('10 minutes before')),
                    DropdownMenuItem(value: 30, child: Text('30 minutes before')),
                  ],
                  onChanged: (v) => setState(() => _remind = v),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Repeat every day for a week'),
                  value: _repeatWeek,
                  onChanged: (v) => setState(() => _repeatWeek = v ?? false),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
        FilledButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            Navigator.of(context).pop(_ActivityForm(
              title: _title.text.trim(),
              description: trimmedOrNull(_description.text),
              time: _time,
              audio: _audio,
              remindMinutesBefore: _isEdit ? null : _remind,
              repeatDays: !_isEdit && _repeatWeek ? 7 : 1,
            ));
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _ReminderForm {
  const _ReminderForm(this.title, this.spokenMessage, this.time);

  final String title;
  final String? spokenMessage;
  final TimeOfDay time;
}

class _ReminderDialog extends StatefulWidget {
  const _ReminderDialog();

  @override
  State<_ReminderDialog> createState() => _ReminderDialogState();
}

class _ReminderDialogState extends State<_ReminderDialog> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _spoken = TextEditingController();
  TimeOfDay _time = const TimeOfDay(hour: 10, minute: 0);

  @override
  void dispose() {
    _title.dispose();
    _spoken.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add Reminder'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _title,
              decoration: const InputDecoration(labelText: 'Reminder', hintText: 'e.g. Drink a glass of water'),
              validator: requiredText,
            ),
            TextFormField(
              controller: _spoken,
              decoration: const InputDecoration(labelText: 'Spoken message (optional)'),
            ),
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton.icon(
              icon: const Icon(Icons.schedule_rounded),
              label: Text('Time: ${_time.format(context)}'),
              onPressed: () async {
                final picked = await showTimePicker(context: context, initialTime: _time);
                if (picked != null) setState(() => _time = picked);
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
        FilledButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            Navigator.of(context).pop(_ReminderForm(_title.text.trim(), trimmedOrNull(_spoken.text), _time));
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}
