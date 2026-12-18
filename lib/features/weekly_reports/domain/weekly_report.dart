import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:dementia_care/features/health_data/domain/daily_health.dart';
import 'package:dementia_care/features/health_data/domain/health_metrics.dart' as metrics;
import 'package:dementia_care/features/health_data/domain/sleep_status.dart';
import 'package:dementia_care/features/reports/domain/engagement_report.dart';
import 'package:dementia_care/shared/models/models.dart';

/// How the week went overall, in the caregiver's words.
enum WeekOverall {
  good('Good week'),
  mixed('Mixed week'),
  difficult('Difficult week');

  const WeekOverall(this.label);
  final String label;

  static WeekOverall? parse(Object? v) => WeekOverall.values.where((e) => e.name == v).firstOrNull;
}

/// Things that happened this week, ticked by the caregiver.
enum WeekEvent {
  fall('Fall'),
  wandering('Wandering or got lost'),
  agitation('Agitation or aggression'),
  confusion('More confused than usual'),
  sleepTrouble('Night waking or trouble sleeping'),
  appetite('Ate or drank poorly'),
  missedMedicine('Missed or refused medicine'),
  hospital('Hospital or emergency visit'),
  fever('Fever or infection');

  const WeekEvent(this.label);
  final String label;

  static List<WeekEvent> parseAll(Object? v) => [
        for (final s in (v as List?) ?? const [])
          if (WeekEvent.values.any((e) => e.name == s)) WeekEvent.values.byName(s as String),
      ];
}

/// The week's figures, copied when the report is saved, so the doctor sees
/// exactly what the caregiver saw (doctors cannot read the daily schedule).
class WeeklySnapshot {
  const WeeklySnapshot({
    this.averageSleepMinutes,
    this.nightsWithSleep = 0,
    this.nightsByLevel = const {},
    this.averageSteps,
    this.activeMinutes = 0,
    this.averageHeartRate,
    this.averageRestingHeartRate,
    this.averageOxygen,
    this.lowestOxygen,
    this.averageWakeUps,
    this.gamesCompleted = 0,
    this.gamesStoppedEarly = 0,
    this.averageAccuracy,
    this.tasksDone = 0,
    this.tasksPlanned = 0,
    this.tasksMissed = 0,
    this.activeDays = 0,
    this.moods = const {},
    this.healthNotes = const [],
  });

  final int? averageSleepMinutes;
  final int nightsWithSleep;
  final Map<SleepLevel, int> nightsByLevel;
  final int? averageSteps;
  final int activeMinutes;
  final int? averageHeartRate;
  final int? averageRestingHeartRate;
  final int? averageOxygen;
  final int? lowestOxygen;
  final double? averageWakeUps;

  final int gamesCompleted;
  final int gamesStoppedEarly;
  final double? averageAccuracy;
  final int tasksDone;
  final int tasksPlanned;
  final int tasksMissed;
  final int activeDays;
  final Map<String, int> moods;

  /// The plain-language health notes at the time of writing.
  final List<String> healthNotes;

  bool get hasHealth => nightsWithSleep > 0 || averageSteps != null || averageHeartRate != null;

  int nights(SleepLevel level) => nightsByLevel[level] ?? 0;

  /// Builds the figures for [range] from live data. [healthDays] may reach
  /// back before the week (for each night's usual).
  factory WeeklySnapshot.build({
    required DateRangeX range,
    required List<DailyHealth> healthDays,
    required List<GameSession> sessions,
    required List<ScheduleActivity> schedules,
    required List<CaregiverFeedback> feedback,
    required String patientName,
    required DateTime now,
  }) {
    final h = metrics.HealthPeriodStats.of(healthDays, start: range.start, end: range.end);
    final e = EngagementReport(sessions: sessions, schedules: schedules, feedback: feedback, now: now).statsFor(range);
    // Notes as of the week's last day (or today, for the current week).
    final lastDay = range.end.isAfter(now) ? now : range.end.subtract(const Duration(minutes: 1));
    final upTo = healthDays.where((d) => d.date.compareTo(dayKey(range.end)) < 0).toList();
    return WeeklySnapshot(
      averageSleepMinutes: h.averageSleepMinutes,
      nightsWithSleep: h.nightsWithSleep,
      nightsByLevel: h.nightsByLevel,
      averageSteps: h.averageSteps,
      activeMinutes: h.activeMinutes,
      averageHeartRate: h.averageHeartRate,
      averageRestingHeartRate: h.averageRestingHeartRate,
      averageOxygen: h.averageOxygen,
      lowestOxygen: h.lowestOxygen,
      averageWakeUps: h.averageWakeUps,
      gamesCompleted: e.gamesCompleted,
      gamesStoppedEarly: e.gamesStoppedEarly,
      averageAccuracy: e.averageAccuracy,
      tasksDone: e.tasksDone,
      tasksPlanned: e.tasksPlanned,
      tasksMissed: e.tasksMissed,
      activeDays: e.activeDays,
      moods: e.moods,
      healthNotes: metrics.healthNotes(upTo, name: patientName, now: lastDay),
    );
  }

