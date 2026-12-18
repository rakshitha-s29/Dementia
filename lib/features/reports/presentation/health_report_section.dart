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
import 'package:dementia_care/features/reports/domain/engagement_report.dart';
import 'package:dementia_care/shared/widgets/hub_ui.dart';

/// Sleep, activity and vitals from the watch or band for the report period,
/// compared with the previous one. Loads its own data, so the rest of the
/// report never waits for it.
class HealthReportSection extends StatelessWidget {
  const HealthReportSection({
    super.key,
    required this.patientId,
    required this.current,
    required this.previous,
    required this.currentLabel,
    required this.previousLabel,
  });

  final String patientId;
  final DateRangeX current;
  final DateRangeX previous;
  final String currentLabel;
  final String previousLabel;

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<HealthRepository?>();
    if (repo == null) return const SizedBox.shrink();
    // Two weeks before the earlier period, so its nights have a usual too.
    final since = previous.start.subtract(const Duration(days: SleepRules.usualWindow));
    return KeyedStreamBuilder<List<DailyHealth>>(
      streamKey: '$patientId ${dayKey(since)}',
      create: () => repo.watchDays(patientId, since),
      builder: (context, snap) {
        final days = snap.data ?? const <DailyHealth>[];
        final a = HealthPeriodStats.of(days, start: current.start, end: current.end);
        final b = HealthPeriodStats.of(days, start: previous.start, end: previous.end);
        return SectionCard(
          title: 'Sleep & Health · $currentLabel',
          icon: Icons.monitor_heart_rounded,
          child: a.isEmpty && b.isEmpty
              ? EmptyHint(snap.connectionState == ConnectionState.waiting
                  ? 'Loading…'
                  : 'Nothing shared from the watch or band in this period.')
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (a.nightsWithSleep > 0) ...[
                      Text('Nights by sleep rating', style: Theme.of(context).textTheme.titleSmall),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: [
                          for (final level in SleepLevel.values)
                            if (a.nights(level) > 0)
                              SleepLevelBadge(level: level, text: '${level.short}: ${a.nights(level)}'),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                    ],
                    _ComparisonTable(a: a, b: b, currentLabel: currentLabel, previousLabel: previousLabel),
                  ],
                ),
        );
      },
    );
  }
}

class _ComparisonTable extends StatelessWidget {
  const _ComparisonTable({required this.a, required this.b, required this.currentLabel, required this.previousLabel});

  final HealthPeriodStats a;
  final HealthPeriodStats b;
  final String currentLabel;
  final String previousLabel;

  @override
  Widget build(BuildContext context) {
    String sleep(int? m) => m == null ? '—' : formatSleep(m);
    String n(int? v, [String unit = '']) => v == null ? '—' : '${NumberFormat.decimalPattern().format(v)}$unit';
    final rows = <(String, String, String)>[
      ('Average sleep', sleep(a.averageSleepMinutes), sleep(b.averageSleepMinutes)),
      ('Nights with sleep', '${a.nightsWithSleep}', '${b.nightsWithSleep}'),
      ('Nights low or very low', '${a.poorNights}', '${b.poorNights}'),
      if (a.averageWakeUps != null || b.averageWakeUps != null)
        (
          'Wake-ups per night',
          a.averageWakeUps?.toStringAsFixed(1) ?? '—',
          b.averageWakeUps?.toStringAsFixed(1) ?? '—',
        ),
      ('Average steps', n(a.averageSteps), n(b.averageSteps)),
      ('Active time', '${a.activeMinutes} min', '${b.activeMinutes} min'),
      if (a.averageHeartRate != null || b.averageHeartRate != null)
        ('Average heart rate', n(a.averageHeartRate, ' bpm'), n(b.averageHeartRate, ' bpm')),
      if (a.averageRestingHeartRate != null || b.averageRestingHeartRate != null)
        ('Resting heart rate', n(a.averageRestingHeartRate, ' bpm'), n(b.averageRestingHeartRate, ' bpm')),
      if (a.averageOxygen != null || b.averageOxygen != null) ('Blood oxygen (avg · lowest)', _oxygen(a), _oxygen(b)),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        headingRowHeight: 36,
        dataRowMinHeight: 32,
        dataRowMaxHeight: 40,
        columnSpacing: AppSpacing.md,
        columns: [
          const DataColumn(label: Text('')),
          DataColumn(label: Text(currentLabel)),
          DataColumn(label: Text(previousLabel, style: TextStyle(color: AppColors.textSecondary))),
        ],
        rows: [
          for (final r in rows)
            DataRow(cells: [
              DataCell(Text(r.$1)),
              DataCell(Text(r.$2, style: const TextStyle(fontWeight: FontWeight.w600))),
              DataCell(Text(r.$3, style: TextStyle(color: AppColors.textSecondary))),
            ]),
        ],
      ),
    );
  }

  static String _oxygen(HealthPeriodStats s) =>
      s.averageOxygen == null ? '—' : '${s.averageOxygen}% · ${s.lowestOxygen}%';
}
