import 'dart:async';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/services/offline_write.dart';
import 'package:dementia_care/core/services/patient_speech.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/features/schedule/domain/patient_task_status.dart';
import 'package:dementia_care/shared/models/models.dart';
import 'package:dementia_care/shared/repositories/patient_data_repository.dart';
import 'package:dementia_care/shared/widgets/caregiver_help_action.dart';
import 'package:dementia_care/shared/widgets/patient_empty_state.dart';
import 'package:dementia_care/l10n/l10n.dart';

/// Gentle visual + spoken reminders with Got It / Later / Ask for Help actions.
///
/// Due reminders are announced aloud while this screen is open. Background
/// alarms (app closed) are delivered by push notifications in a later phase.
class RemindersScreen extends StatefulWidget {
  const RemindersScreen({super.key, this.clock});

  /// Optional clock override for tests.
  final DateTime Function()? clock;

  @override
  State<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends State<RemindersScreen> {
  PatientDataRepository? _repository;
  String? _patientId;
  Stream<List<ReminderItem>>? _stream;
  List<ReminderItem> _latest = const [];
  final Set<String> _announced = {};
  final Set<String> _busyIds = {};
  Timer? _ticker;

  DateTime _now() => (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) return;
      setState(() {});
      _announceDue();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final repository = context.watch<PatientDataRepository?>();
    final patientId = context.watch<SessionController>().activePatientId;
    if (repository != _repository || patientId != _patientId) {
      _repository = repository;
      _patientId = patientId;
      _stream = (repository != null && patientId != null) ? repository.watchReminders(patientId) : null;
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  String _dueKey(ReminderItem r) => '${r.reminderId}@${PatientTaskStatus.reminderDueAt(r).millisecondsSinceEpoch}';

  /// Speaks each newly-due reminder once (a snoozed reminder speaks again).
  void _announceDue() {
    final now = _now();
    final due =
        _latest.where((r) => PatientTaskStatus.isReminderDue(r, now) && !_announced.contains(_dueKey(r))).toList();
    if (due.isEmpty) return;
    _announced.addAll(due.map(_dueKey));
    final text = due.map((r) => r.spokenMessage?.isNotEmpty == true ? r.spokenMessage! : r.title).join('. ');
    context.speakAloud(context.l10n.reminderSpeech(text), announceWhenOff: false);
  }

  Future<void> _update(
    ReminderItem reminder, {
    required String status,
    DateTime? postponedUntil,
    required String spokenConfirmation,
  }) async {
    final repository = _repository;
    if (repository == null || _busyIds.contains(reminder.reminderId)) return;
    setState(() => _busyIds.add(reminder.reminderId));
    try {
      await confirmOrQueue(repository.updateReminderStatus(
        reminderId: reminder.reminderId,
        status: status,
        postponedUntil: postponedUntil,
      ));
      if (!mounted) return;
      await context.speakAloud(spokenConfirmation, announceWhenOff: false);
    } catch (error) {
      debugPrint('Reminder update failed: $error');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.couldNotSave)),
      );
    } finally {
      if (mounted) setState(() => _busyIds.remove(reminder.reminderId));
    }
  }

  void _acknowledge(ReminderItem r) => _update(
        r,
        status: 'acknowledged',
        spokenConfirmation: context.l10n.thankYou,
      );

  void _snooze(ReminderItem r) => _update(
        r,
        status: 'postponed',
        postponedUntil: _now().add(PatientTaskStatus.reminderSnooze),
        spokenConfirmation: context.l10n.reminderSnoozeSpeech,
      );

  void _askForHelp(ReminderItem r) => sendCaregiverHelpAlert(
        context,
        title: 'Help requested',
        body: 'Help is needed with the reminder "${r.title}".',
      );

  void _speak(ReminderItem r) {
    final when = DateFormat.jm(context.localeTag).format(PatientTaskStatus.reminderDueAt(r));
    final message = r.spokenMessage?.isNotEmpty == true ? r.spokenMessage! : r.title;
    context.speakAloud(context.l10n.reminderAtSpeech(message, when));
  }

  @override
  Widget build(BuildContext context) {
    final now = _now();
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.remindersTitle)),
      body: SafeArea(
        child: _stream == null
            ? PatientEmptyState(
                icon: Icons.notifications_active_rounded,
                title: context.l10n.remindersNoneTitle,
                message: context.l10n.remindersNoneMessage,
              )
            : StreamBuilder<List<ReminderItem>>(
                stream: _stream,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return PatientEmptyState(
                      icon: Icons.cloud_off_rounded,
                      title: context.l10n.remindersLoadErrorTitle,
                      message: context.l10n.checkConnection,
                    );
                  }

                  final all = snapshot.data ?? const <ReminderItem>[];
                  if (!identical(all, _latest)) {
                    _latest = all;
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted) _announceDue();
                    });
                  }

                  final open = PatientTaskStatus.openReminders(all);
                  final dueNow = open.where((r) => PatientTaskStatus.isReminderDue(r, now)).toList();
                  final later = open.where((r) => !PatientTaskStatus.isReminderDue(r, now)).toList();
                  final doneToday = all
                      .where((r) => r.status == 'acknowledged' && PatientTaskStatus.isSameDay(r.updatedAt, now))
                      .toList();

                  if (open.isEmpty && doneToday.isEmpty) {
                    return PatientEmptyState(
                      icon: Icons.notifications_none_rounded,
                      title: context.l10n.remindersAllSetTitle,
                      message: context.l10n.remindersAllSetMessage,
                    );
                  }

                  return ListView(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    children: [
                      if (dueNow.isNotEmpty) ...[
                        Text(context.l10n.remindersNow, style: textTheme.titleLarge),
                        const SizedBox(height: AppSpacing.sm),
                        for (final r in dueNow)
                          _ReminderCard(
                            reminder: r,
                            isDue: true,
                            busy: _busyIds.contains(r.reminderId),
                            onAcknowledge: () => _acknowledge(r),
                            onSnooze: () => _snooze(r),
                            onHelp: () => _askForHelp(r),
                            onSpeak: () => _speak(r),
                          ),
                      ],
                      if (later.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.sm),
                        Text(context.l10n.remindersComingUp, style: textTheme.titleLarge),
                        const SizedBox(height: AppSpacing.sm),
                        for (final r in later)
                          _ReminderCard(
                            reminder: r,
                            isDue: false,
                            busy: _busyIds.contains(r.reminderId),
                            onAcknowledge: () => _acknowledge(r),
                            onSnooze: () => _snooze(r),
                            onHelp: () => _askForHelp(r),
                            onSpeak: () => _speak(r),
                          ),
                      ],
                      if (doneToday.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.sm),
                        Text(context.l10n.remindersDoneToday, style: textTheme.titleLarge),
                        for (final r in doneToday)
                          ListTile(
                            leading: const Icon(Icons.check_circle_rounded, color: AppColors.calmSuccess, size: 30),
                            title: Text(r.title, style: textTheme.titleMedium),
                          ),
                      ],
                    ],
                  );
                },
              ),
      ),
    );
  }
}