  factory WeeklySnapshot.fromMap(Map<String, dynamic> m) {
    int? i(Object? v) => (v as num?)?.round();
    final levels = (m['nightsByLevel'] as Map?) ?? const {};
    return WeeklySnapshot(
      averageSleepMinutes: i(m['averageSleepMinutes']),
      nightsWithSleep: i(m['nightsWithSleep']) ?? 0,
      nightsByLevel: {
        for (final l in SleepLevel.values)
          if (levels[l.name] != null) l: (levels[l.name] as num).round(),
      },
      averageSteps: i(m['averageSteps']),
      activeMinutes: i(m['activeMinutes']) ?? 0,
      averageHeartRate: i(m['averageHeartRate']),
      averageRestingHeartRate: i(m['averageRestingHeartRate']),
      averageOxygen: i(m['averageOxygen']),
      lowestOxygen: i(m['lowestOxygen']),
      averageWakeUps: (m['averageWakeUps'] as num?)?.toDouble(),
      gamesCompleted: i(m['gamesCompleted']) ?? 0,
      gamesStoppedEarly: i(m['gamesStoppedEarly']) ?? 0,
      averageAccuracy: (m['averageAccuracy'] as num?)?.toDouble(),
      tasksDone: i(m['tasksDone']) ?? 0,
      tasksPlanned: i(m['tasksPlanned']) ?? 0,
      tasksMissed: i(m['tasksMissed']) ?? 0,
      activeDays: i(m['activeDays']) ?? 0,
      moods: {for (final e in ((m['moods'] as Map?) ?? const {}).entries) '${e.key}': (e.value as num).round()},
      healthNotes: [for (final s in (m['healthNotes'] as List?) ?? const []) '$s'],
    );
  }

  Map<String, dynamic> toMap() => {
        'averageSleepMinutes': averageSleepMinutes,
        'nightsWithSleep': nightsWithSleep,
        'nightsByLevel': {for (final e in nightsByLevel.entries) e.key.name: e.value},
        'averageSteps': averageSteps,
        'activeMinutes': activeMinutes,
        'averageHeartRate': averageHeartRate,
        'averageRestingHeartRate': averageRestingHeartRate,
        'averageOxygen': averageOxygen,
        'lowestOxygen': lowestOxygen,
        'averageWakeUps': averageWakeUps,
        'gamesCompleted': gamesCompleted,
        'gamesStoppedEarly': gamesStoppedEarly,
        'averageAccuracy': averageAccuracy,
        'tasksDone': tasksDone,
        'tasksPlanned': tasksPlanned,
        'tasksMissed': tasksMissed,
        'activeDays': activeDays,
        'moods': moods,
        'healthNotes': healthNotes,
      };
}

/// A caregiver's report on one week (Monday to Sunday) for one patient,
/// saved as `weeklyReports/{patientId}_{weekStart}`: one per week, so
/// preparing the same week again edits it.
class WeeklyReport {
  const WeeklyReport({
    required this.patientId,
    required this.weekStart,
    required this.authorUid,
    required this.authorName,
    required this.snapshot,
    required this.createdAt,
    required this.updatedAt,
    this.overall,
    this.events = const [],
    this.eventNotes = '',
    this.mood = '',
    this.sleepNotes = '',
    this.eatingNotes = '',
    this.medicineNotes = '',
    this.highlights = '',
    this.concerns = '',
    this.questionsForDoctor = '',
    this.nextWeekPlan = '',
    this.sharedWithDoctor = false,
    this.sharedAt,
    this.doctorComment,
    this.reviewedAt,
    this.reviewedByName,
  });

