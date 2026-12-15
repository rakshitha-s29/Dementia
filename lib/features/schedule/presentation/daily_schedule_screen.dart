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

/// Today's activities with simple Done / Later / I Need Help actions.
class DailyScheduleScreen extends StatefulWidget {
  const DailyScheduleScreen({super.key, this.clock});

  /// Optional clock override for tests.
  final DateTime Function()? clock;

  @override
  State<DailyScheduleScreen> createState() => _DailyScheduleScreenState();
}

class _DailyScheduleScreenState extends State<DailyScheduleScreen> {
  PatientDataRepository? _repository;
  String? _patientId;
  Stream<List<ScheduleActivity>>? _stream;
  final Set<String> _missedInFlight = {};
  final Set<String> _busyIds = {};
  Timer? _ticker;

  DateTime _now() => (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    // Re-evaluate overdue activities every minute while the screen is open.
    _ticker = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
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
      _stream = (repository != null && patientId != null)
          ? repository.watchSchedules(patientId)
          : null;
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  /// Persists newly-overdue activities as missed and tells the caregiver once.
  void _recordMissed(List<ScheduleActivity> activities) {
    final repository = _repository;
    if (repository == null) return;
    final missed = PatientTaskStatus.newlyMissed(activities, _now())
        .where((a) => !_missedInFlight.contains(a.scheduleId))
        .toList();
    if (missed.isEmpty) return;

    final session = context.read<SessionController>();
    final caregiverUid = session.activePatient?.primaryCaregiverUid ?? '';
    for (final activity in missed) {
      _missedInFlight.add(activity.scheduleId);
      () async {
        try {
          await repository.updateScheduleStatus(
            scheduleId: activity.scheduleId,
            status: 'missed',
          );
          // Only alert for today's items so a backlog of old ones never floods
          // the caregiver; older items are still recorded as missed.
          if (caregiverUid.isNotEmpty &&
              PatientTaskStatus.isSameDay(activity.scheduledAt, _now())) {
            await repository.sendAssistanceNotification(
              recipientUid: caregiverUid,
              patientId: activity.patientId,
              title: 'Missed activity',
              body:
                  '${activity.title} (${DateFormat.jm().format(activity.scheduledAt)}) was not marked done.',
              type: 'missed_activity',
            );
          }
        } catch (error) {
          // Allow a retry on the next rebuild if the write failed.
          _missedInFlight.remove(activity.scheduleId);
          debugPrint('Missed activity update failed: $error');
        }
      }();
    }
  }

  Future<void> _runAction(
    ScheduleActivity activity,
    Future<void> Function(PatientDataRepository repo) action, {
    required String spokenConfirmation,
  }) async {
    final repository = _repository;
    if (repository == null || _busyIds.contains(activity.scheduleId)) return;
    setState(() => _busyIds.add(activity.scheduleId));
    try {
      await confirmOrQueue(action(repository));
      if (!mounted) return;
      await context.speakAloud(spokenConfirmation, announceWhenOff: false);
    } catch (error) {
      debugPrint('Schedule update failed: $error');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save that just now. Please try again.')),
      );
    } finally {
      if (mounted) setState(() => _busyIds.remove(activity.scheduleId));
    }
  }

  void _markDone(ScheduleActivity activity) => _runAction(
        activity,
        (repo) => repo.updateScheduleStatus(
          scheduleId: activity.scheduleId,
          status: 'completed',
          completedAt: _now(),
        ),
        spokenConfirmation: 'Well done. ${activity.title} is marked as done.',
      );

  void _postpone(ScheduleActivity activity) => _runAction(
        activity,
        (repo) => repo.updateScheduleStatus(
          scheduleId: activity.scheduleId,
          status: 'postponed',
        ),
        spokenConfirmation: 'Okay. We will do ${activity.title} a little later.',
      );

