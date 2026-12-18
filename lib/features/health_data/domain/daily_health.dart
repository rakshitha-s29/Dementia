import 'package:cloud_firestore/cloud_firestore.dart';

/// What a reading from the phone's health store measures.
enum HealthKind {
  /// The whole sleep session, from bedtime to waking.
  sleepSession,

  /// Asleep, stage not known.
  asleep,
  deepSleep,
  lightSleep,
  remSleep,

  /// Awake during the night (in or out of bed).
  awake,

  /// A recorded walk, run, workout… (its length counts as active time).
  workout,

  /// Kilocalories burned by activity.
  activeCalories,

  /// Metres covered.
  distance,

  /// Resting heart rate, beats per minute.
  restingHeartRate,

  /// Heart rate through the day, beats per minute (many readings).
  heartRate,

  /// Blood oxygen (SpO₂), percent.
  bloodOxygen,

  /// Kilocalories burned in total (resting + active). Noise and many bands
  /// save only this, not active calories.
  totalCalories,

  /// Breaths per minute.
  respiratoryRate,

  /// Blood pressure, mmHg.
  bloodPressureSystolic,
  bloodPressureDiastolic,

  /// Body weight, kilograms.
  weight,

  /// Water drunk, litres.
  water,
}

/// One reading from Health Connect / Apple Health, in plain Dart so the
/// summary logic can be tested without a phone.
class HealthSample {
  const HealthSample({required this.kind, required this.from, required this.to, this.value = 0, this.source = ''});

  final HealthKind kind;
  final DateTime from;
  final DateTime to;

  /// For calories, distance and heart rate; unused for sleep and workouts.
  final num value;

  /// The app that recorded it, e.g. "Fitbit" or "Samsung Health".
  final String source;

  int get minutes => to.difference(from).inMinutes;
}

/// One day of sleep and activity for a patient, saved as
/// `healthDaily/{patientId}_{date}`. Sleep belongs to the day it ends (the
/// morning the patient woke up).
class DailyHealth {
  const DailyHealth({
    required this.patientId,
    required this.date,
    required this.syncedAt,
    this.sleepMinutes = 0,
    this.deepMinutes = 0,
    this.lightMinutes = 0,
    this.remMinutes = 0,
    this.awakeMinutes = 0,
    this.wakeUps = 0,
    this.bedtime,
    this.wakeTime,
    this.steps = 0,
    this.activeMinutes = 0,
    this.activeCalories = 0,
    this.distanceMeters = 0,
    this.restingHeartRate,
    this.heartRateAvg,
    this.heartRateMin,
    this.heartRateMax,
    this.oxygenAvg,
    this.oxygenMin,
    this.totalCalories = 0,
    this.respiratoryRate,
    this.systolic,
    this.diastolic,
    this.weightKg,
    this.waterMl = 0,
    this.sources = const [],
  });

  final String patientId;

  /// Local calendar day, yyyy-MM-dd.
  final String date;
  final DateTime syncedAt;

  final int sleepMinutes;
  final int deepMinutes;
  final int lightMinutes;
  final int remMinutes;
  final int awakeMinutes;

  /// Separate awake spells during the main night's sleep.
  final int wakeUps;

  /// Start and end of the main (longest) sleep that ended this day.
  final DateTime? bedtime;
  final DateTime? wakeTime;

  final int steps;
  final int activeMinutes;
  final int activeCalories;
  final int distanceMeters;
  final int? restingHeartRate;

  /// Heart rate over the day: average, lowest and highest reading.
  final int? heartRateAvg;
  final int? heartRateMin;
  final int? heartRateMax;

  /// Blood oxygen (SpO₂) over the day, percent.
  final int? oxygenAvg;
  final int? oxygenMin;

  /// Total kilocalories burned (resting + active).
  final int totalCalories;

  /// Average breaths per minute.
  final double? respiratoryRate;

  /// Last blood-pressure reading of the day, mmHg.
  final int? systolic;
  final int? diastolic;

  /// Last weight of the day.
  final double? weightKg;

  /// Water drunk, millilitres.
  final int waterMl;

  /// Apps the readings came from.
  final List<String> sources;

  String get docId => '${patientId}_$date';
  bool get hasSleep => sleepMinutes > 0;
  bool get hasStages => deepMinutes + lightMinutes + remMinutes > 0;
  bool get hasActivity => steps > 0 || activeMinutes > 0 || totalCalories > 0;
  bool get hasVitals =>
      restingHeartRate != null ||
      heartRateAvg != null ||
      oxygenAvg != null ||
      respiratoryRate != null ||
      systolic != null ||
      weightKg != null ||
      waterMl > 0;
  bool get isEmpty => !hasSleep && !hasActivity && !hasVitals;