  final String patientId;

  /// Monday of the week, local date.
  final DateTime weekStart;
  final String authorUid;
  final String authorName;
  final WeeklySnapshot snapshot;
  final DateTime createdAt;
  final DateTime updatedAt;

  final WeekOverall? overall;
  final List<WeekEvent> events;
  final String eventNotes;
  final String mood;
  final String sleepNotes;
  final String eatingNotes;
  final String medicineNotes;
  final String highlights;
  final String concerns;
  final String questionsForDoctor;
  final String nextWeekPlan;

  /// Assigned doctors can read the report only once this is on.
  final bool sharedWithDoctor;
  final DateTime? sharedAt;

  /// The doctor's reply, written by the doctor only.
  final String? doctorComment;
  final DateTime? reviewedAt;
  final String? reviewedByName;

  static String idFor(String patientId, DateTime weekStart) => '${patientId}_${dayKey(weekStart)}';

  String get id => idFor(patientId, weekStart);
  DateTime get weekEnd => weekStart.add(const Duration(days: 7));
  DateRangeX get range => DateRangeX(weekStart, weekEnd);

  /// "Mon 14 – Sun 20 Dec 2026".
  String get weekLabel => weekLabelFor(weekStart);

  factory WeeklyReport.fromMap(Map<String, dynamic> m) {
    DateTime? ts(Object? v) => v is Timestamp ? v.toDate() : null;
    String s(Object? v) => v as String? ?? '';
    return WeeklyReport(
      patientId: s(m['patientId']),
      weekStart: DateTime.parse(m['weekStart'] as String? ?? '1970-01-01'),
      authorUid: s(m['authorUid']),
      authorName: s(m['authorName']),
      snapshot: WeeklySnapshot.fromMap((m['snapshot'] as Map?)?.cast<String, dynamic>() ?? const {}),
      createdAt: ts(m['createdAt']) ?? DateTime.fromMillisecondsSinceEpoch(0),
      updatedAt: ts(m['updatedAt']) ?? DateTime.fromMillisecondsSinceEpoch(0),
      overall: WeekOverall.parse(m['overall']),
      events: WeekEvent.parseAll(m['events']),
      eventNotes: s(m['eventNotes']),
      mood: s(m['mood']),
      sleepNotes: s(m['sleepNotes']),
      eatingNotes: s(m['eatingNotes']),
      medicineNotes: s(m['medicineNotes']),
      highlights: s(m['highlights']),
      concerns: s(m['concerns']),
      questionsForDoctor: s(m['questionsForDoctor']),
      nextWeekPlan: s(m['nextWeekPlan']),
      sharedWithDoctor: m['sharedWithDoctor'] == true,
      sharedAt: ts(m['sharedAt']),
      doctorComment: m['doctorComment'] as String?,
      reviewedAt: ts(m['reviewedAt']),
      reviewedByName: m['reviewedByName'] as String?,
    );
  }

  /// The caregiver's fields only. Saved with merge, so a doctor's reply is
  /// never overwritten by the caregiver editing the report.
  Map<String, dynamic> toCaregiverMap() => {
        'patientId': patientId,
        'weekStart': dayKey(weekStart),
        'authorUid': authorUid,
        'authorName': authorName,
        'snapshot': snapshot.toMap(),
        'createdAt': Timestamp.fromDate(createdAt),
        'updatedAt': Timestamp.fromDate(updatedAt),
        'overall': overall?.name,
        'events': [for (final e in events) e.name],
        'eventNotes': eventNotes,
        'mood': mood,
        'sleepNotes': sleepNotes,
        'eatingNotes': eatingNotes,
        'medicineNotes': medicineNotes,
        'highlights': highlights,
        'concerns': concerns,
        'questionsForDoctor': questionsForDoctor,
        'nextWeekPlan': nextWeekPlan,
        'sharedWithDoctor': sharedWithDoctor,
        'sharedAt': sharedAt == null ? null : Timestamp.fromDate(sharedAt!),
      };

