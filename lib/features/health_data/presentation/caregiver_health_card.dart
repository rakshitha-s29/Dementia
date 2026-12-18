import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/features/health_data/data/health_repository.dart';
import 'package:dementia_care/features/health_data/domain/daily_health.dart';
import 'package:dementia_care/features/health_data/domain/health_metrics.dart';
import 'package:dementia_care/features/health_data/domain/sleep_status.dart';
import 'package:dementia_care/features/health_data/presentation/patient_health_card.dart';
import 'package:dementia_care/features/health_data/presentation/sleep_level_style.dart';
import 'package:dementia_care/shared/models/models.dart';
import 'package:dementia_care/shared/widgets/hub_ui.dart';

/// The patient's health from their watch or band (through Health Connect on
/// their phone): last night's sleep rated against their usual, today's
/// activity, vitals, and the last 7 days. Shown to caregivers (Activities
/// tab) and to the assigned doctor (patient screen).
class CaregiverHealthCard extends StatelessWidget {
  const CaregiverHealthCard({super.key, required this.patient, this.clock, this.forDoctor = false});

  final PatientProfile patient;
  final DateTime Function()? clock;

  /// Doctors get the same figures; only the setup hint differs.
  final bool forDoctor;

  static const window = 7;

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<HealthRepository?>();
    if (repo == null) return const SizedBox.shrink();
    final now = (clock ?? DateTime.now)();
    final since = startOfDay(now).subtract(const Duration(days: window - 1));
    // Two more weeks before the window, so each night has a "usual" to compare with.
    final history = since.subtract(const Duration(days: SleepRules.usualWindow));
    return KeyedStreamBuilder<List<DailyHealth>>(
      streamKey: patient.patientId,
      create: () => repo.watchDays(patient.patientId, history),
      builder: (context, snap) {
        final all = snap.data ?? const <DailyHealth>[];
        final inWindow = all.where((d) => d.date.compareTo(dayKey(since)) >= 0).toList();
        return SectionCard(
          title: 'Sleep, Activity & Vitals',
          icon: Icons.monitor_heart_rounded,
          child: inWindow.isEmpty
              ? Text(
                  snap.connectionState == ConnectionState.waiting
                      ? 'Loading…'
                      : forDoctor
                          ? 'Nothing shared from ${patient.preferredName}\'s watch or band in the last $window days.'
                          : 'Nothing shared yet. On ${patient.preferredName}\'s Android phone, open Profile → '
                              'Sleep & Activity → Connect. Their watch or band app (NoiseFit, Fitbit, Samsung Health, '
                              'Zepp…) must save to Health Connect.',
                  style: Theme.of(context).textTheme.bodyLarge,
                )
              : _Body(patient: patient, days: fillDays(inWindow, since, now, window), history: all, now: now),
        );
      },
    );
  }
}

/// One entry per day from [since] for [count] days (up to today), empty where
/// nothing was shared.
List<DailyHealth> fillDays(List<DailyHealth> days, DateTime since, DateTime now, int count) {
  final byDate = {for (final d in days) d.date: d};
  return [
    for (var i = 0; i < count; i++)
      byDate[dayKey(since.add(Duration(days: i)))] ??
          DailyHealth(patientId: '', date: dayKey(since.add(Duration(days: i))), syncedAt: DateTime(1970)),
  ].where((d) => !DateTime.parse(d.date).isAfter(now)).toList();
}

class _Body extends StatelessWidget {
  const _Body({required this.patient, required this.days, required this.history, required this.now});

  final PatientProfile patient;

  /// The window shown, one per day.
  final List<DailyHealth> days;