  DateTime get day => DateTime.parse(date);

  factory DailyHealth.fromMap(Map<String, dynamic> m) {
    DateTime? ts(Object? v) => v is Timestamp ? v.toDate() : null;
    int n(Object? v) => (v as num?)?.round() ?? 0;
    return DailyHealth(
      patientId: m['patientId'] as String? ?? '',
      date: m['date'] as String? ?? '1970-01-01',
      syncedAt: ts(m['syncedAt']) ?? DateTime.fromMillisecondsSinceEpoch(0),
      sleepMinutes: n(m['sleepMinutes']),
      deepMinutes: n(m['deepMinutes']),
      lightMinutes: n(m['lightMinutes']),
      remMinutes: n(m['remMinutes']),
      awakeMinutes: n(m['awakeMinutes']),
      wakeUps: n(m['wakeUps']),
      bedtime: ts(m['bedtime']),
      wakeTime: ts(m['wakeTime']),
      steps: n(m['steps']),
      activeMinutes: n(m['activeMinutes']),
      activeCalories: n(m['activeCalories']),
      distanceMeters: n(m['distanceMeters']),
      restingHeartRate: (m['restingHeartRate'] as num?)?.round(),
      heartRateAvg: (m['heartRateAvg'] as num?)?.round(),
      heartRateMin: (m['heartRateMin'] as num?)?.round(),
      heartRateMax: (m['heartRateMax'] as num?)?.round(),
      oxygenAvg: (m['oxygenAvg'] as num?)?.round(),
      oxygenMin: (m['oxygenMin'] as num?)?.round(),
      totalCalories: n(m['totalCalories']),
      respiratoryRate: (m['respiratoryRate'] as num?)?.toDouble(),
      systolic: (m['systolic'] as num?)?.round(),
      diastolic: (m['diastolic'] as num?)?.round(),
      weightKg: (m['weightKg'] as num?)?.toDouble(),
      waterMl: n(m['waterMl']),
      sources: [for (final s in (m['sources'] as List?) ?? const []) s.toString()],
    );
  }

  Map<String, dynamic> toMap() => {
        'patientId': patientId,
        'date': date,
        'syncedAt': Timestamp.fromDate(syncedAt),
        'sleepMinutes': sleepMinutes,
        'deepMinutes': deepMinutes,
        'lightMinutes': lightMinutes,
        'remMinutes': remMinutes,
        'awakeMinutes': awakeMinutes,
        'wakeUps': wakeUps,
        'bedtime': bedtime == null ? null : Timestamp.fromDate(bedtime!),
        'wakeTime': wakeTime == null ? null : Timestamp.fromDate(wakeTime!),
        'steps': steps,
        'activeMinutes': activeMinutes,
        'activeCalories': activeCalories,
        'distanceMeters': distanceMeters,
        'restingHeartRate': restingHeartRate,
        'heartRateAvg': heartRateAvg,
        'heartRateMin': heartRateMin,
        'heartRateMax': heartRateMax,
        'oxygenAvg': oxygenAvg,
        'oxygenMin': oxygenMin,
        'totalCalories': totalCalories,
        'respiratoryRate': respiratoryRate,
        'systolic': systolic,
        'diastolic': diastolic,
        'weightKg': weightKg,
        'waterMl': waterMl,
        'sources': sources,
      };
}

String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime startOfDay(DateTime d) => DateTime(d.year, d.month, d.day);

/// Turns raw readings into one [DailyHealth] per calendar day.
class HealthSummarizer {
  const HealthSummarizer();

  /// Sessions shorter than this are naps; they add to sleep time but don't
  /// set bedtime or wake time.
  static const mainSleepMinMinutes = 180;

