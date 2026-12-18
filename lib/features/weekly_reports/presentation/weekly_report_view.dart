import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/features/health_data/domain/sleep_status.dart';
import 'package:dementia_care/features/health_data/presentation/patient_health_card.dart';
import 'package:dementia_care/features/health_data/presentation/sleep_level_style.dart';
import 'package:dementia_care/features/weekly_reports/data/weekly_report_repository.dart';
import 'package:dementia_care/features/weekly_reports/domain/weekly_report.dart';
import 'package:dementia_care/features/weekly_reports/presentation/weekly_report_editor.dart';
import 'package:dementia_care/shared/widgets/hub_ui.dart';
import 'package:dementia_care/shared/widgets/non_diagnostic_notice.dart';

/// The week's figures: sleep with its colour ratings, activity, vitals, tasks
/// and games, plus the health notes.
class WeeklySnapshotView extends StatelessWidget {
  const WeeklySnapshotView({super.key, required this.snapshot});

  final WeeklySnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final s = snapshot;
    final textTheme = Theme.of(context).textTheme;
    final n = NumberFormat.decimalPattern();
    final rows = <(String, String)>[
      if (s.averageSleepMinutes != null)
        ('Average sleep', '${formatSleep(s.averageSleepMinutes!)} · ${s.nightsWithSleep} nights'),
      if (s.averageWakeUps != null) ('Wake-ups per night', s.averageWakeUps!.toStringAsFixed(1)),
      if (s.averageSteps != null) ('Average steps', n.format(s.averageSteps)),
      if (s.activeMinutes > 0) ('Active time', '${s.activeMinutes} min'),
      if (s.averageHeartRate != null) ('Average heart rate', '${s.averageHeartRate} bpm'),
      if (s.averageRestingHeartRate != null) ('Resting heart rate', '${s.averageRestingHeartRate} bpm'),
      if (s.averageOxygen != null) ('Blood oxygen', '${s.averageOxygen}% average · lowest ${s.lowestOxygen}%'),
      (
        'Daily tasks',
        '${s.tasksDone} of ${s.tasksPlanned} done${s.tasksMissed > 0 ? ' · ${s.tasksMissed} missed' : ''}'
      ),
      (
        'Games completed',
        '${s.gamesCompleted}${s.averageAccuracy == null ? '' : ' · ${(s.averageAccuracy! * 100).round()}% accuracy'}'
      ),
      ('Active days', '${s.activeDays} of 7'),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (s.nightsWithSleep > 0) ...[
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              for (final level in SleepLevel.values)
                if (s.nights(level) > 0)
                  SleepLevelBadge(
                      level: level,
                      text: '${level.short}: ${s.nights(level)} ${s.nights(level) == 1 ? 'night' : 'nights'}'),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
        ] else
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: Text('No sleep shared from the watch or band this week.', style: textTheme.bodyMedium),
          ),
        for (final r in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                    width: 170,
                    child: Text(r.$1, style: textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary))),
                Expanded(child: Text(r.$2, style: textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600))),
              ],
            ),
          ),
        for (final note in s.healthNotes)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_rounded, size: 18, color: AppColors.warmAmber),
                const SizedBox(width: AppSpacing.xs),
                Expanded(child: Text(note, style: textTheme.bodyMedium)),
              ],
            ),
          ),
      ],
    );
  }
}

/// A saved report, read-only. Caregivers can edit, share or delete it; the
/// assigned doctor can reply.
class WeeklyReportViewScreen extends StatefulWidget {
  const WeeklyReportViewScreen({super.key, required this.report, required this.patientName, this.forDoctor = false});

  final WeeklyReport report;
  final String patientName;
  final bool forDoctor;

  @override
  State<WeeklyReportViewScreen> createState() => _WeeklyReportViewScreenState();
}

