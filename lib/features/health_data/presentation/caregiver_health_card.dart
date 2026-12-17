import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/features/health_data/data/health_repository.dart';
import 'package:dementia_care/features/health_data/domain/daily_health.dart';
import 'package:dementia_care/features/health_data/presentation/patient_health_card.dart';
import 'package:dementia_care/shared/models/models.dart';
import 'package:dementia_care/shared/widgets/hub_ui.dart';

/// Caregiver view of the sleep and activity the patient's phone shares from
/// Health Connect: last night, today, and the last 7 days.
class CaregiverHealthCard extends StatelessWidget {
  const CaregiverHealthCard({super.key, required this.patient, this.clock});

  final PatientProfile patient;
  final DateTime Function()? clock;

  static const window = 7;

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<HealthRepository?>();
    if (repo == null) return const SizedBox.shrink();
    final now = (clock ?? DateTime.now)();
    final since = startOfDay(now).subtract(const Duration(days: window - 1));
    return KeyedStreamBuilder<List<DailyHealth>>(
      streamKey: patient.patientId,
      create: () => repo.watchDays(patient.patientId, since),
      builder: (context, snap) {
        final days = snap.data ?? const <DailyHealth>[];
        return SectionCard(
          title: 'Sleep & Activity',
          icon: Icons.bedtime_rounded,
          child: days.isEmpty
              ? Text(
                  snap.connectionState == ConnectionState.waiting
                      ? 'Loading…'
                      : 'Nothing shared yet. On ${patient.preferredName}\'s Android phone, open Profile → '
                          'Sleep & Activity → Connect. Their watch or band app (Fitbit, Samsung Health, Zepp…) '
                          'must save to Health Connect.',
                  style: Theme.of(context).textTheme.bodyLarge,
                )
              : _Body(patient: patient, days: _fill(days, since, now), now: now),
        );
      },
    );
  }

  /// One entry per day in the window, empty where nothing was shared.
  static List<DailyHealth> _fill(List<DailyHealth> days, DateTime since, DateTime now) {
    final byDate = {for (final d in days) d.date: d};
    return [
      for (var i = 0; i < window; i++)
        byDate[dayKey(since.add(Duration(days: i)))] ??
            DailyHealth(patientId: '', date: dayKey(since.add(Duration(days: i))), syncedAt: DateTime(1970)),
    ].where((d) => !DateTime.parse(d.date).isAfter(now)).toList();
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.patient, required this.days, required this.now});

  final PatientProfile patient;
  final List<DailyHealth> days;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final shared = days.where((d) => !d.isEmpty).toList();
    final lastSync = shared.map((d) => d.syncedAt).reduce((a, b) => a.isAfter(b) ? a : b);
    final night = days.lastWhere((d) => d.hasSleep, orElse: () => days.last);
    final today = days.last;
    final notes = healthNotes(days, name: patient.preferredName, now: now);
    final sources = {for (final d in shared) ...d.sources}.toList()..sort();
    final stale = now.difference(lastSync) > const Duration(hours: 24);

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
            'No update for over a day. ${patient.preferredName}\'s phone updates when the app is opened.',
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
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            _Stat(
              label: night.hasSleep ? 'Sleep · night to ${DateFormat('EEE d').format(night.day)}' : 'Sleep',
              value: night.hasSleep ? formatSleep(night.sleepMinutes) : '—',
              detail: night.bedtime == null
                  ? null
                  : '${DateFormat.jm().format(night.bedtime!)} → ${DateFormat.jm().format(night.wakeTime!)}'
                      '${night.wakeUps > 0 ? ' · woke ${night.wakeUps}×' : ''}',
            ),
            _Stat(
              label: 'Steps today',
              value: NumberFormat.decimalPattern().format(today.steps),
              detail: today.distanceMeters > 0 ? '${(today.distanceMeters / 1000).toStringAsFixed(1)} km' : null,
            ),
            _Stat(label: 'Active today', value: '${today.activeMinutes} min'),
            if (shared.any((d) => d.restingHeartRate != null))
              _Stat(
                label: 'Resting heart rate',
                value: '${shared.lastWhere((d) => d.restingHeartRate != null).restingHeartRate} bpm',
              ),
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
        _DailyBars(
          days: days,
          value: (d) => d.sleepMinutes / 60,
          color: AppColors.secondary,
          tooltip: (d) => d.hasSleep ? formatSleep(d.sleepMinutes) : 'No sleep shared',
          axis: (v) => '${v.round()} h',
          minMax: 8,
        ),
        const SizedBox(height: AppSpacing.md),
        Text('Steps · last ${days.length} days', style: textTheme.titleMedium),
        _DailyBars(
          days: days,
          value: (d) => d.steps.toDouble(),
          color: AppColors.primary,
          tooltip: (d) => '${NumberFormat.decimalPattern().format(d.steps)} steps',
          axis: (v) => v >= 1000 ? '${(v / 1000).toStringAsFixed(v % 1000 == 0 ? 0 : 1)}k' : '${v.round()}',
          minMax: 2000,
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'From the watch or band through Health Connect. For awareness only, not a medical measurement.',
          style: textTheme.bodySmall?.copyWith(color: AppColors.textSecondary),
        ),
      ],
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

class _DailyBars extends StatelessWidget {
  const _DailyBars({
    required this.days,
    required this.value,
    required this.color,
    required this.tooltip,
    required this.axis,
    required this.minMax,
  });

  final List<DailyHealth> days;
  final double Function(DailyHealth) value;
  final Color color;
  final String Function(DailyHealth) tooltip;
  final String Function(double) axis;

  /// The axis never goes below this, so a quiet week doesn't look dramatic.
  final double minMax;

  @override
  Widget build(BuildContext context) {
    final top = days.map(value).fold<double>(minMax, (a, b) => b > a ? b : a);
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
                    color: color,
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