  /// Everything loaded, including the weeks before, for "usual".
  final List<DailyHealth> history;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final shared = days.where((d) => !d.isEmpty).toList();
    final lastSync = shared.map((d) => d.syncedAt).reduce((a, b) => a.isAfter(b) ? a : b);
    final night = days.lastWhere((d) => d.hasSleep, orElse: () => days.last);
    final check = night.hasSleep ? checkSleep(night, history) : null;
    final checks = {for (final c in checkNights(history, fromDate: days.first.date)) c.date: c};
    final today = days.last;
    final notes = healthNotes(history, name: patient.preferredName, now: now);
    final sources = {for (final d in shared) ...d.sources}.toList()..sort();
    final stale = now.difference(lastSync) > const Duration(hours: 24);
    final vitals = latestVitals(shared, now: now);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Last updated ${DateFormat('d MMM, h:mm a').format(lastSync)}'
          '${sources.isEmpty ? '' : ' · from ${sources.join(', ')}'}',
          style: textTheme.bodyMedium?.copyWith(color: stale ? AppColors.warmAmber : null),
        ),
        if (stale)
          Text(
            'No update for over a day. ${patient.preferredName}\'s phone updates every hour when it has '
            'internet, and whenever the app is opened.',
            style: textTheme.bodyMedium?.copyWith(color: AppColors.warmAmber),
          ),
        for (final note in notes)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_rounded, size: 20, color: AppColors.warmAmber),
                const SizedBox(width: AppSpacing.xs),
                Expanded(child: Text(note, style: textTheme.bodyLarge)),
              ],
            ),
          ),
        const SizedBox(height: AppSpacing.sm),
        if (check != null) _LastNight(night: night, check: check),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            _Stat(
              label: 'Steps today',
              value: NumberFormat.decimalPattern().format(today.steps),
              detail: today.distanceMeters > 0 ? '${(today.distanceMeters / 1000).toStringAsFixed(1)} km' : null,
            ),
            _Stat(label: 'Active today', value: '${today.activeMinutes} min'),
            if (today.totalCalories > 0 || today.activeCalories > 0)
              _Stat(
                label: 'Calories today',
                value:
                    '${NumberFormat.decimalPattern().format(today.totalCalories > 0 ? today.totalCalories : today.activeCalories)} kcal',
                detail: today.totalCalories > 0 ? 'total burned' : 'from activity',
              ),
            for (final v in vitals) _Stat(label: v.label, value: v.value, detail: v.detail),
          ],
        ),
        if (night.hasStages) ...[
          const SizedBox(height: AppSpacing.md),
          Text('Sleep stages', style: textTheme.titleMedium),
          const SizedBox(height: AppSpacing.xs),
          _StageBar(day: night),
        ],
        const SizedBox(height: AppSpacing.md),
        Text('Sleep · last ${days.length} nights', style: textTheme.titleMedium),
        const SizedBox(height: 4),
        const SleepLevelLegend(),
        SleepBars(days: days, checks: checks, usualMinutes: check?.usualMinutes),
        const SizedBox(height: AppSpacing.md),
        Text('Steps · last ${days.length} days', style: textTheme.titleMedium),
        _DailyBars(
          days: days,
          value: (d) => d.steps.toDouble(),
          color: (_) => AppColors.primary,
          tooltip: (d) => '${NumberFormat.decimalPattern().format(d.steps)} steps',
          axis: (v) => v >= 1000 ? '${(v / 1000).toStringAsFixed(v % 1000 == 0 ? 0 : 1)}k' : '${v.round()}',
          minMax: 2000,
        ),
        _AvailableData(days: shared),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'From the watch or band through Health Connect. For awareness only, not a medical measurement.',
          style: textTheme.bodySmall?.copyWith(color: AppColors.textSecondary),
        ),
      ],
    );
  }
}

/// Last night's sleep, its colour rating and how it compares with usual.
class _LastNight extends StatelessWidget {
  const _LastNight({required this.night, required this.check});

  final DailyHealth night;
  final SleepCheck check;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final diff = check.difference;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: check.level.color.withValues(alpha: 0.10),
        border: Border(left: BorderSide(color: check.level.color, width: 6)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Sleep · night to ${DateFormat('EEE d MMM').format(night.day)}', style: textTheme.bodyMedium),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(formatSleep(night.sleepMinutes),
                  style: textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
              SleepLevelBadge(level: check.level),
            ],
          ),
          Text(
            '${check.usualFromOwnNights ? 'Usual' : 'Guide'}: ${formatSleep(check.usualMinutes)}'
            '${diff == 0 ? '' : ' · ${formatSleep(diff.abs())} ${diff > 0 ? 'more' : 'less'}'}'
            '${check.usualFromOwnNights ? '' : ' (7 h until there are 3 nights to average)'}',
            style: textTheme.bodyMedium,
          ),
          if (night.bedtime != null)
            Text(
              '${DateFormat.jm().format(night.bedtime!)} → ${DateFormat.jm().format(night.wakeTime!)}'
              '${night.wakeUps > 0 ? ' · woke ${night.wakeUps}×' : ''}',
              style: textTheme.bodyMedium,
            ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, this.detail});

  final String label;
  final String value;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      constraints: const BoxConstraints(minWidth: 150),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(color: AppColors.surfaceMuted, borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: textTheme.bodyMedium),
          Text(value, style: textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
          if (detail != null) Text(detail!, style: textTheme.bodyMedium),
        ],
      ),
    );
  }
}

/// Which Health Connect readings have arrived in the window, so the caregiver
/// knows what the band shares and what it doesn't.
class _AvailableData extends StatelessWidget {
  const _AvailableData({required this.days});

  final List<DailyHealth> days;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      title: Text('What the watch or band shares', style: textTheme.titleSmall),
      children: [
        for (final m in HealthMetric.values)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              m.present(days) ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
              color: m.present(days) ? AppColors.calmSuccess : AppColors.textSecondary,
            ),
            title: Text(m.title),
            subtitle: Text(m.present(days) ? m.description : '${m.description} Not received in this period.'),
          ),
      ],
    );
  }
}

/// Deep / light / REM / awake as one horizontal bar, each part labelled.
class _StageBar extends StatelessWidget {
  const _StageBar({required this.day});