class _WeeklyReportViewScreenState extends State<WeeklyReportViewScreen> {
  late WeeklyReport _report = widget.report;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _report.toPlainText(patientName: widget.patientName)));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Report copied. Paste it into a message or email.')),
    );
  }

  Future<void> _edit() async {
    final saved = await Navigator.of(context).push<WeeklyReport>(MaterialPageRoute(
      builder: (_) => WeeklyReportEditor(
        patientId: _report.patientId,
        patientName: widget.patientName,
        weekStart: _report.weekStart,
        existing: _report,
      ),
    ));
    if (saved != null && mounted) setState(() => _report = saved);
  }

  Future<void> _delete() async {
    final repo = context.read<WeeklyReportRepository?>();
    if (repo == null) return;
    final ok = await confirmDelete(
      context,
      title: 'Delete this report?',
      message:
          'The report for ${_report.weekLabel} will be removed${_report.sharedWithDoctor ? ', also for the doctor' : ''}.',
    );
    if (!ok || !mounted) return;
    final navigator = Navigator.of(context);
    if (await runWrite(context, repo.delete(_report.id), success: 'Report deleted.')) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final r = _report;
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: Text('Week of ${DateFormat('d MMM').format(r.weekStart)}'),
        actions: [
          IconButton(tooltip: 'Copy as text', icon: const Icon(Icons.copy_rounded), onPressed: _copy),
          if (!widget.forDoctor) ...[
            IconButton(tooltip: 'Edit', icon: const Icon(Icons.edit_rounded), onPressed: _edit),
            IconButton(tooltip: 'Delete', icon: const Icon(Icons.delete_outline_rounded), onPressed: _delete),
          ],
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          SectionCard(
            title: widget.patientName,
            icon: Icons.summarize_rounded,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(r.weekLabel, style: textTheme.titleMedium),
                Text('Prepared by ${r.authorName} · updated ${DateFormat('d MMM, h:mm a').format(r.updatedAt)}',
                    style: textTheme.bodyMedium),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    if (r.overall != null) OverallChip(overall: r.overall!),
                    if (!widget.forDoctor) SharedChip(shared: r.sharedWithDoctor),
                  ],
                ),
              ],
            ),
          ),
          SectionCard(
            title: 'The week in numbers',
            icon: Icons.insights_rounded,
            child: WeeklySnapshotView(snapshot: r.snapshot),
          ),
          if (r.events.isNotEmpty || r.eventNotes.trim().isNotEmpty)
            SectionCard(
              title: 'This week',
              icon: Icons.flag_rounded,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: [for (final e in r.events) Chip(label: Text(e.label))],
                  ),
                  if (r.eventNotes.trim().isNotEmpty) Text(r.eventNotes, style: textTheme.bodyLarge),
                ],
              ),
            ),
          for (final (title, icon, text) in [
            ('Mood & behaviour', Icons.mood_rounded, r.mood),
            ('Sleep (caregiver\'s notes)', Icons.bedtime_rounded, r.sleepNotes),
            ('Eating & drinking', Icons.restaurant_rounded, r.eatingNotes),
            ('Medicines', Icons.medication_rounded, r.medicineNotes),
            ('Good moments', Icons.favorite_rounded, r.highlights),
            ('Concerns', Icons.report_problem_rounded, r.concerns),
            ('Questions for the doctor', Icons.help_rounded, r.questionsForDoctor),
            ('Plan for next week', Icons.flag_circle_rounded, r.nextWeekPlan),
          ])
            if (text.trim().isNotEmpty)
              SectionCard(title: title, icon: icon, child: Text(text, style: textTheme.bodyLarge)),
          _DoctorReply(report: r, forDoctor: widget.forDoctor, onSaved: (updated) => setState(() => _report = updated)),
          const NonDiagnosticNotice(
            message: 'Watch and band figures are for awareness only, not medical measurements.',
          ),
        ],
      ),
    );
  }
}

class _DoctorReply extends StatefulWidget {
  const _DoctorReply({required this.report, required this.forDoctor, required this.onSaved});

  final WeeklyReport report;
  final bool forDoctor;
  final ValueChanged<WeeklyReport> onSaved;

  @override
  State<_DoctorReply> createState() => _DoctorReplyState();
}

