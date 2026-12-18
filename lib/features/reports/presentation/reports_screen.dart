import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/features/caregiver/data/caregiver_repository.dart';
import 'package:dementia_care/features/cognitive_games/domain/game_catalog.dart';
import 'package:dementia_care/features/reports/domain/engagement_report.dart';
import 'package:dementia_care/features/reports/presentation/health_report_section.dart';
import 'package:dementia_care/shared/models/models.dart';
import 'package:dementia_care/shared/widgets/hub_ui.dart';
import 'package:dementia_care/shared/widgets/non_diagnostic_notice.dart';

/// Per-game series colours: the first three slots of the validated reference
/// palette (blue, orange, aqua). The app's own teal and slate-blue were too
/// close to tell apart for colour-blind readers. Each game keeps its colour
/// everywhere; orange and aqua are under 3:1 on white, so every chart also
/// has names on screen and a table view.
const Map<String, Color> gameColors = {
  GameIds.matchingCards: Color(0xFF257DE0),
  GameIds.findDifference: Color(0xFFF47230),
  GameIds.sequenceGame: Color(0xFF00B894),
};

const _moodLabels = {'enjoyed': 'Enjoyed', 'calm': 'Calm', 'frustrated': 'Frustrated', 'tired': 'Tired'};

/// Daily, weekly and monthly engagement reports for one patient.
class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key, required this.patientId, this.patientName, this.clock});

  final String patientId;
  final String? patientName;
  final DateTime Function()? clock;

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  ReportPeriod _period = ReportPeriod.week;

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<CaregiverRepository?>();
    final title = widget.patientName == null ? 'Activity Reports' : 'Activity Reports · ${widget.patientName}';
    if (repo == null) {
      return Scaffold(
        appBar: AppBar(title: Text(title)),
        body: const Padding(padding: EdgeInsets.all(AppSpacing.md), child: OfflineSetupNotice()),
      );
    }
    final pid = widget.patientId;
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: KeyedStreamBuilder<List<GameSession>>(
        streamKey: pid,
        create: () => repo.watchGameSessions(pid),
        builder: (context, sessionSnap) => KeyedStreamBuilder<List<ScheduleActivity>>(
          streamKey: pid,
          create: () => repo.watchSchedules(pid),
          builder: (context, scheduleSnap) => KeyedStreamBuilder<List<CaregiverFeedback>>(
            streamKey: pid,
            create: () => repo.watchFeedback(pid),
            builder: (context, feedbackSnap) {
              if (!sessionSnap.hasData || !scheduleSnap.hasData) {
                final error = sessionSnap.error ?? scheduleSnap.error;
                return Center(
                    child: error != null ? Text('Could not load reports: $error') : const CircularProgressIndicator());
              }
              final now = (widget.clock ?? DateTime.now)();
              final report = EngagementReport(
                sessions: sessionSnap.data!,
                schedules: scheduleSnap.data!,
                feedback: feedbackSnap.data ?? const [],
                now: now,
              );
              final (current, previous, currentLabel, previousLabel) = comparisonRanges(_period, now);
              final a = report.statsFor(current);
              final b = report.statsFor(previous);
              return ListView(
                padding: const EdgeInsets.all(AppSpacing.md),
                children: [
                  const NonDiagnosticNotice(
                    message: 'These reports show recorded activity and engagement only. '
                        'They are not a medical or cognitive assessment.',
                  ),
                  const SizedBox(height: AppSpacing.md),
                  SegmentedButton<ReportPeriod>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: ReportPeriod.day, label: Text('Day')),
                      ButtonSegment(value: ReportPeriod.week, label: Text('Week')),
                      ButtonSegment(value: ReportPeriod.month, label: Text('Month')),
                    ],
                    selected: {_period},
                    onSelectionChanged: (s) => setState(() => _period = s.first),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  _ComparisonSection(
                    current: a,
                    previous: b,
                    currentLabel: currentLabel,
                    previousLabel: previousLabel,
                    showActiveDays: _period != ReportPeriod.day,
                  ),
                  HealthReportSection(
                    patientId: pid,
                    current: current,
                    previous: previous,
                    currentLabel: currentLabel,
                    previousLabel: previousLabel,
                  ),
                  _GameTable(stats: report.gameStatsFor(current), periodLabel: currentLabel),
                  _FeedbackSummary(moods: a.moods, periodLabel: currentLabel),
                  _GamesPerDayChart(points: report.dailySeries()),
                  _ScheduleChart(points: report.dailySeries()),
                  _AccuracyTrendChart(weeks: report.weeklyAccuracy()),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

// --------------------------------------------------------------- comparisons

String _minutes(int? seconds) {
  if (seconds == null) return '—';
  final m = seconds ~/ 60;
  final s = seconds % 60;
  return m == 0 ? '${s}s' : '${m}m ${s}s';
}

String _percent(double? v) => v == null ? '—' : '${(v * 100).round()}%';

class _ComparisonSection extends StatelessWidget {
  const _ComparisonSection({
    required this.current,
    required this.previous,
    required this.currentLabel,
    required this.previousLabel,
    required this.showActiveDays,
  });

  final PeriodStats current;
  final PeriodStats previous;
  final String currentLabel;
  final String previousLabel;
  final bool showActiveDays;

  @override
  Widget build(BuildContext context) {
    final tiles = <_Tile>[
      _Tile('Games completed', '${current.gamesCompleted}', '${previous.gamesCompleted}',
          current.gamesCompleted - previous.gamesCompleted),
      _Tile(
        'Average accuracy',
        _percent(current.averageAccuracy),
        _percent(previous.averageAccuracy),
        current.averageAccuracy == null || previous.averageAccuracy == null
            ? null
            : ((current.averageAccuracy! - previous.averageAccuracy!) * 100).round(),
        unit: ' pts',
      ),
      _Tile('Attempts', '${current.totalAttempts}', '${previous.totalAttempts}',
          current.totalAttempts - previous.totalAttempts),
      _Tile(
          'Time per game',
          _minutes(current.averageSeconds),
          _minutes(previous.averageSeconds),
          current.averageSeconds == null || previous.averageSeconds == null
              ? null
              : current.averageSeconds! - previous.averageSeconds!,
          unit: 's'),
      if (showActiveDays)
        _Tile(
            'Active days', '${current.activeDays}', '${previous.activeDays}', current.activeDays - previous.activeDays),
      _Tile('Tasks done', '${current.tasksDone} of ${current.tasksPlanned}',
          '${previous.tasksDone} of ${previous.tasksPlanned}', current.tasksDone - previous.tasksDone),
      _Tile('Missed tasks', '${current.tasksMissed}', '${previous.tasksMissed}',
          current.tasksMissed - previous.tasksMissed),
      if (current.gamesStoppedEarly > 0 || previous.gamesStoppedEarly > 0)
        _Tile('Games stopped early', '${current.gamesStoppedEarly}', '${previous.gamesStoppedEarly}',
            current.gamesStoppedEarly - previous.gamesStoppedEarly),
    ];
    return SectionCard(
      title: '$currentLabel vs ${previousLabel.toLowerCase()}',
      icon: Icons.compare_arrows_rounded,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth > 560 ? 3 : 2;
          final width = (constraints.maxWidth - AppSpacing.sm * (columns - 1)) / columns;
          return Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final t in tiles) SizedBox(width: width, child: _StatTile(tile: t, previousLabel: previousLabel))
            ],
          );
        },
      ),
    );
  }
}