  /// The report as plain text, to paste into a message or email.
  String toPlainText({required String patientName}) {
    final b = StringBuffer();
    final s = snapshot;
    String hm(int m) => '${m ~/ 60} h ${(m % 60).toString().padLeft(2, '0')} min';
    void section(String title, String text) {
      if (text.trim().isEmpty) return;
      b
        ..writeln()
        ..writeln(title)
        ..writeln(text.trim());
    }

    b.writeln('Weekly report: $patientName');
    b.writeln(weekLabel);
    b.writeln('Prepared by $authorName on ${DateFormat('d MMM yyyy').format(updatedAt)}');
    if (overall != null) b.writeln('Overall: ${overall!.label}');

    b
      ..writeln()
      ..writeln('SLEEP & HEALTH (from the watch or band)');
    if (!s.hasHealth) {
      b.writeln('Nothing shared from the watch or band this week.');
    } else {
      if (s.averageSleepMinutes != null) {
        b.writeln('Average sleep: ${hm(s.averageSleepMinutes!)} over ${s.nightsWithSleep} nights');
        b.writeln('Nights: ${[
          for (final l in SleepLevel.values)
            if (s.nights(l) > 0) '${s.nights(l)} ${l.short.toLowerCase()}',
        ].join(', ')}');
      }
      if (s.averageWakeUps != null) b.writeln('Wake-ups per night: ${s.averageWakeUps!.toStringAsFixed(1)}');
      if (s.averageSteps != null) b.writeln('Average steps: ${NumberFormat.decimalPattern().format(s.averageSteps)}');
      if (s.activeMinutes > 0) b.writeln('Active time: ${s.activeMinutes} min');
      if (s.averageHeartRate != null) b.writeln('Average heart rate: ${s.averageHeartRate} bpm');
      if (s.averageRestingHeartRate != null) b.writeln('Resting heart rate: ${s.averageRestingHeartRate} bpm');
      if (s.averageOxygen != null) b.writeln('Blood oxygen: ${s.averageOxygen}% average, lowest ${s.lowestOxygen}%');
    }
    for (final n in s.healthNotes) {
      b.writeln('• $n');
    }

    b
      ..writeln()
      ..writeln('ACTIVITIES')
      ..writeln(
          'Daily tasks: ${s.tasksDone} of ${s.tasksPlanned} done${s.tasksMissed > 0 ? ', ${s.tasksMissed} missed' : ''}')
      ..writeln('Games completed: ${s.gamesCompleted}'
          '${s.averageAccuracy == null ? '' : ', average accuracy ${(s.averageAccuracy! * 100).round()}%'}')
      ..writeln('Active days: ${s.activeDays} of 7');

    if (events.isNotEmpty || eventNotes.trim().isNotEmpty) {
      b
        ..writeln()
        ..writeln('THIS WEEK');
      for (final e in events) {
        b.writeln('• ${e.label}');
      }
      if (eventNotes.trim().isNotEmpty) b.writeln(eventNotes.trim());
    }
    section('MOOD & BEHAVIOUR', mood);
    section('SLEEP (caregiver\'s notes)', sleepNotes);
    section('EATING & DRINKING', eatingNotes);
    section('MEDICINES', medicineNotes);
    section('GOOD MOMENTS', highlights);
    section('CONCERNS', concerns);
    section('QUESTIONS FOR THE DOCTOR', questionsForDoctor);
    section('PLAN FOR NEXT WEEK', nextWeekPlan);
    if (doctorComment != null && doctorComment!.trim().isNotEmpty) {
      section('DOCTOR\'S REPLY${reviewedByName == null ? '' : ' (${reviewedByName!})'}', doctorComment!);
    }
    b
      ..writeln()
      ..writeln('Watch and band figures are for awareness only, not medical measurements.');
    return b.toString();
  }
}

/// Monday of the week containing [day].
DateTime mondayOf(DateTime day) {
  final d = startOfDay(day);
  return d.subtract(Duration(days: d.weekday - 1));
}

String weekLabelFor(DateTime monday) {
  final sunday = monday.add(const Duration(days: 6));
  final sameMonth = monday.month == sunday.month;
  return '${DateFormat(sameMonth ? 'EEE d' : 'EEE d MMM').format(monday)} – '
      '${DateFormat('EEE d MMM yyyy').format(sunday)}';
}

/// The week a caregiver most likely wants to write up: this week from
/// Saturday on, otherwise last week.
DateTime defaultReportWeek(DateTime now) {
  final thisMonday = mondayOf(now);
  return now.weekday >= DateTime.saturday ? thisMonday : thisMonday.subtract(const Duration(days: 7));
}