class _DoctorReplyState extends State<_DoctorReply> {
  late final _controller = TextEditingController(text: widget.report.doctorComment ?? '');

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final repo = context.read<WeeklyReportRepository?>();
    final user = context.read<SessionController>().currentUser;
    if (repo == null || user == null) return;
    final text = _controller.text.trim();
    final ok = await runWrite(
      context,
      repo.saveDoctorComment(
        reportId: widget.report.id,
        comment: text,
        doctorUid: user.uid,
        doctorName: user.displayName,
      ),
      success: 'Reply saved. The caregiver can see it.',
    );
    if (ok) {
      final r = widget.report;
      widget.onSaved(WeeklyReport(
        patientId: r.patientId,
        weekStart: r.weekStart,
        authorUid: r.authorUid,
        authorName: r.authorName,
        snapshot: r.snapshot,
        createdAt: r.createdAt,
        updatedAt: r.updatedAt,
        overall: r.overall,
        events: r.events,
        eventNotes: r.eventNotes,
        mood: r.mood,
        sleepNotes: r.sleepNotes,
        eatingNotes: r.eatingNotes,
        medicineNotes: r.medicineNotes,
        highlights: r.highlights,
        concerns: r.concerns,
        questionsForDoctor: r.questionsForDoctor,
        nextWeekPlan: r.nextWeekPlan,
        sharedWithDoctor: r.sharedWithDoctor,
        sharedAt: r.sharedAt,
        doctorComment: text,
        reviewedAt: DateTime.now(),
        reviewedByName: user.displayName,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.report;
    final textTheme = Theme.of(context).textTheme;
    final hasReply = r.doctorComment != null && r.doctorComment!.trim().isNotEmpty;
    if (!widget.forDoctor) {
      if (!hasReply) return const SizedBox.shrink();
      return SectionCard(
        title: 'Doctor\'s reply',
        icon: Icons.medical_services_rounded,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(r.doctorComment!, style: textTheme.bodyLarge),
            if (r.reviewedByName != null || r.reviewedAt != null)
              Text(
                [
                  if (r.reviewedByName != null) r.reviewedByName!,
                  if (r.reviewedAt != null) DateFormat('d MMM, h:mm a').format(r.reviewedAt!),
                ].join(' · '),
                style: textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary),
              ),
          ],
        ),
      );
    }
    return SectionCard(
      title: 'Your reply to the caregiver',
      icon: Icons.medical_services_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _controller,
            minLines: 3,
            maxLines: 8,
            maxLength: 2000,
            decoration: const InputDecoration(
              hintText: 'Advice, answers to their questions, or what to watch for next week',
              border: OutlineInputBorder(),
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              icon: const Icon(Icons.send_rounded),
              label: Text(hasReply ? 'Update Reply' : 'Send Reply'),
              onPressed: _save,
            ),
          ),
        ],
      ),
    );
  }
}

class OverallChip extends StatelessWidget {
  const OverallChip({super.key, required this.overall});

  final WeekOverall overall;

  @override
  Widget build(BuildContext context) {
    final (color, icon) = switch (overall) {
      WeekOverall.good => (AppColors.sleepGreen, Icons.sentiment_satisfied_rounded),
      WeekOverall.mixed => (AppColors.sleepYellow, Icons.sentiment_neutral_rounded),
      WeekOverall.difficult => (AppColors.sleepRed, Icons.sentiment_dissatisfied_rounded),
    };
    return Chip(avatar: Icon(icon, color: color), label: Text(overall.label));
  }
}

class SharedChip extends StatelessWidget {
  const SharedChip({super.key, required this.shared});

  final bool shared;

  @override
  Widget build(BuildContext context) => Chip(
        avatar: Icon(
          shared ? Icons.lock_open_rounded : Icons.lock_rounded,
          color: shared ? AppColors.calmSuccess : AppColors.textSecondary,
        ),
        label: Text(shared ? 'Shared with doctor' : 'Draft · only caregivers can see it'),
      );
}
