import 'package:intl/intl.dart';
import 'package:dementia_care/features/health_data/domain/daily_health.dart';
import 'package:dementia_care/features/health_data/domain/sleep_status.dart';

/// Everything SmritiCare reads from Health Connect, for the "what the band
/// shares" list. Whether a reading arrives depends on the watch and its app.
enum HealthMetric {
  sleep('Sleep time', 'Total sleep each night, bedtime and wake-up time.'),
  sleepStages('Sleep stages', 'Deep, light and REM sleep, and time awake in the night.'),
  steps('Steps', 'Steps each day, counted once even if the phone and band both count.'),
  distance('Distance', 'Distance walked or run each day.'),
  workouts('Active time', 'Recorded walks, runs and workouts.'),
  calories('Calories', 'Calories burned (total, or from activity).'),
  heartRate('Heart rate', 'Average, lowest and highest heart rate through the day.'),
  restingHeartRate('Resting heart rate', 'Heart rate at rest, once a day.'),
  oxygen('Blood oxygen (SpO₂)', 'Oxygen level, usually measured during sleep.'),
  breathing('Breathing rate', 'Breaths per minute, usually during sleep.'),
  bloodPressure('Blood pressure', 'From a connected blood-pressure monitor or entered by hand.'),
  weight('Weight', 'From a smart scale or entered by hand.'),
  water('Water', 'Water logged in a health app.');

  const HealthMetric(this.title, this.description);

  final String title;
  final String description;

  bool present(Iterable<DailyHealth> days) => days.any((d) => switch (this) {
        HealthMetric.sleep => d.hasSleep,
        HealthMetric.sleepStages => d.hasStages,
        HealthMetric.steps => d.steps > 0,
        HealthMetric.distance => d.distanceMeters > 0,
        HealthMetric.workouts => d.activeMinutes > 0,
        HealthMetric.calories => d.totalCalories > 0 || d.activeCalories > 0,
        HealthMetric.heartRate => d.heartRateAvg != null,
        HealthMetric.restingHeartRate => d.restingHeartRate != null,
        HealthMetric.oxygen => d.oxygenAvg != null,
        HealthMetric.breathing => d.respiratoryRate != null,
        HealthMetric.bloodPressure => d.systolic != null,
        HealthMetric.weight => d.weightKg != null,
        HealthMetric.water => d.waterMl > 0,
      });
}

/// A labelled reading for a stat tile.
class VitalReading {
  const VitalReading(this.label, this.value, [this.detail]);

  final String label;
  final String value;
  final String? detail;
}

/// The latest value of each vital in [days] (oldest first), saying which day
/// it is from when not today.
List<VitalReading> latestVitals(List<DailyHealth> days, {required DateTime now}) {
  DailyHealth? last(bool Function(DailyHealth) has) {
    for (final d in days.reversed) {
      if (has(d)) return d;
    }
    return null;
  }

  String? when(DailyHealth d) => d.date == dayKey(now) ? null : DateFormat('EEE d MMM').format(d.day);
  String join(String a, String? b) => b == null ? a : '$a · $b';
  final out = <VitalReading>[];

  final hr = last((d) => d.heartRateAvg != null);
  if (hr != null) {
    out.add(VitalReading(
        'Heart rate', '${hr.heartRateAvg} bpm', join('range ${hr.heartRateMin}–${hr.heartRateMax}', when(hr))));
  }
  final rest = last((d) => d.restingHeartRate != null);
  if (rest != null) out.add(VitalReading('Resting heart rate', '${rest.restingHeartRate} bpm', when(rest)));
  final ox = last((d) => d.oxygenAvg != null);
  if (ox != null) {
    out.add(VitalReading('Blood oxygen', '${ox.oxygenAvg}%', join('lowest ${ox.oxygenMin}%', when(ox))));
  }
  final br = last((d) => d.respiratoryRate != null);
  if (br != null) out.add(VitalReading('Breathing rate', '${br.respiratoryRate!.toStringAsFixed(1)} /min', when(br)));
  final bp = last((d) => d.systolic != null && d.diastolic != null);
  if (bp != null) out.add(VitalReading('Blood pressure', '${bp.systolic}/${bp.diastolic}', join('mmHg', when(bp))));
  final w = last((d) => d.weightKg != null);
  if (w != null) out.add(VitalReading('Weight', '${w.weightKg!.toStringAsFixed(1)} kg', when(w)));
  final water = last((d) => d.waterMl > 0);
  if (water != null) {
    out.add(VitalReading('Water', '${(water.waterMl / 1000).toStringAsFixed(1)} L', when(water)));
  }
  return out;
}

/// Sleep, activity and vitals summed up over a date range, for the reports
/// and the caregiver's weekly report.
class HealthPeriodStats {
  const HealthPeriodStats({
    required this.daysShared,
    required this.nightsWithSleep,
    required this.averageSleepMinutes,
    required this.nightsByLevel,
    required this.averageSteps,
    required this.activeMinutes,
    required this.averageHeartRate,
    required this.averageRestingHeartRate,
    required this.averageOxygen,
    required this.lowestOxygen,
    required this.averageWakeUps,
  });

  final int daysShared;
  final int nightsWithSleep;
  final int? averageSleepMinutes;

  /// How many nights were green, yellow, orange and red.
  final Map<SleepLevel, int> nightsByLevel;
  final int? averageSteps;
  final int activeMinutes;
  final int? averageHeartRate;
  final int? averageRestingHeartRate;
  final int? averageOxygen;
  final int? lowestOxygen;
  final double? averageWakeUps;

