import 'package:intl/intl.dart';
import 'package:dementia_care/features/appointments/presentation/appointments_screen.dart';
import 'package:dementia_care/shared/models/models.dart';

/// A change the assistant suggests. Nothing is saved until the caregiver
/// taps Confirm.
class AssistantProposal {
  const AssistantProposal({
    required this.type,
    this.title = '',
    this.spokenMessage,
    this.description,
    this.time,
    this.startDate,
    this.days = 1,
    this.remindMinutesBefore,
    this.doctorUid = '',
    this.doctorName = '',
    this.clinic = '',
    this.date,
    this.reason,
    this.reminderIds = const [],
    this.summary = '',
  });

  /// reminders | schedule | appointment | cancelReminders
  final String type;
  final String title;
  final String? spokenMessage;
  final String? description;

  /// HH:mm, local.
  final String? time;

  /// yyyy-MM-dd (reminders, schedule).
  final String? startDate;
  final int days;
  final int? remindMinutesBefore;

  final String doctorUid;
  final String doctorName;
  final String clinic;

  /// yyyy-MM-dd (appointment).
  final String? date;
  final String? reason;

  final List<String> reminderIds;
  final String summary;

  factory AssistantProposal.fromMap(Map<String, dynamic> m) => AssistantProposal(
        type: m['type'] as String? ?? '',
        title: m['title'] as String? ?? '',
        spokenMessage: m['spokenMessage'] as String?,
        description: m['description'] as String?,
        time: m['time'] as String?,
        startDate: m['startDate'] as String?,
        days: (m['days'] as num?)?.toInt() ?? 1,
        remindMinutesBefore: (m['remindMinutesBefore'] as num?)?.toInt(),
        doctorUid: m['doctorUid'] as String? ?? '',
        doctorName: m['doctorName'] as String? ?? '',
        clinic: m['clinic'] as String? ?? '',
        date: m['date'] as String?,
        reason: m['reason'] as String?,
        reminderIds: [for (final id in (m['reminderIds'] as List?) ?? const []) id.toString()],
        summary: m['summary'] as String? ?? '',
      );

  Map<String, dynamic> toMap() => {
        'type': type,
        'title': title,
        if (spokenMessage != null) 'spokenMessage': spokenMessage,
        if (description != null) 'description': description,
        if (time != null) 'time': time,
        if (startDate != null) 'startDate': startDate,
        'days': days,
        if (remindMinutesBefore != null) 'remindMinutesBefore': remindMinutesBefore,
        'doctorUid': doctorUid,
        'doctorName': doctorName,
        'clinic': clinic,
        if (date != null) 'date': date,
        if (reason != null) 'reason': reason,
        if (reminderIds.isNotEmpty) 'reminderIds': reminderIds,
        'summary': summary,
      };

  AssistantProposal copyWith({String? time, int? days, String? startDate, String? date}) => AssistantProposal(
        type: type,
        title: title,
        spokenMessage: spokenMessage,
        description: description,
        time: time ?? this.time,
        startDate: startDate ?? this.startDate,
        days: days ?? this.days,
        remindMinutesBefore: remindMinutesBefore,
        doctorUid: doctorUid,
        doctorName: doctorName,
        clinic: clinic,
        date: date ?? this.date,
        reason: reason,
        reminderIds: reminderIds,
        summary: summary,
      );

  bool get isKnown => const {'reminders', 'schedule', 'appointment', 'cancelReminders'}.contains(type);

  /// First occurrence, in local time.
  DateTime? get firstAt => _at(type == 'appointment' ? date : startDate, time);

  /// Every occurrence (one per day for reminders and schedule items).
  List<DateTime> get occurrences {
    final first = firstAt;
    if (first == null) return const [];
    if (type == 'appointment') return [first];
    return [
      for (var i = 0; i < days.clamp(1, 30); i++)
        DateTime(first.year, first.month, first.day + i, first.hour, first.minute)
    ];
  }

  static DateTime? _at(String? date, String? time) {
    if (date == null || time == null) return null;
    final d = DateTime.tryParse(date);
    final parts = time.split(':');
    if (d == null || parts.length != 2) return null;
    final h = int.tryParse(parts[0]), m = int.tryParse(parts[1]);
    if (h == null || m == null) return null;
    return DateTime(d.year, d.month, d.day, h, m);
  }

  /// Card heading, e.g. "Reminder".
  String get kindLabel => switch (type) {
        'reminders' => days > 1 ? 'Daily reminder' : 'Reminder',
        'schedule' => days > 1 ? 'Daily activity' : 'Activity',
        'appointment' => 'Doctor appointment',
        'cancelReminders' => 'Cancel reminders',
        _ => 'Suggestion',
      };

  /// One or two plain lines describing what will be saved.
  String describe() {
    final first = firstAt;
    final time = first == null ? '' : DateFormat.jm().format(first);
    final day = first == null ? '' : DateFormat('EEE d MMM').format(first);
    switch (type) {
      case 'reminders':
      case 'schedule':
        final when = days > 1 ? '$time every day for $days days, from $day' : '$time on $day';
        final before = type == 'schedule' && remindMinutesBefore != null
            ? (remindMinutesBefore == 0 ? ' · reminder at the time' : ' · reminder $remindMinutesBefore min before')
            : '';
        return '$title\n$when$before';
      case 'appointment':
        return '$doctorName${clinic.isEmpty ? '' : ', $clinic'}\n$day at $time${reason == null ? '' : ' · $reason'}';
      case 'cancelReminders':
        return '$summary (${reminderIds.length} reminder${reminderIds.length == 1 ? '' : 's'})';
      default:
        return title;
    }
  }
}