  Future<void> _requestHelp(ScheduleActivity activity) async {
    final repository = _repository;
    if (repository == null) return;
    try {
      await confirmOrQueue(repository.updateScheduleStatus(
        scheduleId: activity.scheduleId,
        status: activity.status,
        assistanceRequested: true,
      ));
    } catch (error) {
      debugPrint('Assistance flag update failed: $error');
    }
    if (!mounted) return;
    await sendCaregiverHelpAlert(
      context,
      title: 'Help requested',
      body: 'Help is needed with "${activity.title}".',
    );
  }

  void _speakActivity(ScheduleActivity activity) {
    final time = DateFormat.jm().format(activity.scheduledAt);
    final description =
        (activity.description?.isNotEmpty ?? false) ? ' ${activity.description}.' : '';
    context.speakAloud('At $time, ${activity.title}.$description');
  }

  void _speakSummary(List<ScheduleActivity> today) {
    final now = _now();
    final dateText = DateFormat('EEEE, d MMMM y').format(now);
    final open = today
        .where((a) =>
            PatientTaskStatus.isOpenSchedule(PatientTaskStatus.effectiveScheduleStatus(a, now)))
        .toList();
    final next = open.isEmpty
        ? 'There is nothing else planned for today.'
        : 'Next is ${open.first.title} at ${DateFormat.jm().format(open.first.scheduledAt)}.';
    context.speakAloud('Today is $dateText. $next');
  }

  @override
  Widget build(BuildContext context) {
    final now = _now();
    final textTheme = Theme.of(context).textTheme;

    return StreamBuilder<List<ScheduleActivity>>(
      stream: _stream,
      builder: (context, snapshot) {
        final today = PatientTaskStatus.todaysActivities(snapshot.data ?? const [], now);
        if (snapshot.hasData) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _recordMissed(snapshot.data!);
          });
        }

        Widget body;
        if (_stream == null) {
          body = const PatientEmptyState(
            icon: Icons.calendar_today_rounded,
            title: 'No Schedule Yet',
            message: 'Your caregiver can add your daily activities here.',
          );
        } else if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
          body = const Center(child: CircularProgressIndicator());
        } else if (snapshot.hasError) {
          body = const PatientEmptyState(
            icon: Icons.cloud_off_rounded,
            title: 'Could Not Load Today’s Plan',
            message: 'Please check the internet connection and try again.',
          );
        } else {
          final completed = today.where((a) => a.status == 'completed').length;
          final missed = today
              .where((a) => PatientTaskStatus.effectiveScheduleStatus(a, now) == 'missed')
              .length;
          final remaining = today.length - completed - missed;

          body = ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              _DateHeader(now: now),
              const SizedBox(height: AppSpacing.md),
              if (today.isEmpty)
                const PatientEmptyState(
                  icon: Icons.event_available_rounded,
                  title: 'Nothing Planned Today',
                  message: 'Enjoy a restful day.',
                )
              else ...[
                _ProgressSummary(
                  completed: completed,
                  remaining: remaining,
                  missed: missed,
                ),
                const SizedBox(height: AppSpacing.md),
                Text('Today’s Activities', style: textTheme.titleLarge),
                const SizedBox(height: AppSpacing.sm),
                for (final activity in today)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: _ActivityCard(
                      activity: activity,
                      status: PatientTaskStatus.effectiveScheduleStatus(activity, now),
                      busy: _busyIds.contains(activity.scheduleId),
                      onDone: () => _markDone(activity),
                      onLater: () => _postpone(activity),
                      onHelp: () => _requestHelp(activity),
                      onSpeak: () => _speakActivity(activity),
                    ),
                  ),
              ],
            ],
          );
        }

        return Scaffold(
          appBar: AppBar(
            title: const Text('Daily Schedule'),
            actions: [
              IconButton(
                tooltip: 'Read today’s plan aloud',
                icon: const Icon(Icons.volume_up_rounded, size: 28),
                onPressed: () => _speakSummary(today),
              ),
            ],
          ),
          body: SafeArea(child: body),
        );
      },
    );
  }
}

