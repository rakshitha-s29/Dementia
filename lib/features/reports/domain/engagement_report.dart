import 'package:dementia_care/features/cognitive_games/domain/game_catalog.dart';
import 'package:dementia_care/features/schedule/domain/patient_task_status.dart';
import 'package:dementia_care/shared/models/models.dart';

/// A half-open date range [start, end).
class DateRangeX {
  const DateRangeX(this.start, this.end);

  final DateTime start;
  final DateTime end;

  bool contains(DateTime t) => !t.isBefore(start) && t.isBefore(end);
  int get days => end.difference(start).inDays;
}

DateTime dayStart(DateTime t) => DateTime(t.year, t.month, t.day);

enum ReportPeriod { day, week, month }

/// The two ranges compared for a period. Comparisons are like-for-like:
/// "this week so far" is compared with the same weekdays last week, and
/// "this month so far" with the same dates last month, so a partial period
/// is never judged against a full one.
(DateRangeX current, DateRangeX previous, String currentLabel, String previousLabel) comparisonRanges(
  ReportPeriod period,
  DateTime now,
) {
  final today = dayStart(now);
  final tomorrow = today.add(const Duration(days: 1));
  switch (period) {
    case ReportPeriod.day:
      final yesterday = today.subtract(const Duration(days: 1));
      final before = today.subtract(const Duration(days: 2));
      return (DateRangeX(yesterday, today), DateRangeX(before, yesterday), 'Yesterday', 'Day before');
    case ReportPeriod.week:
      final monday = today.subtract(Duration(days: today.weekday - 1));
      final prevMonday = monday.subtract(const Duration(days: 7));
      final sameDayLastWeek = tomorrow.subtract(const Duration(days: 7));
      return (
        DateRangeX(monday, tomorrow),
        DateRangeX(prevMonday, sameDayLastWeek),
        'This week',
        'Same days last week'
      );
    case ReportPeriod.month:
      final first = DateTime(today.year, today.month);
      final prevFirst = DateTime(today.year, today.month - 1);
      // Same number of days into last month, clamped to its length.
      final daysIn = today.day;
      final prevLength = DateTime(today.year, today.month, 0).day;
      final prevEnd = prevFirst.add(Duration(days: daysIn < prevLength ? daysIn : prevLength));
      return (DateRangeX(first, tomorrow), DateRangeX(prevFirst, prevEnd), 'This month', 'Same days last month');
  }
}

/// Engagement figures for one date range. Activity measures only.
class PeriodStats {
  const PeriodStats({
    required this.gamesCompleted,
    required this.gamesStoppedEarly,
    required this.averageAccuracy,
    required this.totalAttempts,
    required this.averageSeconds,
    required this.activeDays,
    required this.tasksDone,
    required this.tasksMissed,
    required this.tasksPlanned,
    required this.moods,
  });

  final int gamesCompleted;
  final int gamesStoppedEarly;

  /// Mean accuracy 0–1 of completed games, or null when none.
  final double? averageAccuracy;
  final int totalAttempts;
  final int? averageSeconds;

  /// Days with at least one game or completed task (activity frequency).
  final int activeDays;
  final int tasksDone;
  final int tasksMissed;
  final int tasksPlanned;

  /// Caregiver feedback mood-tag counts.
  final Map<String, int> moods;

  int get gamesPlayed => gamesCompleted + gamesStoppedEarly;
}

/// Per-game figures for a range.
class GameStats {
  const GameStats({
    required this.gameId,
    required this.sessions,
    required this.averageScore,
    required this.bestScore,
    required this.averageAccuracy,
    required this.averageAttempts,
    required this.averageSeconds,
    required this.mostPlayedLevel,
  });

  final String gameId;
  final int sessions;
  final double averageScore;
  final int bestScore;
  final double averageAccuracy;
  final double averageAttempts;
  final int averageSeconds;
  final DifficultyLevel mostPlayedLevel;
}

/// One day in the daily series.
class DayPoint {
  const DayPoint({required this.day, required this.games, required this.tasksDone, required this.tasksMissed});

  final DateTime day;
  final int games;
  final int tasksDone;
  final int tasksMissed;
}

/// Weekly average accuracy for one game (null = not played that week).
class WeekPoint {
  const WeekPoint({required this.weekStart, required this.accuracyByGame});

  final DateTime weekStart;
  final Map<String, double?> accuracyByGame;
}

class EngagementReport {
  EngagementReport({
    required List<GameSession> sessions,
    required List<ScheduleActivity> schedules,
    required List<CaregiverFeedback> feedback,
    required this.now,
  })  : _sessions = sessions,
        _schedules = schedules,
        _feedback = feedback;

