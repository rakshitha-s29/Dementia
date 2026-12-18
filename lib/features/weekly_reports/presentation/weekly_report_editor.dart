import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/features/caregiver/data/caregiver_repository.dart';
import 'package:dementia_care/features/health_data/data/health_repository.dart';
import 'package:dementia_care/features/health_data/domain/daily_health.dart';
import 'package:dementia_care/features/health_data/domain/sleep_status.dart';
import 'package:dementia_care/features/reports/domain/engagement_report.dart';
import 'package:dementia_care/features/weekly_reports/data/weekly_report_repository.dart';
import 'package:dementia_care/features/weekly_reports/domain/weekly_report.dart';
import 'package:dementia_care/features/weekly_reports/presentation/weekly_report_view.dart';
import 'package:dementia_care/shared/models/models.dart';
import 'package:dementia_care/shared/widgets/hub_ui.dart';

/// The caregiver prepares (or edits) the report for one week. The figures
/// are filled in from the watch or band, the schedule and the games; the
/// caregiver adds what only they know. Pops with the saved report.
class WeeklyReportEditor extends StatefulWidget {
  const WeeklyReportEditor({
    super.key,
    required this.patientId,
    required this.patientName,
    required this.weekStart,
    this.existing,
    this.clock,
  });

  final String patientId;
  final String patientName;
  final DateTime weekStart;
  final WeeklyReport? existing;
  final DateTime Function()? clock;

  @override
  State<WeeklyReportEditor> createState() => _WeeklyReportEditorState();
}

/// The caregiver's free-text fields, with a hint that says what to write.
enum _Field {
  mood('Mood & behaviour', Icons.mood_rounded,
      'How were they most days? Calm, cheerful, anxious, restless? Any times of day that were harder?'),
  sleep('Sleep', Icons.bedtime_rounded,
      'Anything the band doesn\'t show: naps, waking confused, getting up at night, bad dreams.'),
  eating('Eating & drinking', Icons.restaurant_rounded, 'Appetite, enough water, trouble swallowing, weight change.'),
  medicine('Medicines', Icons.medication_rounded, 'Taken as prescribed? Missed or refused doses? Any side effects?'),
  highlights('Good moments', Icons.favorite_rounded,
      'What went well: visits, outings, a game they enjoyed, a memory they shared.'),
  concerns('Concerns', Icons.report_problem_rounded, 'Anything that worried you or is new this week.'),
  questions('Questions for the doctor', Icons.help_rounded, 'What would you like the doctor to answer or check?'),
  plan('Plan for next week', Icons.flag_circle_rounded, 'Routines to keep, things to try, appointments coming up.');

  const _Field(this.title, this.icon, this.hint);

  final String title;
  final IconData icon;
  final String hint;
}