/// "Ask the doctor" flag from the assistant.
class AssistantAdvice {
  const AssistantAdvice({required this.urgency, required this.reason, this.doctorName = '', this.doctorPhone = ''});

  /// routine | soon | urgent | emergency
  final String urgency;
  final String reason;
  final String doctorName;
  final String doctorPhone;

  factory AssistantAdvice.fromMap(Map<String, dynamic> m) => AssistantAdvice(
        urgency: m['urgency'] as String? ?? 'routine',
        reason: m['reason'] as String? ?? '',
        doctorName: m['doctorName'] as String? ?? '',
        doctorPhone: m['doctorPhone'] as String? ?? '',
      );

  Map<String, dynamic> toMap() => {
        'urgency': urgency,
        'reason': reason,
        'doctorName': doctorName,
        'doctorPhone': doctorPhone,
      };

  bool get isEmergency => urgency == 'emergency';

  String get heading => switch (urgency) {
        'emergency' => 'Call 112 now',
        'urgent' => 'Contact the doctor today',
        'soon' => 'Ask the doctor in the next few days',
        _ => 'Mention this at the next visit',
      };
}

class AssistantReply {
  const AssistantReply({required this.text, this.proposals = const [], this.advice, this.suggestions = const []});

  final String text;
  final List<AssistantProposal> proposals;
  final AssistantAdvice? advice;

  /// Short next messages the caregiver can tap.
  final List<String> suggestions;

  factory AssistantReply.fromMap(Map<String, dynamic> m) => AssistantReply(
        text: m['reply'] as String? ?? '',
        proposals: [
          for (final p in (m['proposals'] as List?) ?? const [])
            if (p is Map) AssistantProposal.fromMap(Map<String, dynamic>.from(p)),
        ].where((p) => p.isKnown).toList(),
        advice: m['advice'] is Map ? AssistantAdvice.fromMap(Map<String, dynamic>.from(m['advice'] as Map)) : null,
        suggestions: [
          for (final s in (m['suggestions'] as List?) ?? const [])
            if (s is String && s.trim().isNotEmpty) s.trim(),
        ].take(3).toList(),
      );
}

/// What a confirmed proposal turns into, ready for the repositories.
class ProposalWrites {
  const ProposalWrites({
    this.schedules = const [],
    this.reminders = const [],
    this.appointment,
    this.appointmentReminder,
    this.deleteReminderIds = const [],
  });

  final List<ScheduleActivity> schedules;
  final List<ReminderItem> reminders;
  final AppointmentRecord? appointment;
  final ReminderItem? appointmentReminder;
  final List<String> deleteReminderIds;

  /// What to tell the caregiver (and the model) afterwards.
  String summary(AssistantProposal p) => switch (p.type) {
        'reminders' => 'Saved ${reminders.length} reminder${reminders.length == 1 ? '' : 's'}: ${p.title}.',
        'schedule' => 'Added ${schedules.length} schedule item${schedules.length == 1 ? '' : 's'}: ${p.title}.',
        'appointment' => 'Booked the appointment with ${p.doctorName}.',
        'cancelReminders' =>
          'Cancelled ${deleteReminderIds.length} reminder${deleteReminderIds.length == 1 ? '' : 's'}.',
        _ => 'Done.',
      };
}

/// Builds the records for a confirmed proposal. Pure, so it can be tested.
ProposalWrites buildWrites(
  AssistantProposal p, {
  required String patientId,
  required String uid,
  required DateTime now,
  required String Function(String collection) newId,
}) {
  switch (p.type) {
    case 'reminders':
      return ProposalWrites(reminders: [
        for (final at in p.occurrences.where((t) => t.isAfter(now)))
          ReminderItem(
            reminderId: newId('reminders'),
            patientId: patientId,
            title: p.title,
            spokenMessage: p.spokenMessage,
            triggerAt: at,
            createdByUid: uid,
            updatedAt: now,
          ),
      ]);
    case 'schedule':
      final schedules = <ScheduleActivity>[];
      final reminders = <ReminderItem>[];
      for (final at in p.occurrences.where((t) => t.isAfter(now))) {
        final id = newId('schedules');
        schedules.add(ScheduleActivity(
          scheduleId: id,
          patientId: patientId,
          title: p.title,
          description: p.description,
          scheduledAt: at,
          createdByUid: uid,
          updatedAt: now,
          idempotencyKey: id,
        ));
        if (p.remindMinutesBefore != null) {
          reminders.add(ReminderItem(
            reminderId: newId('reminders'),
            patientId: patientId,
            scheduleId: id,
            title: p.title,
            spokenMessage: 'It is time to ${p.title}.',
            triggerAt: at.subtract(Duration(minutes: p.remindMinutesBefore!)),
            createdByUid: uid,
            updatedAt: now,
          ));
        }
      }
      return ProposalWrites(schedules: schedules, reminders: reminders);
    case 'appointment':
      final at = p.firstAt;
      if (at == null || !at.isAfter(now)) return const ProposalWrites();
      final id = newId('appointments');
      final appt = AppointmentRecord(
        appointmentId: id,
        patientId: patientId,
        doctorUid: p.doctorUid,
        doctorName: p.doctorName,
        hospitalOrClinic: p.clinic,
        scheduledAt: at,
        reason: p.reason,
        updatedAt: now,
      );
      return ProposalWrites(
        appointment: appt,
        // Same patient reminder as the Appointments screen: an hour before.
        appointmentReminder: appointmentReminderFor(appt, enabled: true, createdByUid: uid, now: now),
      );
    case 'cancelReminders':
      return ProposalWrites(deleteReminderIds: p.reminderIds);
    default:
      return const ProposalWrites();
  }
}