class _ReminderCard extends StatelessWidget {
  const _ReminderCard({
    required this.reminder,
    required this.isDue,
    required this.busy,
    required this.onAcknowledge,
    required this.onSnooze,
    required this.onHelp,
    required this.onSpeak,
  });

  final ReminderItem reminder;
  final bool isDue;
  final bool busy;
  final VoidCallback onAcknowledge;
  final VoidCallback onSnooze;
  final VoidCallback onHelp;
  final VoidCallback onSpeak;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final dueAt = PatientTaskStatus.reminderDueAt(reminder);

    return Card(
      color: isDue ? AppColors.warmAmberSoft : null,
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  isDue ? Icons.notifications_active_rounded : Icons.notifications_rounded,
                  color: isDue ? AppColors.warmAmber : AppColors.primary,
                  size: 30,
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  DateFormat.jm(context.localeTag).format(dueAt),
                  style: textTheme.titleLarge?.copyWith(
                    color: isDue ? AppColors.warmAmber : AppColors.primary,
                  ),
                ),
                const Spacer(),
                IconButton(
                  tooltip: context.l10n.remindersListen,
                  icon: const Icon(Icons.volume_up_rounded, size: 28),
                  onPressed: onSpeak,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(reminder.title, style: textTheme.headlineSmall),
            if (reminder.spokenMessage?.isNotEmpty == true && reminder.spokenMessage != reminder.title) ...[
              const SizedBox(height: 4),
              Text(reminder.spokenMessage!, style: textTheme.bodyLarge),
            ],
            if (reminder.status == 'postponed') ...[
              const SizedBox(height: 4),
              Text(context.l10n.remindersMovedLater, style: textTheme.bodyMedium?.copyWith(color: AppColors.secondary)),
            ],
            const SizedBox(height: AppSpacing.sm),
            ElevatedButton.icon(
              icon: const Icon(Icons.check_rounded),
              label: Text(context.l10n.remindersGotIt),
              onPressed: busy ? null : onAcknowledge,
            ),
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.snooze_rounded),
                    label: Text(context.l10n.reminders15Min),
                    onPressed: busy ? null : onSnooze,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.support_agent_rounded),
                    label: Text(context.l10n.askForHelp),
                    onPressed: busy ? null : onHelp,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
