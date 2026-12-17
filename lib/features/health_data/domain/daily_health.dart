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

  /// Apps the readings came from.
  final List<String> sources;

  String get docId => '${patientId}_$date';
  bool get hasSleep => sleepMinutes > 0;
  bool get hasStages => deepMinutes + lightMinutes + remMinutes > 0;
  bool get hasActivity => steps > 0 || activeMinutes > 0;
  bool get isEmpty => !hasSleep && !hasActivity && restingHeartRate == null;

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
      if (!s.to.isAfter(s.from) && s.kind != HealthKind.restingHeartRate) continue;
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
        sources: sources,
      ));
    }
    return out;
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

/// Plain-language notes for the caregiver. Not medical advice.
List<String> healthNotes(List<DailyHealth> days, {required String name, required DateTime now}) {
  final withSleep = days.where((d) => d.hasSleep).toList();
  final notes = <String>[];
  if (withSleep.isNotEmpty) {
    final last = withSleep.last;
    if (last.sleepMinutes < 5 * 60) notes.add('$name slept under 5 hours last night.');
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
  return notes;
}