  /// [stepsByDay] comes from the store's own daily total, which removes
  /// double counting when both a phone and a band record steps.
  List<DailyHealth> summarize({
    required String patientId,
    required List<HealthSample> samples,
    required Map<String, int> stepsByDay,
    required DateTime from,
    required DateTime to,
    required DateTime now,
  }) {
    final days = <String>[];
    for (var d = startOfDay(from); !d.isAfter(to); d = DateTime(d.year, d.month, d.day + 1)) {
      days.add(dayKey(d));
    }
    final byKind = <HealthKind, List<HealthSample>>{};
    for (final s in samples) {
      // A sleep stage or workout of no length is a glitch; amounts and readings are kept.
      if (!s.to.isAfter(s.from) && _spanKinds.contains(s.kind)) continue;
      if (!_plausible(s)) continue;
      byKind.putIfAbsent(s.kind, () => []).add(s);
    }
    List<HealthSample> of(HealthKind k) => byKind[k] ?? const [];

    final sessions = _mergeOverlaps(of(HealthKind.sleepSession));
    const stageKinds = [
      HealthKind.asleep,
      HealthKind.deepSleep,
      HealthKind.lightSleep,
      HealthKind.remSleep,
      HealthKind.awake,
    ];

    final out = <DailyHealth>[];
    for (final key in days) {
      bool endsOn(HealthSample s) => dayKey(s.to) == key;
      bool onDay(HealthSample s) => dayKey(s.from) == key;

      // --- Sleep: sessions that ended this day; stages inside them.
      final daySessions = sessions.where(endsOn).toList();
      // Some apps write stages without a session: treat the stages' span as one.
      final orphanStages = [
        for (final k in stageKinds) ...of(k).where((s) => endsOn(s) && !sessions.any((x) => _within(s, x))),
      ];
      if (orphanStages.isNotEmpty) {
        orphanStages.sort((a, b) => a.from.compareTo(b.from));
        daySessions.add(HealthSample(
          kind: HealthKind.sleepSession,
          from: orphanStages.first.from,
          to: orphanStages.map((s) => s.to).reduce((a, b) => a.isAfter(b) ? a : b),
        ));
      }
      int stageMinutes(HealthKind k) => _dedupMinutes(
            of(k).where((s) => daySessions.any((x) => _within(s, x))).toList(),
          );
      final deep = stageMinutes(HealthKind.deepSleep);
      final light = stageMinutes(HealthKind.lightSleep);
      final rem = stageMinutes(HealthKind.remSleep);
      final generic = stageMinutes(HealthKind.asleep);
      final awake = stageMinutes(HealthKind.awake);
      final sessionMinutes = daySessions.fold<int>(0, (a, s) => a + s.minutes);
      final staged = deep + light + rem + generic;
      // Prefer the stages; with only a session, count it minus time awake.
      var sleep = staged > 0 ? staged : (sessionMinutes - awake).clamp(0, 24 * 60);
      sleep = sleep.clamp(0, 24 * 60);

      HealthSample? main;
      for (final s in daySessions) {
        if (s.minutes >= mainSleepMinMinutes && (main == null || s.minutes > main.minutes)) main = s;
      }
      final mainSession = main;
      final wakeUps = mainSession == null
          ? 0
          : _mergeOverlaps(of(HealthKind.awake).where((s) => _within(s, mainSession)).toList())
              .where((s) => s.minutes >= 5 && s.to.isBefore(mainSession.to.subtract(const Duration(minutes: 5))))
              .length;

      // --- Activity on this day.
      final workouts = _mergeOverlaps(of(HealthKind.workout).where(onDay).toList());
      final activeMinutes = workouts.fold<int>(0, (a, s) => a + s.minutes);
      final calories = _sumLargestSource(of(HealthKind.activeCalories).where(onDay));
      final distance = _sumLargestSource(of(HealthKind.distance).where(onDay));
      final hr = of(HealthKind.restingHeartRate).where(onDay).toList()..sort((a, b) => a.from.compareTo(b.from));

      // --- Vitals on this day.
      final beats = of(HealthKind.heartRate).where(onDay).map((s) => s.value.toDouble()).toList();
      final oxygen = of(HealthKind.bloodOxygen).where(onDay).map((s) => _percent(s.value)).toList();
      final breaths = of(HealthKind.respiratoryRate).where(onDay).map((s) => s.value.toDouble()).toList();
      HealthSample? latest(HealthKind k) {
        final list = of(k).where(onDay).toList()..sort((a, b) => a.from.compareTo(b.from));
        return list.isEmpty ? null : list.last;
      }

      final sys = latest(HealthKind.bloodPressureSystolic);
      final dia = latest(HealthKind.bloodPressureDiastolic);
      final weight = latest(HealthKind.weight);
      final totalCalories = _sumLargestSource(of(HealthKind.totalCalories).where(onDay));
      final water = _sumLargestSource(of(HealthKind.water).where(onDay));

      final sources = <String>{
        for (final list in byKind.values)
          for (final s in list)
            if (s.source.isNotEmpty && (endsOn(s) || onDay(s))) s.source,
      }.toList()
        ..sort();

      out.add(DailyHealth(
        patientId: patientId,
        date: key,
        syncedAt: now,
        sleepMinutes: sleep,
        deepMinutes: deep,
        lightMinutes: light,
        remMinutes: rem,
        awakeMinutes: awake,
        wakeUps: wakeUps,
        bedtime: mainSession?.from,
        wakeTime: mainSession?.to,
        steps: stepsByDay[key] ?? 0,
        activeMinutes: activeMinutes,
        activeCalories: calories.round(),
        distanceMeters: distance.round(),
        restingHeartRate: hr.isEmpty ? null : hr.last.value.round(),
        heartRateAvg: _mean(beats)?.round(),
        heartRateMin: beats.isEmpty ? null : beats.reduce((a, b) => a < b ? a : b).round(),
        heartRateMax: beats.isEmpty ? null : beats.reduce((a, b) => a > b ? a : b).round(),
        oxygenAvg: _mean(oxygen)?.round(),
        oxygenMin: oxygen.isEmpty ? null : oxygen.reduce((a, b) => a < b ? a : b).round(),
        totalCalories: totalCalories.round(),
        respiratoryRate: _mean(breaths) == null ? null : (_mean(breaths)! * 10).round() / 10,
        systolic: sys?.value.round(),
        diastolic: dia?.value.round(),
        weightKg: weight == null ? null : (weight.value * 10).round() / 10,
        waterMl: (water * 1000).round(),
        sources: sources,
      ));
    }
    return out;
  }