  final DailyHealth day;

  @override
  Widget build(BuildContext context) {
    final parts = [
      ('Deep', day.deepMinutes, AppColors.secondary),
      ('Light', day.lightMinutes, AppColors.primary),
      ('REM', day.remMinutes, AppColors.calmSuccess),
      ('Awake', day.awakeMinutes, AppColors.warmAmber),
    ].where((p) => p.$2 > 0).toList();
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            height: 22,
            child: Row(
              children: [
                for (var i = 0; i < parts.length; i++) ...[
                  if (i > 0) const SizedBox(width: 2),
                  Expanded(flex: parts[i].$2, child: ColoredBox(color: parts[i].$3)),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Wrap(
          spacing: AppSpacing.md,
          runSpacing: 4,
          children: [
            for (final p in parts)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(color: p.$3, borderRadius: BorderRadius.circular(3)),
                  ),
                  const SizedBox(width: 6),
                  Text('${p.$1} ${formatSleep(p.$2)}', style: textTheme.bodyMedium),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

/// Hours slept each night, each bar coloured by its rating, with the usual
/// as a dashed line.
class SleepBars extends StatelessWidget {
  const SleepBars({super.key, required this.days, required this.checks, this.usualMinutes});

  final List<DailyHealth> days;
  final Map<String, SleepCheck> checks;
  final int? usualMinutes;

  @override
  Widget build(BuildContext context) => _DailyBars(
        days: days,
        value: (d) => d.sleepMinutes / 60,
        color: (d) => checks[d.date]?.level.color ?? AppColors.secondary,
        tooltip: (d) {
          final c = checks[d.date];
          if (!d.hasSleep) return 'No sleep shared';
          return '${formatSleep(d.sleepMinutes)}${c == null ? '' : '\n${c.level.label}'}';
        },
        axis: (v) => '${v.round()} h',
        minMax: 8,
        line: usualMinutes == null ? null : usualMinutes! / 60,
      );
}

class _DailyBars extends StatelessWidget {
  const _DailyBars({
    required this.days,
    required this.value,
    required this.color,
    required this.tooltip,
    required this.axis,
    required this.minMax,
    this.line,
  });

  final List<DailyHealth> days;
  final double Function(DailyHealth) value;
  final Color Function(DailyHealth) color;
  final String Function(DailyHealth) tooltip;
  final String Function(double) axis;

  /// The axis never goes below this, so a quiet week doesn't look dramatic.
  final double minMax;

  /// A dashed reference line (the usual), if any.
  final double? line;

  @override
  Widget build(BuildContext context) {
    final top = [...days.map(value), line ?? 0].fold<double>(minMax, (a, b) => b > a ? b : a);
    final interval = (top / 4).ceilToDouble();
    final maxY = interval * 4;
    TextStyle axisStyle() => TextStyle(fontSize: 11, color: AppColors.textSecondary);
    return SizedBox(
      height: 160,
      child: Padding(
        padding: const EdgeInsets.only(top: AppSpacing.sm),
        child: BarChart(
          BarChartData(
            maxY: maxY,
            gridData: FlGridData(
              drawVerticalLine: false,
              horizontalInterval: interval,
              getDrawingHorizontalLine: (_) => FlLine(color: AppColors.border, strokeWidth: 1),
            ),
            extraLinesData: line == null
                ? null
                : ExtraLinesData(horizontalLines: [
                    HorizontalLine(
                      y: line!,
                      color: AppColors.textSecondary,
                      strokeWidth: 1.5,
                      dashArray: [6, 4],
                      label: HorizontalLineLabel(
                        show: true,
                        alignment: Alignment.topRight,
                        style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                        labelResolver: (_) => 'usual',
                      ),
                    ),
                  ]),
            borderData: FlBorderData(show: false),
            barTouchData: BarTouchData(
              touchTooltipData: BarTouchTooltipData(
                getTooltipColor: (_) => AppColors.textPrimary,
                getTooltipItem: (group, _, __, ___) => BarTooltipItem(
                  '${DateFormat('EEE d MMM').format(days[group.x].day)}\n${tooltip(days[group.x])}',
                  TextStyle(color: AppColors.surface, fontSize: 12),
                ),
              ),
            ),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(),
              rightTitles: const AxisTitles(),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 36,
                  interval: interval,
                  getTitlesWidget: (v, _) => Text(axis(v), style: axisStyle()),
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  getTitlesWidget: (v, _) => Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(DateFormat('EEE').format(days[v.toInt()].day), style: axisStyle()),
                  ),
                ),
              ),
            ),
            barGroups: [
              for (var i = 0; i < days.length; i++)
                BarChartGroupData(x: i, barRods: [
                  BarChartRodData(
                    toY: value(days[i]),
                    color: color(days[i]),
                    width: 14,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                  ),
                ]),
            ],
          ),
        ),
      ),
    );
  }
}