  final List<GameSession> _sessions;
  final List<ScheduleActivity> _schedules;
  final List<CaregiverFeedback> _feedback;
  final DateTime now;

  double? _mean(Iterable<double> xs) => xs.isEmpty ? null : xs.reduce((a, b) => a + b) / xs.length;

  PeriodStats statsFor(DateRangeX range) {
    final sessions = _sessions.where((s) => range.contains(s.completedAt)).toList();
    final completed = sessions.where((s) => !s.stoppedEarly).toList();
    final tasks = _schedules.where((a) => range.contains(a.scheduledAt)).toList();
    final statuses = [for (final a in tasks) PatientTaskStatus.effectiveScheduleStatus(a, now)];
    final activeDays = {
      for (final s in sessions) dayStart(s.completedAt),
      for (var i = 0; i < tasks.length; i++)
        if (statuses[i] == 'completed') dayStart(tasks[i].scheduledAt),
    };
    final moods = <String, int>{};
    for (final f in _feedback.where((f) => range.contains(f.createdAt))) {
      if (f.moodTag != null) moods[f.moodTag!] = (moods[f.moodTag!] ?? 0) + 1;
    }
    final avgSeconds = _mean(completed.map((s) => s.completionTimeSeconds.toDouble()));
    return PeriodStats(
      gamesCompleted: completed.length,
      gamesStoppedEarly: sessions.length - completed.length,
      averageAccuracy: _mean(completed.map((s) => s.accuracy)),
      totalAttempts: sessions.fold(0, (sum, s) => sum + s.attempts),
      averageSeconds: avgSeconds?.round(),
      activeDays: activeDays.length,
      tasksDone: statuses.where((s) => s == 'completed').length,
      tasksMissed: statuses.where((s) => s == 'missed').length,
      tasksPlanned: tasks.length,
      moods: moods,
    );
  }

  List<GameStats> gameStatsFor(DateRangeX range) {
    final result = <GameStats>[];
    for (final id in GameIds.all) {
      final mine = _sessions.where((s) => s.gameId == id && range.contains(s.completedAt)).toList();
      if (mine.isEmpty) continue;
      final levels = <DifficultyLevel, int>{};
      for (final s in mine) {
        levels[s.difficulty] = (levels[s.difficulty] ?? 0) + 1;
      }
      final topLevel = (levels.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).first.key;
      result.add(GameStats(
        gameId: id,
        sessions: mine.length,
        averageScore: _mean(mine.map((s) => s.score.toDouble()))!,
        bestScore: mine.map((s) => s.score).reduce((a, b) => a > b ? a : b),
        averageAccuracy: _mean(mine.map((s) => s.accuracy))!,
        averageAttempts: _mean(mine.map((s) => s.attempts.toDouble()))!,
        averageSeconds: _mean(mine.map((s) => s.completionTimeSeconds.toDouble()))!.round(),
        mostPlayedLevel: topLevel,
      ));
    }
    return result;
  }

  /// The last [days] days, oldest first, ending today.
  List<DayPoint> dailySeries({int days = 14}) {
    final today = dayStart(now);
    return [
      for (var i = days - 1; i >= 0; i--)
        () {
          final day = today.subtract(Duration(days: i));
          final range = DateRangeX(day, day.add(const Duration(days: 1)));
          final tasks = _schedules.where((a) => range.contains(a.scheduledAt));
          final statuses = tasks.map((a) => PatientTaskStatus.effectiveScheduleStatus(a, now)).toList();
          return DayPoint(
            day: day,
            games: _sessions.where((s) => range.contains(s.completedAt)).length,
            tasksDone: statuses.where((s) => s == 'completed').length,
            tasksMissed: statuses.where((s) => s == 'missed').length,
          );
        }(),
    ];
  }

  /// Weekly (Monday-start) average accuracy per game for the last [weeks] weeks.
  List<WeekPoint> weeklyAccuracy({int weeks = 8}) {
    final today = dayStart(now);
    final thisMonday = today.subtract(Duration(days: today.weekday - 1));
    return [
      for (var i = weeks - 1; i >= 0; i--)
        () {
          final start = thisMonday.subtract(Duration(days: 7 * i));
          final range = DateRangeX(start, start.add(const Duration(days: 7)));
          return WeekPoint(
            weekStart: start,
            accuracyByGame: {
              for (final id in GameIds.all)
                id: _mean(_sessions
                    .where((s) => s.gameId == id && !s.stoppedEarly && range.contains(s.completedAt))
                    .map((s) => s.accuracy)),
            },
          );
        }(),
    ];
  }
}