class _Tile {
  const _Tile(this.label, this.value, this.previous, this.change, {this.unit = ''});

  final String label;
  final String value;
  final String previous;
  final int? change;
  final String unit;
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.tile, required this.previousLabel});

  final _Tile tile;
  final String previousLabel;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final c = tile.change;
    // Change is shown with an arrow and words, in text colour: more or less
    // activity is information, not a verdict.
    final (IconData icon, String text) = c == null
        ? (Icons.remove_rounded, 'no comparison')
        : c > 0
            ? (Icons.arrow_upward_rounded, '+$c${tile.unit}')
            : c < 0
                ? (Icons.arrow_downward_rounded, '$c${tile.unit}')
                : (Icons.remove_rounded, 'same');
    return Semantics(
      label: '${tile.label}: ${tile.value}. $previousLabel: ${tile.previous}. Change: $text.',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.sm),
        decoration: BoxDecoration(
          color: AppColors.surfaceMuted,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tile.label, style: textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary)),
            Text(tile.value, style: textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
            Row(
              children: [
                Icon(icon, size: 16, color: AppColors.textSecondary),
                const SizedBox(width: 2),
                Flexible(
                  child: Text(
                    '$text · was ${tile.previous}',
                    style: textTheme.bodySmall?.copyWith(color: AppColors.textSecondary),
                    overflow: TextOverflow.ellipsis,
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

// ------------------------------------------------------------- game table

class _GameTable extends StatelessWidget {
  const _GameTable({required this.stats, required this.periodLabel});

  final List<GameStats> stats;
  final String periodLabel;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: 'Game-wise · $periodLabel',
      icon: Icons.extension_rounded,
      child: stats.isEmpty
          ? const EmptyHint('No games played in this period.')
          : SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columnSpacing: AppSpacing.md,
                headingRowHeight: 40,
                columns: const [
                  DataColumn(label: Text('Game')),
                  DataColumn(label: Text('Played'), numeric: true),
                  DataColumn(label: Text('Avg score'), numeric: true),
                  DataColumn(label: Text('Best'), numeric: true),
                  DataColumn(label: Text('Accuracy'), numeric: true),
                  DataColumn(label: Text('Tries'), numeric: true),
                  DataColumn(label: Text('Time'), numeric: true),
                  DataColumn(label: Text('Usual level')),
                ],
                rows: [
                  for (final g in stats)
                    DataRow(cells: [
                      DataCell(Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _Swatch(color: gameColors[g.gameId]!),
                          const SizedBox(width: 6),
                          Text(GameCatalog.byId(g.gameId)?.title ?? g.gameId),
                        ],
                      )),
                      DataCell(Text('${g.sessions}')),
                      DataCell(Text(g.averageScore.toStringAsFixed(0))),
                      DataCell(Text('${g.bestScore}')),
                      DataCell(Text(_percent(g.averageAccuracy))),
                      DataCell(Text(g.averageAttempts.toStringAsFixed(1))),
                      DataCell(Text(_minutes(g.averageSeconds))),
                      DataCell(Text(g.mostPlayedLevel.label)),
                    ]),
                ],
              ),
            ),
    );
  }
}