class _DateHeader extends StatelessWidget {
  const _DateHeader({required this.now});

  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.primarySoft,
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(DateFormat('EEEE').format(now), style: textTheme.headlineMedium),
          const SizedBox(height: 4),
          Text(
            DateFormat('d MMMM y').format(now),
            style: textTheme.titleLarge?.copyWith(color: AppColors.primary),
          ),
        ],
      ),
    );
  }
}

class _ProgressSummary extends StatelessWidget {
  const _ProgressSummary({
    required this.completed,
    required this.remaining,
    required this.missed,
  });

  final int completed;
  final int remaining;
  final int missed;

  @override
  Widget build(BuildContext context) {
    Widget tile(String label, int value, Color color, Color background) {
      return Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            children: [
              Text(
                '$value',
                style: Theme.of(context)
                    .textTheme
                    .headlineMedium
                    ?.copyWith(color: color, fontWeight: FontWeight.w700),
              ),
              Text(label, style: Theme.of(context).textTheme.bodyLarge),
            ],
          ),
        ),
      );
    }

    return Row(
      children: [
        tile('Done', completed, AppColors.calmSuccess, AppColors.calmSuccessSoft),
        const SizedBox(width: AppSpacing.sm),
        tile('To Do', remaining, AppColors.primary, AppColors.primarySoft),
        const SizedBox(width: AppSpacing.sm),
        tile('Missed', missed, AppColors.warmAmber, AppColors.warmAmberSoft),
      ],
    );
  }
}

class _ActivityCard extends StatelessWidget {
  const _ActivityCard({
    required this.activity,
    required this.status,
    required this.busy,
    required this.onDone,
    required this.onLater,
    required this.onHelp,
    required this.onSpeak,
  });

  final ScheduleActivity activity;
  final String status;
  final bool busy;
  final VoidCallback onDone;
  final VoidCallback onLater;
  final VoidCallback onHelp;
  final VoidCallback onSpeak;

  (String, Color, Color, IconData) get _statusStyle => switch (status) {
        'completed' => ('Done', AppColors.calmSuccess, AppColors.calmSuccessSoft, Icons.check_circle_rounded),
        'missed' => ('Missed', AppColors.warmAmber, AppColors.warmAmberSoft, Icons.history_rounded),
        'postponed' => ('Later', AppColors.secondary, AppColors.secondarySoft, Icons.schedule_rounded),
        _ => ('To Do', AppColors.primary, AppColors.primarySoft, Icons.radio_button_unchecked_rounded),
      };

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final (label, color, background, icon) = _statusStyle;
    final isOpen = PatientTaskStatus.isOpenSchedule(status);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text(
                  DateFormat.jm().format(activity.scheduledAt),
                  style: textTheme.titleLarge?.copyWith(color: AppColors.primary),
                ),
                const Spacer(),
                Chip(
                  avatar: Icon(icon, size: 18, color: color),
                  label: Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w700)),
                  backgroundColor: background,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(activity.title, style: textTheme.headlineSmall),
            if (activity.description?.isNotEmpty ?? false) ...[
              const SizedBox(height: 4),
              Text(activity.description!, style: textTheme.bodyLarge),
            ],
            if (activity.assistanceRequested) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Your caregiver has been asked to help.',
                style: textTheme.bodyLarge?.copyWith(color: AppColors.secondary),
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            if (activity.audioPromptEnabled)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  icon: const Icon(Icons.volume_up_rounded),
                  label: const Text('Listen'),
                  onPressed: onSpeak,
                ),
              ),
            if (isOpen) ...[
              ElevatedButton.icon(
                icon: const Icon(Icons.check_rounded),
                label: const Text('Done'),
                onPressed: busy ? null : onDone,
              ),
              const SizedBox(height: AppSpacing.xs),
              Row(
                children: [
                  if (status != 'postponed') ...[
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.schedule_rounded),
                        label: const Text('Later'),
                        onPressed: busy ? null : onLater,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                  ],
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.support_agent_rounded),
                      label: const Text('I Need Help'),
                      onPressed: busy ? null : onHelp,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
