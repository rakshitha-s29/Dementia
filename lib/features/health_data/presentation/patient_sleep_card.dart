import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/services/patient_speech.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/features/health_data/data/health_repository.dart';
import 'package:dementia_care/features/health_data/domain/daily_health.dart';
import 'package:dementia_care/features/health_data/domain/sleep_status.dart';
import 'package:dementia_care/features/health_data/presentation/sleep_level_style.dart';
import 'package:dementia_care/l10n/l10n.dart';
import 'package:dementia_care/shared/widgets/hub_ui.dart';

/// Patient home: last night's sleep in large, plain words with its colour
/// (green, yellow, orange, red), the week as coloured bars, and today's steps.
/// Hidden until the watch or band has shared something this week.
class PatientSleepCard extends StatelessWidget {
  const PatientSleepCard({super.key, this.patientId, this.clock});

  /// Defaults to the signed-in patient.
  final String? patientId;
  final DateTime Function()? clock;

  static const _week = 7;

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<HealthRepository?>();
    final id = patientId ?? context.watch<SessionController>().activePatientId;
    if (repo == null || id == null) return const SizedBox.shrink();
    final now = (clock ?? DateTime.now)();
    final weekStart = startOfDay(now).subtract(const Duration(days: _week - 1));
    final since = weekStart.subtract(const Duration(days: SleepRules.usualWindow));
    return KeyedStreamBuilder<List<DailyHealth>>(
      streamKey: id,
      create: () => repo.watchDays(id, since),
      builder: (context, snap) {
        final all = snap.data ?? const <DailyHealth>[];
        final week = all.where((d) => d.date.compareTo(dayKey(weekStart)) >= 0 && !d.isEmpty).toList();
        if (week.isEmpty) return const SizedBox.shrink();
        return _Card(all: all, weekStart: weekStart, now: now);
      },
    );
  }
}

/// "7 h 05 min" in the patient's language.
String sleepDurationText(AppLocalizations l, int minutes) => l.sleepDuration(minutes ~/ 60, minutes % 60);

String sleepLevelText(AppLocalizations l, SleepLevel level) => switch (level) {
      SleepLevel.good => l.sleepLevelGood,
      SleepLevel.slightlyLow => l.sleepLevelSlightlyLow,
      SleepLevel.low => l.sleepLevelLow,
      SleepLevel.veryLow => l.sleepLevelVeryLow,
    };

class _Card extends StatelessWidget {
  const _Card({required this.all, required this.weekStart, required this.now});

  final List<DailyHealth> all;
  final DateTime weekStart;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final textTheme = Theme.of(context).textTheme;
    final today = dayKey(now);
    final todayRow = all.where((d) => d.date == today).firstOrNull;
    // Sleep counts on the morning it ended: today's row is last night.
    final lastNight = todayRow != null && todayRow.hasSleep ? checkSleep(todayRow, all) : null;
    final level = lastNight?.level;
    final week = [
      for (var i = 0; i < 7; i++)
        all.where((d) => d.date == dayKey(weekStart.add(Duration(days: i)))).firstOrNull ??
            DailyHealth(patientId: '', date: dayKey(weekStart.add(Duration(days: i))), syncedAt: DateTime(1970)),
    ];
    final steps = todayRow?.steps ?? 0;

    final spoken = [
      if (lastNight != null) ...[
        l.sleepLastNight(sleepDurationText(l, lastNight.minutes)),
        sleepLevelText(l, lastNight.level),
        level == SleepLevel.good ? l.sleepTipGood : l.sleepTipLow,
      ] else
        l.sleepNoNightYet,
      if (steps > 0) l.healthStepsToday(NumberFormat.decimalPattern().format(steps)),
    ].join('. ');

    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        side: BorderSide(color: level?.color ?? AppColors.border, width: level == null ? 1 : 3),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.bedtime_rounded, size: 30, color: AppColors.secondary),
                const SizedBox(width: AppSpacing.sm),
                Expanded(child: Text(l.sleepCardTitle, style: textTheme.titleLarge)),
                IconButton(
                  tooltip: l.sleepReadAloud,
                  icon: const Icon(Icons.volume_up_rounded, size: 28),
                  onPressed: () => context.speakAloud(spoken),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            if (lastNight != null) ...[
              Text(
                l.sleepLastNight(sleepDurationText(l, lastNight.minutes)),
                style: textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: AppSpacing.xs),
              Align(
                alignment: Alignment.centerLeft,
                child: SleepLevelBadge(level: lastNight.level, text: sleepLevelText(l, lastNight.level), large: true),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(level == SleepLevel.good ? l.sleepTipGood : l.sleepTipLow, style: textTheme.bodyLarge),
              if (lastNight.usualFromOwnNights)
                Text(
                  l.sleepUsual(sleepDurationText(l, lastNight.usualMinutes)),
                  style: textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary),
                ),
            ] else
              Text(l.sleepNoNightYet, style: textTheme.bodyLarge),
            if (steps > 0) ...[
              const SizedBox(height: AppSpacing.xs),
              Row(
                children: [
                  Icon(Icons.directions_walk_rounded, color: AppColors.primary),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      l.healthStepsToday(NumberFormat.decimalPattern().format(steps)),
                      style: textTheme.titleMedium,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            Text(l.sleepWeek, style: textTheme.titleMedium),
            const SizedBox(height: AppSpacing.xs),
            _WeekBars(week: week, all: all),
          ],
        ),
      ),
    );
  }
}

/// Seven bars, one per night, coloured by rating, with the weekday below.
/// No axis or numbers: the height and colour tell the story.
class _WeekBars extends StatelessWidget {
  const _WeekBars({required this.week, required this.all});

  final List<DailyHealth> week;
  final List<DailyHealth> all;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final top = week.map((d) => d.sleepMinutes).fold<int>(9 * 60, (a, b) => b > a ? b : a);
    return SizedBox(
      height: 110,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final d in week)
            Expanded(
              child: Builder(builder: (context) {
                final check = d.hasSleep ? checkSleep(d, all) : null;
                final day = DateFormat.E(locale).format(d.day);
                return Semantics(
                  label: check == null
                      ? day
                      : '$day: ${sleepDurationText(l, check.minutes)}, ${sleepLevelText(l, check.level)}',
                  excludeSemantics: true,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (check != null) Icon(check.level.icon, size: 16, color: check.level.color),
                      const SizedBox(height: 2),
                      Container(
                        width: 22,
                        height: check == null ? 4 : 70 * d.sleepMinutes / top,
                        decoration: BoxDecoration(
                          color: check?.level.color ?? AppColors.border,
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(5)),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(day, style: Theme.of(context).textTheme.bodySmall, overflow: TextOverflow.clip, maxLines: 1),
                    ],
                  ),
                );
              }),
            ),
        ],
      ),
    );
  }
}