class _FeedbackSummary extends StatelessWidget {
  const _FeedbackSummary({required this.moods, required this.periodLabel});

  final Map<String, int> moods;
  final String periodLabel;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: 'Caregiver Feedback · $periodLabel',
      icon: Icons.rate_review_rounded,
      child: moods.isEmpty
          ? const EmptyHint('No feedback recorded in this period.')
          : Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                for (final e in moods.entries) Chip(label: Text('${_moodLabels[e.key] ?? e.key}: ${e.value}')),
              ],
            ),
    );
  }
}

// ------------------------------------------------------------------ charts

class _Swatch extends StatelessWidget {
  const _Swatch({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        width: 12,
        height: 12,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
      );
}

/// Recessive axes and grid shared by every chart.
FlGridData _grid(double interval) => FlGridData(
      drawVerticalLine: false,
      horizontalInterval: interval,
      getDrawingHorizontalLine: (_) => FlLine(color: AppColors.border, strokeWidth: 1),
    );

Widget _axisText(String text) => Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(text, style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
    );

double _niceMax(num value) => value <= 4 ? 4 : (value / 2).ceil() * 2 + 0.0;

/// Collapsible table view: every chart's numbers in text form.
class _TableToggle extends StatelessWidget {
  const _TableToggle({required this.headers, required this.rows});

  final List<String> headers;
  final List<List<String>> rows;

  @override
  Widget build(BuildContext context) {
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      title: const Text('View as table'),
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            headingRowHeight: 36,
            dataRowMinHeight: 32,
            dataRowMaxHeight: 36,
            columns: [for (final h in headers) DataColumn(label: Text(h))],
            rows: [
              for (final r in rows) DataRow(cells: [for (final c in r) DataCell(Text(c))]),
            ],
          ),
        ),
      ],
    );
  }
}

class _GamesPerDayChart extends StatelessWidget {
  const _GamesPerDayChart({required this.points});

  final List<DayPoint> points;