  bool get isEmpty => daysShared == 0;

  int nights(SleepLevel level) => nightsByLevel[level] ?? 0;

  /// Nights rated orange or red.
  int get poorNights => nights(SleepLevel.low) + nights(SleepLevel.veryLow);

  /// [days] may reach back before [start] (for each night's usual); only days
  /// in [start, end) are counted.
  factory HealthPeriodStats.of(List<DailyHealth> days, {required DateTime start, required DateTime end}) {
    final from = dayKey(start);
    final to = dayKey(end);
    final inRange = days.where((d) => d.date.compareTo(from) >= 0 && d.date.compareTo(to) < 0 && !d.isEmpty).toList();
    final nights = inRange.where((d) => d.hasSleep).toList();
    final levels = <SleepLevel, int>{};
    for (final n in nights) {
      final level = checkSleep(n, days)!.level;
      levels[level] = (levels[level] ?? 0) + 1;
    }
    int? avg(Iterable<num> xs) => xs.isEmpty ? null : (xs.reduce((a, b) => a + b) / xs.length).round();
    final stepDays = inRange.where((d) => d.steps > 0);
    final oxygenDays = inRange.where((d) => d.oxygenAvg != null);
    return HealthPeriodStats(
      daysShared: inRange.length,
      nightsWithSleep: nights.length,
      averageSleepMinutes: avg(nights.map((d) => d.sleepMinutes)),
      nightsByLevel: levels,
      averageSteps: avg(stepDays.map((d) => d.steps)),
      activeMinutes: inRange.fold(0, (a, d) => a + d.activeMinutes),
      averageHeartRate: avg(inRange.where((d) => d.heartRateAvg != null).map((d) => d.heartRateAvg!)),
      averageRestingHeartRate: avg(inRange.where((d) => d.restingHeartRate != null).map((d) => d.restingHeartRate!)),
      averageOxygen: avg(oxygenDays.map((d) => d.oxygenAvg!)),
      lowestOxygen: oxygenDays.isEmpty ? null : oxygenDays.map((d) => d.oxygenMin!).reduce((a, b) => a < b ? a : b),
      averageWakeUps: nights.isEmpty ? null : nights.fold<int>(0, (a, d) => a + d.wakeUps) / nights.length,
    );
  }
}

String _hm(int minutes) => '${minutes ~/ 60} h ${(minutes % 60).toString().padLeft(2, '0')} min';

/// Plain-language notes for the caregiver and doctor. Not medical advice.
/// [days] oldest first; may include older days used as the usual.
List<String> healthNotes(List<DailyHealth> days, {required String name, required DateTime now}) {
  final withSleep = days.where((d) => d.hasSleep).toList();
  final notes = <String>[];
  if (withSleep.isNotEmpty) {
    final last = withSleep.last;
    final check = checkSleep(last, days)!;
    if (check.level.index >= SleepLevel.low.index) {
      notes.add('$name slept ${_hm(last.sleepMinutes)} last night: ${check.level.label.toLowerCase()} '
          '(${check.usualFromOwnNights ? 'usual' : 'guide'} ${_hm(check.usualMinutes)}).');
    }
    final lastThree = [for (final d in withSleep.reversed.take(3)) checkSleep(d, days)!];
    if (lastThree.length == 3 && lastThree.every((c) => c.level != SleepLevel.good)) {
      notes.add('$name has slept less than usual for 3 nights in a row.');
    }
    if (last.wakeUps >= 3) notes.add('$name woke up ${last.wakeUps} times during the night.');
    final earlier = withSleep.sublist(0, withSleep.length - 1).where((d) => d.bedtime != null).toList();
    if (last.bedtime != null && earlier.length >= 3) {
      int minutesAfter6pm(DateTime t) => ((t.hour - 18) % 24) * 60 + t.minute;
      final usual = earlier.map((d) => minutesAfter6pm(d.bedtime!)).reduce((a, b) => a + b) / earlier.length;
      final shift = minutesAfter6pm(last.bedtime!) - usual;
      if (shift.abs() >= 120) {
        notes.add('Bedtime last night was about ${(shift.abs() / 60).round()} hours '
            '${shift > 0 ? 'later' : 'earlier'} than usual.');
      }
    }
  }
  // Compare the last full day (not today, which is still going) with the days before it.
  final full = days.where((d) => d.steps > 0 && d.date != dayKey(now)).toList();
  if (full.length >= 4) {
    final last = full.last;
    final before = full.sublist(0, full.length - 1);
    final avg = before.map((d) => d.steps).reduce((a, b) => a + b) / before.length;
    if (avg >= 1000 && last.steps < avg * 0.4) {
      notes.add(
          '$name walked much less than usual on ${last.date} (${last.steps} steps; usually about ${avg.round()}).');
    }
  }
  // Blood oxygen under 90% from a wrist band can be a poor reading, but is
  // worth mentioning to the doctor if it keeps happening.
  final weekAgo = dayKey(startOfDay(now).subtract(const Duration(days: 6)));
  final lowOxygen = days.where((d) => d.oxygenMin != null && d.oxygenMin! < 90 && d.date.compareTo(weekAgo) >= 0);
  if (lowOxygen.isNotEmpty) {
    final worst = lowOxygen.map((d) => d.oxygenMin!).reduce((a, b) => a < b ? a : b);
    notes.add('Blood oxygen dipped below 90% on ${lowOxygen.length} '
        '${lowOxygen.length == 1 ? 'day' : 'days'} this week (lowest $worst%). '
        'Band readings can be off; mention it to the doctor if it keeps happening.');
  }
  return notes;
}
