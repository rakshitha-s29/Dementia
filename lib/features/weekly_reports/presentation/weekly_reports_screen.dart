import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/features/health_data/domain/sleep_status.dart';
import 'package:dementia_care/features/health_data/presentation/patient_health_card.dart';
import 'package:dementia_care/features/health_data/presentation/sleep_level_style.dart';
import 'package:dementia_care/features/weekly_reports/data/weekly_report_repository.dart';
import 'package:dementia_care/features/weekly_reports/domain/weekly_report.dart';
import 'package:dementia_care/features/weekly_reports/presentation/weekly_report_editor.dart';
import 'package:dementia_care/features/weekly_reports/presentation/weekly_report_view.dart';
import 'package:dementia_care/shared/widgets/hub_ui.dart';

/// A patient's weekly reports. Caregivers prepare and edit them; the assigned
/// doctor sees the ones shared with them and can reply.
class WeeklyReportsScreen extends StatelessWidget {
  const WeeklyReportsScreen({
    super.key,
    required this.patientId,
    this.patientName,
    this.forDoctor = false,
    this.clock,
  });

  final String patientId;
  final String? patientName;
  final bool forDoctor;
  final DateTime Function()? clock;

  String get _name => patientName ?? 'Patient';

  Future<void> _prepare(BuildContext context, List<WeeklyReport> existing) async {
    final now = (clock ?? DateTime.now)();
    final week = await _pickWeek(context, existing, now);
    if (week == null || !context.mounted) return;
    final current = existing.where((r) => r.weekStart == week).firstOrNull;
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => WeeklyReportEditor(
        patientId: patientId,
        patientName: _name,
        weekStart: week,
        existing: current,
        clock: clock,
      ),
    ));
  }

  /// The last 8 weeks, newest first, saying which already have a report.
  Future<DateTime?> _pickWeek(BuildContext context, List<WeeklyReport> existing, DateTime now) {
    final thisMonday = mondayOf(now);
    final suggested = defaultReportWeek(now);
    final weeks = [for (var i = 0; i < 8; i++) thisMonday.subtract(Duration(days: 7 * i))];
    return showDialog<DateTime>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: const Text('Which week?'),
        children: [
          for (final w in weeks)
            SimpleDialogOption(
              onPressed: () => Navigator.of(dialogContext).pop(w),
              child: Row(
                children: [
                  Icon(
                    existing.any((r) => r.weekStart == w) ? Icons.edit_note_rounded : Icons.add_rounded,
                    color: w == suggested ? AppColors.primary : AppColors.textSecondary,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(weekLabelFor(w), style: TextStyle(fontWeight: w == suggested ? FontWeight.w700 : null)),
                        Text(
                          [
                            if (w == thisMonday) 'This week so far',
                            if (w == thisMonday.subtract(const Duration(days: 7))) 'Last week',
                            if (existing.any((r) => r.weekStart == w)) 'Report written: edit it',
                          ].join(' · '),
                          style: Theme.of(dialogContext).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<WeeklyReportRepository?>();
    final title = 'Weekly Reports · $_name';
    if (repo == null) {
      return Scaffold(
        appBar: AppBar(title: Text(title)),
        body: const Padding(padding: EdgeInsets.all(AppSpacing.md), child: OfflineSetupNotice()),
      );
    }
    return KeyedStreamBuilder<List<WeeklyReport>>(
      streamKey: '$patientId $forDoctor',
      create: () => repo.watchReports(patientId, sharedOnly: forDoctor),
      builder: (context, snap) {
        final reports = snap.data ?? const <WeeklyReport>[];
        return Scaffold(
          appBar: AppBar(title: Text(title)),
          floatingActionButton: forDoctor || !snap.hasData
              ? null
              : FloatingActionButton.extended(
                  icon: const Icon(Icons.edit_note_rounded),
                  label: const Text('Prepare Weekly Report'),
                  onPressed: () => _prepare(context, reports),
                ),
          body: !snap.hasData
              ? Center(
                  child: snap.hasError
                      ? Padding(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: Text('Could not load reports: ${snap.error}'),
                        )
                      : const CircularProgressIndicator(),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md, 96),
                  children: [
                    Text(
                      forDoctor
                          ? 'Weekly summaries that $_name\'s caregivers chose to share with you. You can reply to each.'
                          : 'Once a week, write down how $_name has been. Sleep, activity, tasks and games are filled '
                              'in for you; add what only you know, then share it with the doctor when you\'re ready.',
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    if (reports.isEmpty)
                      EmptyHint(forDoctor ? 'No weekly reports shared yet.' : 'No weekly reports yet.')
                    else
                      for (final r in reports) _ReportTile(report: r, patientName: _name, forDoctor: forDoctor),
                  ],
                ),
        );
      },
    );
  }
}

class _ReportTile extends StatelessWidget {
  const _ReportTile({required this.report, required this.patientName, required this.forDoctor});

  final WeeklyReport report;
  final String patientName;
  final bool forDoctor;

  @override
  Widget build(BuildContext context) {
    final r = report;
    final s = r.snapshot;
    final textTheme = Theme.of(context).textTheme;
    final hasReply = r.doctorComment != null && r.doctorComment!.trim().isNotEmpty;
    final worst = SleepLevel.values.reversed.where((l) => s.nights(l) > 0).firstOrNull;
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => WeeklyReportViewScreen(report: r, patientName: patientName, forDoctor: forDoctor),
        )),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text(r.weekLabel, style: textTheme.titleMedium)),
                  const Icon(Icons.chevron_right_rounded),
                ],
              ),
              Text(
                [
                  if (s.averageSleepMinutes != null) 'Sleep ${formatSleep(s.averageSleepMinutes!)} a night',
                  if (s.averageSteps != null) '${NumberFormat.decimalPattern().format(s.averageSteps)} steps a day',
                  '${s.tasksDone}/${s.tasksPlanned} tasks',
                ].join(' · '),
                style: textTheme.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: [
                  if (r.overall != null) OverallChip(overall: r.overall!),
                  if (worst != null && worst != SleepLevel.good)
                    SleepLevelBadge(
                      level: worst,
                      text: 'Sleep: ${s.nights(worst)} ${s.nights(worst) == 1 ? 'night' : 'nights'} '
                          '${worst.short.toLowerCase()}',
                    ),
                  for (final e in r.events.take(3)) Chip(label: Text(e.label)),
                  if (!forDoctor) SharedChip(shared: r.sharedWithDoctor),
                  if (hasReply)
                    Chip(
                      avatar: Icon(Icons.medical_services_rounded, color: AppColors.secondary),
                      label: Text(forDoctor ? 'You replied' : 'Doctor replied'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