  @override
  Widget build(BuildContext context) {
    final maxY = _niceMax(points.map((p) => p.games).fold(0, (a, b) => a > b ? a : b));
    return SectionCard(
      title: 'Games Played · Last 14 Days',
      icon: Icons.bar_chart_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 180,
            child: BarChart(
              BarChartData(
                maxY: maxY,
                gridData: _grid(maxY / 4),
                borderData: FlBorderData(show: false),
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (_) => AppColors.textPrimary,
                    getTooltipItem: (group, _, rod, __) => BarTooltipItem(
                      '${DateFormat('EEE d MMM').format(points[group.x].day)}\n${rod.toY.round()} games',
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
                      reservedSize: 28,
                      interval: maxY / 4,
                      getTitlesWidget: (v, _) => _axisText(v.toInt().toString()),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (v, _) {
                        final i = v.toInt();
                        // Label every other day to avoid collisions.
                        return i.isEven || i == points.length - 1
                            ? _axisText(DateFormat('d').format(points[i].day))
                            : const SizedBox.shrink();
                      },
                    ),
                  ),
                ),
                barGroups: [
                  for (var i = 0; i < points.length; i++)
                    BarChartGroupData(x: i, barRods: [
                      BarChartRodData(
                        toY: points[i].games.toDouble(),
                        color: AppColors.primary,
                        width: 10,
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                      ),
                    ]),
                ],
              ),
            ),
          ),
          _TableToggle(
            headers: const ['Day', 'Games'],
            rows: [
              for (final p in points) [DateFormat('EEE d MMM').format(p.day), '${p.games}']
            ],
          ),
        ],
      ),
    );
  }
}

class _ScheduleChart extends StatelessWidget {
  const _ScheduleChart({required this.points});

  final List<DayPoint> points;

  @override
  Widget build(BuildContext context) {
    final maxY = _niceMax(points.map((p) => p.tasksDone + p.tasksMissed).fold(0, (a, b) => a > b ? a : b));
    // Done and missed are status colours, always shown with an icon + label.
    final done = AppColors.calmSuccess;
    final missed = AppColors.warmAmber;
    return SectionCard(
      title: 'Daily Schedule · Done vs Missed',
      icon: Icons.event_note_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: AppSpacing.md,
            children: [
              _LegendItem(color: done, icon: Icons.check_circle_rounded, label: 'Done'),
              _LegendItem(color: missed, icon: Icons.history_rounded, label: 'Missed'),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          SizedBox(
            height: 180,
            child: BarChart(
              BarChartData(
                maxY: maxY,
                gridData: _grid(maxY / 4),
                borderData: FlBorderData(show: false),
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (_) => AppColors.textPrimary,
                    getTooltipItem: (group, _, __, ___) {
                      final p = points[group.x];
                      return BarTooltipItem(
                        '${DateFormat('EEE d MMM').format(p.day)}\n${p.tasksDone} done · ${p.tasksMissed} missed',
                        TextStyle(color: AppColors.surface, fontSize: 12),
                      );
                    },
                  ),
                ),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(),
                  rightTitles: const AxisTitles(),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 28,
                      interval: maxY / 4,
                      getTitlesWidget: (v, _) => _axisText(v.toInt().toString()),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (v, _) {
                        final i = v.toInt();
                        return i.isEven || i == points.length - 1
                            ? _axisText(DateFormat('d').format(points[i].day))
                            : const SizedBox.shrink();
                      },
                    ),
                  ),
                ),
                barGroups: [
                  for (var i = 0; i < points.length; i++)
                    () {
                      final d = points[i].tasksDone.toDouble();
                      final m = points[i].tasksMissed.toDouble();
                      // A small surface gap separates the two segments.
                      final gap = d > 0 && m > 0 ? maxY * 0.012 : 0.0;
                      return BarChartGroupData(x: i, barRods: [
                        BarChartRodData(
                          toY: d + m + gap,
                          width: 10,
                          color: Colors.transparent,
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                          rodStackItems: [
                            if (d > 0) BarChartRodStackItem(0, d, done),
                            if (m > 0) BarChartRodStackItem(d + gap, d + gap + m, missed),
                          ],
                        ),
                      ]);
                    }(),
                ],
              ),
            ),
          ),
          _TableToggle(
            headers: const ['Day', 'Done', 'Missed'],
            rows: [
              for (final p in points) [DateFormat('EEE d MMM').format(p.day), '${p.tasksDone}', '${p.tasksMissed}'],
            ],
          ),
        ],
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.color, required this.label, this.icon, this.value});

  final Color color;
  final String label;
  final IconData? icon;
  final String? value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) Icon(icon, size: 16, color: color) else _Swatch(color: color),
        const SizedBox(width: 4),
        Flexible(
          child: Text(value == null ? label : '$label · $value', style: Theme.of(context).textTheme.bodyMedium),
        ),
      ],
    );
  }
}

