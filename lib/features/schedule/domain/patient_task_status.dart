import 'package:dementia_care/shared/models/models.dart';

/// Pure status rules shared by Daily Schedule and Reminders so the patient UI,
/// missed-activity tracking, and tests all agree on what "missed" means.
class PatientTaskStatus {
  PatientTaskStatus._();

  /// A pending activity becomes missed this long after its scheduled time.
  static const Duration pendingGrace = Duration(hours: 1);

  /// A postponed activity becomes missed this long after its scheduled time.
  static const Duration postponedGrace = Duration(hours: 3);

  /// How long "Remind me later" pushes a reminder back.
  static const Duration reminderSnooze = Duration(minutes: 15);

  static bool isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// Activities scheduled on the same calendar day as [now], earliest first.
  static List<ScheduleActivity> todaysActivities(
    List<ScheduleActivity> all,
    DateTime now,
  ) {
    return all.where((a) => isSameDay(a.scheduledAt, now)).toList()
      ..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
  }

  /// Status to display for [activity], treating overdue open items as missed.
  static String effectiveScheduleStatus(ScheduleActivity activity, DateTime now) {
    if (activity.status == 'pending' &&
        now.isAfter(activity.scheduledAt.add(pendingGrace))) {
      return 'missed';
    }
    if (activity.status == 'postponed' &&
        now.isAfter(activity.scheduledAt.add(postponedGrace))) {
      return 'missed';
    }
    return activity.status;
  }

  /// Open activities whose stored status should be updated to `missed`.
  static List<ScheduleActivity> newlyMissed(
    List<ScheduleActivity> all,
    DateTime now,
  ) {
    return all
        .where((a) =>
            a.status != 'missed' &&
            effectiveScheduleStatus(a, now) == 'missed')
        .toList();
  }

  static bool isOpenSchedule(String status) =>
      status == 'pending' || status == 'postponed';

  /// When the reminder should next sound (snoozed time wins).
  static DateTime reminderDueAt(ReminderItem reminder) =>
      reminder.status == 'postponed' && reminder.postponedUntil != null
          ? reminder.postponedUntil!
          : reminder.triggerAt;

  static bool isOpenReminder(ReminderItem reminder) =>
      reminder.status == 'upcoming' || reminder.status == 'postponed';

  static bool isReminderDue(ReminderItem reminder, DateTime now) =>
      isOpenReminder(reminder) && !reminderDueAt(reminder).isAfter(now);

  /// Open reminders, soonest first.
  static List<ReminderItem> openReminders(List<ReminderItem> all) {
    return all.where(isOpenReminder).toList()
      ..sort((a, b) => reminderDueAt(a).compareTo(reminderDueAt(b)));
  }
}