class _WeeklyReportEditorState extends State<WeeklyReportEditor> {
  late final Map<_Field, TextEditingController> _text;
  late final TextEditingController _eventNotes;
  WeekOverall? _overall;
  late final Set<WeekEvent> _events;
  late bool _share;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _text = {
      _Field.mood: TextEditingController(text: e?.mood ?? ''),
      _Field.sleep: TextEditingController(text: e?.sleepNotes ?? ''),
      _Field.eating: TextEditingController(text: e?.eatingNotes ?? ''),
      _Field.medicine: TextEditingController(text: e?.medicineNotes ?? ''),
      _Field.highlights: TextEditingController(text: e?.highlights ?? ''),
      _Field.concerns: TextEditingController(text: e?.concerns ?? ''),
      _Field.questions: TextEditingController(text: e?.questionsForDoctor ?? ''),
      _Field.plan: TextEditingController(text: e?.nextWeekPlan ?? ''),
    };
    _eventNotes = TextEditingController(text: e?.eventNotes ?? '');
    _overall = e?.overall;
    _events = {...?e?.events};
    _share = e?.sharedWithDoctor ?? false;
  }

  @override
  void dispose() {
    for (final c in _text.values) {
      c.dispose();
    }
    _eventNotes.dispose();
    super.dispose();
  }

  Future<void> _save(WeeklySnapshot snapshot) async {
    final repo = context.read<WeeklyReportRepository?>();
    final user = context.read<SessionController>().currentUser;
    if (repo == null || user == null) return;
    final now = (widget.clock ?? DateTime.now)();
    final e = widget.existing;
    String t(_Field f) => _text[f]!.text.trim();
    final report = WeeklyReport(
      patientId: widget.patientId,
      weekStart: widget.weekStart,
      authorUid: e?.authorUid ?? user.uid,
      authorName: e?.authorName ?? user.displayName,
      snapshot: snapshot,
      createdAt: e?.createdAt ?? now,
      updatedAt: now,
      overall: _overall,
      events: [
        for (final ev in WeekEvent.values)
          if (_events.contains(ev)) ev
      ],
      eventNotes: _eventNotes.text.trim(),
      mood: t(_Field.mood),
      sleepNotes: t(_Field.sleep),
      eatingNotes: t(_Field.eating),
      medicineNotes: t(_Field.medicine),
      highlights: t(_Field.highlights),
      concerns: t(_Field.concerns),
      questionsForDoctor: t(_Field.questions),
      nextWeekPlan: t(_Field.plan),
      sharedWithDoctor: _share,
      sharedAt: _share ? (e?.sharedAt ?? now) : null,
      doctorComment: e?.doctorComment,
      reviewedAt: e?.reviewedAt,
      reviewedByName: e?.reviewedByName,
    );
    setState(() => _saving = true);
    final navigator = Navigator.of(context);
    final ok = await runWrite(
      context,
      repo.save(report),
      success: _share ? 'Report saved and shared with the doctor.' : 'Report saved. Only caregivers can see it.',
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) navigator.pop(report);
  }

  @override
  Widget build(BuildContext context) {
    final caregiverRepo = context.watch<CaregiverRepository?>();
    final healthRepo = context.watch<HealthRepository?>();
    final title = widget.existing == null ? 'New Weekly Report' : 'Edit Weekly Report';
    if (caregiverRepo == null || context.watch<WeeklyReportRepository?>() == null) {
      return Scaffold(
        appBar: AppBar(title: Text(title)),
        body: const Padding(padding: EdgeInsets.all(AppSpacing.md), child: OfflineSetupNotice()),
      );
    }
    final pid = widget.patientId;
    final now = (widget.clock ?? DateTime.now)();
    final range = DateRangeX(widget.weekStart, widget.weekStart.add(const Duration(days: 7)));
    final healthSince = widget.weekStart.subtract(const Duration(days: SleepRules.usualWindow));
    return KeyedStreamBuilder<List<DailyHealth>>(
      streamKey: pid,
      create: () => healthRepo?.watchDays(pid, healthSince) ?? Stream.value(const []),
      builder: (context, healthSnap) => KeyedStreamBuilder<List<GameSession>>(
        streamKey: pid,
        create: () => caregiverRepo.watchGameSessions(pid),
        builder: (context, sessionSnap) => KeyedStreamBuilder<List<ScheduleActivity>>(
          streamKey: pid,
          create: () => caregiverRepo.watchSchedules(pid),
          builder: (context, scheduleSnap) => KeyedStreamBuilder<List<CaregiverFeedback>>(
            streamKey: pid,
            create: () => caregiverRepo.watchFeedback(pid),
            builder: (context, feedbackSnap) {
              final loaded = sessionSnap.hasData && scheduleSnap.hasData;
              final snapshot = loaded
                  ? WeeklySnapshot.build(
                      range: range,
                      healthDays: (healthSnap.data ?? const <DailyHealth>[])
                          .where((d) => d.date.compareTo(dayKey(range.end)) < 0)
                          .toList(),
                      sessions: sessionSnap.data!,
                      schedules: scheduleSnap.data!,
                      feedback: feedbackSnap.data ?? const [],
                      patientName: widget.patientName,
                      now: now,
                    )
                  : null;
              return Scaffold(
                appBar: AppBar(title: Text(title)),
                body: ListView(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  children: [
                    Text('${widget.patientName} · ${weekLabelFor(widget.weekStart)}',
                        style: Theme.of(context).textTheme.titleMedium),
                    if (range.end.isAfter(now))
                      Text(
                        'This week isn\'t over yet: the figures cover the days so far. Saving again later updates them.',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.warmAmber),
                      ),
                    const SizedBox(height: AppSpacing.sm),
                    SectionCard(
                      title: 'Filled in for you',
                      icon: Icons.auto_awesome_rounded,
                      child: snapshot == null
                          ? Center(
                              child: sessionSnap.hasError || scheduleSnap.hasError
                                  ? Text('Could not load this week\'s data: ${sessionSnap.error ?? scheduleSnap.error}')
                                  : const CircularProgressIndicator(),
                            )
                          : WeeklySnapshotView(snapshot: snapshot),
                    ),
                    SectionCard(
                      title: 'How was the week overall?',
                      icon: Icons.thermostat_rounded,
                      child: Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: [
                          for (final o in WeekOverall.values)
                            ChoiceChip(
                              label: Text(o.label),
                              selected: _overall == o,
                              onSelected: (on) => setState(() => _overall = on ? o : null),
                            ),
                        ],
                      ),
                    ),
                    SectionCard(
                      title: 'Did any of these happen?',
                      icon: Icons.flag_rounded,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Wrap(
                            spacing: AppSpacing.xs,
                            runSpacing: AppSpacing.xs,
                            children: [
                              for (final ev in WeekEvent.values)
                                FilterChip(
                                  label: Text(ev.label),
                                  selected: _events.contains(ev),
                                  onSelected: (on) => setState(() => on ? _events.add(ev) : _events.remove(ev)),
                                ),
                            ],
                          ),
                          if (_events.isNotEmpty) ...[
                            const SizedBox(height: AppSpacing.sm),
                            TextField(
                              controller: _eventNotes,
                              minLines: 2,
                              maxLines: 6,
                              maxLength: 2000,
                              decoration: const InputDecoration(
                                labelText: 'What happened?',
                                hintText: 'When, what happened, and what helped',
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    for (final f in _Field.values)
                      SectionCard(
                        title: f.title,
                        icon: f.icon,
                        child: TextField(
                          controller: _text[f],
                          minLines: 2,
                          maxLines: 8,
                          maxLength: 2000,
                          decoration: InputDecoration(hintText: f.hint, border: const OutlineInputBorder()),
                        ),
                      ),
                    Card(
                      child: SwitchListTile(
                        value: _share,
                        onChanged: (v) => setState(() => _share = v),
                        secondary: Icon(_share ? Icons.lock_open_rounded : Icons.lock_rounded),
                        title: const Text('Share with the doctor'),
                        subtitle: const Text(
                          'Doctors assigned to this patient can read it and reply. Leave off to keep it as a draft '
                          'that only caregivers see.',
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    FilledButton.icon(
                      icon: _saving
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                          : Icon(_share ? Icons.send_rounded : Icons.save_rounded),
                      label: Text(_share ? 'Save & Share with Doctor' : 'Save Draft'),
                      onPressed: snapshot == null || _saving ? null : () => _save(snapshot),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