class _AccuracyTrendChart extends StatelessWidget {
  const _AccuracyTrendChart({required this.weeks});

  final List<WeekPoint> weeks;

  @override
  Widget build(BuildContext context) {
    String? latest(String id) {
      for (final w in weeks.reversed) {
        final v = w.accuracyByGame[id];
        if (v != null) return '${(v * 100).round()}%';
      }
      return null;
    }

    final played = [
      for (final id in GameIds.all)
        if (weeks.any((w) => w.accuracyByGame[id] != null)) id
    ];
    return SectionCard(
      title: 'Average Accuracy by Week',
      icon: Icons.show_chart_rounded,
      child: played.isEmpty
          ? const EmptyHint('No completed games in the last 8 weeks.')
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Names and latest values on screen, so identity never relies on colour.
                Wrap(
                  spacing: AppSpacing.md,
                  runSpacing: 4,
                  children: [
                    for (final id in played)
                      _LegendItem(
                        color: gameColors[id]!,
                        label: GameCatalog.byId(id)?.title ?? id,
                        value: latest(id),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Container(
                  height: 200,
                  // Room on the right so the last dot and date label are not clipped.
                  padding: const EdgeInsets.only(right: 20),
                  child: LineChart(
                    LineChartData(
                      minY: 0,
                      maxY: 100,
                      gridData: _grid(25),
                      borderData: FlBorderData(show: false),
                      lineTouchData: LineTouchData(
                        touchTooltipData: LineTouchTooltipData(
                          getTooltipColor: (_) => AppColors.textPrimary,
                          getTooltipItems: (spots) => [
                            for (final s in spots)
                              LineTooltipItem(
                                '${GameCatalog.byId(played[s.barIndex])?.title}: ${s.y.round()}%',
                                TextStyle(color: AppColors.surface, fontSize: 12),
                              ),
                          ],
                        ),
                      ),
                      titlesData: FlTitlesData(
                        topTitles: const AxisTitles(),
                        rightTitles: const AxisTitles(),
                        leftTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 36,
                            interval: 25,
                            getTitlesWidget: (v, _) => _axisText('${v.toInt()}%'),
                          ),
                        ),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            interval: 1,
                            getTitlesWidget: (v, _) {
                              final i = v.toInt();
                              // Every other week counting back from the latest, so the
                              // newest week is always labelled and labels never touch.
                              return (weeks.length - 1 - i).isEven
                                  ? _axisText(DateFormat('d MMM').format(weeks[i].weekStart))
                                  : const SizedBox.shrink();
                            },
                          ),
                        ),
                      ),
                      lineBarsData: [
                        for (final id in played)
                          LineChartBarData(
                            color: gameColors[id],
                            barWidth: 2,
                            spots: [
                              for (var i = 0; i < weeks.length; i++)
                                weeks[i].accuracyByGame[id] == null
                                    ? FlSpot.nullSpot
                                    : FlSpot(i.toDouble(), weeks[i].accuracyByGame[id]! * 100),
                            ],
                            dotData: FlDotData(
                              getDotPainter: (_, __, ___, ____) => FlDotCirclePainter(
                                radius: 4,
                                color: gameColors[id]!,
                                strokeWidth: 2,
                                strokeColor: AppColors.surface,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                _TableToggle(
                  headers: ['Week of', for (final id in played) GameCatalog.byId(id)?.title ?? id],
                  rows: [
                    for (final w in weeks)
                      [
                        DateFormat('d MMM').format(w.weekStart),
                        for (final id in played) _percent(w.accuracyByGame[id]),
                      ],
                  ],
                ),
              ],
            ),
    );
  }
}
