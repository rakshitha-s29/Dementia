import 'package:dementia_care/features/health_data/domain/daily_health.dart';

/// How a night's sleep compares with the patient's usual sleep, shown as
/// green, yellow, orange and red. For awareness only, not a diagnosis.
enum SleepLevel {
  /// About usual or more (green).
  good,

  /// A little less than usual (yellow).
  slightlyLow,

  /// Clearly less than usual (orange).
  low,

  /// Much less than usual, or very short (red).
  veryLow;

  /// Worse of two levels.
  SleepLevel atLeast(SleepLevel other) => index >= other.index ? this : other;
}

/// Plain-English labels for caregivers and doctors (the patient's own screen
/// uses translated text).
extension SleepLevelText on SleepLevel {
  String get label => switch (this) {
        SleepLevel.good => 'Usual or more',
        SleepLevel.slightlyLow => 'A little less than usual',
        SleepLevel.low => 'Less than usual',
        SleepLevel.veryLow => 'Much less than usual',
      };

  /// One word for tight spaces (table cells, chart legends).
  String get short => switch (this) {
        SleepLevel.good => 'Good',
        SleepLevel.slightlyLow => 'Slightly low',
        SleepLevel.low => 'Low',
        SleepLevel.veryLow => 'Very low',
      };
}

/// One night rated against the patient's usual sleep.
class SleepCheck {
  const SleepCheck({
    required this.date,
    required this.minutes,
    required this.usualMinutes,
    required this.usualFromOwnNights,
    required this.level,
  });

  /// The morning the patient woke up (yyyy-MM-dd).
  final String date;
  final int minutes;

  /// The patient's average over recent nights, or [SleepRules.recommendedMinutes]
  /// until there are enough nights to average.
  final int usualMinutes;

  /// False while the usual is the general 7-hour guide, not their own nights.
  final bool usualFromOwnNights;
  final SleepLevel level;

  /// Minutes more (+) or less (−) than usual.
  int get difference => minutes - usualMinutes;
}

/// The thresholds, in one place so the app, reports and tests agree.
class SleepRules {
  SleepRules._();

  /// Older adults are advised 7–8 hours; used until the patient has a usual.
  static const recommendedMinutes = 7 * 60;

  /// Nights needed before their own average is used.
  static const minNightsForUsual = 3;

  /// How many earlier nights make up "usual".
  static const usualWindow = 14;

  /// Share of usual sleep at or above which a night is green, yellow, orange.
  static const goodShare = 0.95;
  static const slightlyLowShare = 0.85;
  static const lowShare = 0.70;

  /// However usual it is for them, a short night is never green:
  /// under 6 h is at least yellow, under 5 h orange, under 4 h red.
  static SleepLevel floorFor(int minutes) => minutes < 4 * 60
      ? SleepLevel.veryLow
      : minutes < 5 * 60
          ? SleepLevel.low
          : minutes < 6 * 60
              ? SleepLevel.slightlyLow
              : SleepLevel.good;

  static SleepLevel levelFor(int minutes, int usual) {
    final share = usual <= 0 ? 1.0 : minutes / usual;
    final byShare = share >= goodShare
        ? SleepLevel.good
        : share >= slightlyLowShare
            ? SleepLevel.slightlyLow
            : share >= lowShare
                ? SleepLevel.low
                : SleepLevel.veryLow;
    return byShare.atLeast(floorFor(minutes));
  }
}

/// Rates [night] against up to [SleepRules.usualWindow] nights before it in
/// [history] (any order; days without sleep are ignored). Null when [night]
/// has no sleep.
SleepCheck? checkSleep(DailyHealth night, Iterable<DailyHealth> history) {
  if (!night.hasSleep) return null;
  final earlier = history.where((d) => d.hasSleep && d.date.compareTo(night.date) < 0).toList()
    ..sort((a, b) => b.date.compareTo(a.date));
  final window = earlier.take(SleepRules.usualWindow).toList();
  final own = window.length >= SleepRules.minNightsForUsual;
  final usual =
      own ? (window.fold<int>(0, (a, d) => a + d.sleepMinutes) / window.length).round() : SleepRules.recommendedMinutes;
  return SleepCheck(
    date: night.date,
    minutes: night.sleepMinutes,
    usualMinutes: usual,
    usualFromOwnNights: own,
    level: SleepRules.levelFor(night.sleepMinutes, usual),
  );
}

/// Every night in [days] that has sleep, rated against the nights before it.
/// [days] may include older nights used only as history.
List<SleepCheck> checkNights(List<DailyHealth> days, {String? fromDate}) => [
      for (final d in days)
        if (d.hasSleep && (fromDate == null || d.date.compareTo(fromDate) >= 0)) checkSleep(d, days)!,
    ];

/// The most recent night with sleep, rated. Null when none.
SleepCheck? lastNightCheck(List<DailyHealth> days) {
  final withSleep = days.where((d) => d.hasSleep).toList()..sort((a, b) => a.date.compareTo(b.date));
  return withSleep.isEmpty ? null : checkSleep(withSleep.last, days);
}