  static const _spanKinds = {
    HealthKind.sleepSession,
    HealthKind.asleep,
    HealthKind.deepSleep,
    HealthKind.lightSleep,
    HealthKind.remSleep,
    HealthKind.awake,
    HealthKind.workout,
  };

  static double? _mean(List<double> xs) => xs.isEmpty ? null : xs.reduce((a, b) => a + b) / xs.length;

  /// Some apps save SpO₂ as 0.97, others as 97.
  static double _percent(num v) => v <= 1 ? v * 100.0 : v.toDouble();

  /// Drops readings no body produces (a band's glitch or a unit mix-up).
  static bool _plausible(HealthSample s) {
    final v = s.value;
    return switch (s.kind) {
      HealthKind.heartRate || HealthKind.restingHeartRate => v >= 25 && v <= 230,
      HealthKind.bloodOxygen => _percent(v) >= 60 && _percent(v) <= 100,
      HealthKind.respiratoryRate => v >= 4 && v <= 60,
      HealthKind.bloodPressureSystolic => v >= 60 && v <= 260,
      HealthKind.bloodPressureDiastolic => v >= 30 && v <= 160,
      HealthKind.weight => v >= 20 && v <= 300,
      _ => true,
    };
  }

  static bool _within(HealthSample inner, HealthSample outer) =>
      !inner.from.isBefore(outer.from.subtract(const Duration(minutes: 1))) &&
      !inner.to.isAfter(outer.to.add(const Duration(minutes: 1)));

  /// Joins overlapping spans (e.g. the same night from a band and a phone).
  static List<HealthSample> _mergeOverlaps(List<HealthSample> spans) {
    if (spans.isEmpty) return const [];
    final sorted = [...spans]..sort((a, b) => a.from.compareTo(b.from));
    final out = <HealthSample>[sorted.first];
    for (final s in sorted.skip(1)) {
      final last = out.last;
      if (!s.from.isAfter(last.to)) {
        if (s.to.isAfter(last.to)) {
          out[out.length - 1] = HealthSample(kind: last.kind, from: last.from, to: s.to, source: last.source);
        }
      } else {
        out.add(s);
      }
    }
    return out;
  }

  static int _dedupMinutes(List<HealthSample> spans) => _mergeOverlaps(spans).fold(0, (a, s) => a + s.minutes);

  /// Two apps often record the same calories or distance; use the app with
  /// the larger total instead of adding them.
  static num _sumLargestSource(Iterable<HealthSample> samples) {
    final bySource = <String, num>{};
    for (final s in samples) {
      bySource[s.source] = (bySource[s.source] ?? 0) + s.value;
    }
    return bySource.values.fold<num>(0, (a, b) => b > a ? b : a);
  }
}
