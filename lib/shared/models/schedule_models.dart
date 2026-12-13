import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dementia_care/shared/models/firestore_model_helper.dart';

/// Daily scheduled activity in `schedules/{scheduleId}`.
class ScheduleActivity {
  const ScheduleActivity({
    required this.scheduleId,
    required this.patientId,
    required this.title,
    required this.scheduledAt,
    required this.createdByUid,
    required this.updatedAt,
    required this.idempotencyKey,
    this.description,
    this.status = 'pending',
    this.audioPromptEnabled = true,
    this.completedAt,
    this.assistanceRequested = false,
  });

  final String scheduleId;
  final String patientId;
  final String title;
  final String? description;
  final DateTime scheduledAt;
  final String status; // pending | completed | postponed | missed
  final bool audioPromptEnabled;
  final DateTime? completedAt;
  final bool assistanceRequested;
  final String createdByUid;
  final DateTime updatedAt;
  final String idempotencyKey;

  factory ScheduleActivity.fromMap(Map<String, dynamic> map, {String? id}) {
    return ScheduleActivity(
      scheduleId: id ?? (map['scheduleId'] as String? ?? ''),
      patientId: map['patientId'] as String? ?? '',
      title: map['title'] as String? ?? '',
      description: map['description'] as String?,
      scheduledAt: FirestoreModelHelper.parseDateTime(map['scheduledAt']),
      status: map['status'] as String? ?? 'pending',
      audioPromptEnabled: map['audioPromptEnabled'] as bool? ?? true,
      completedAt: FirestoreModelHelper.parseNullableDateTime(map['completedAt']),
      assistanceRequested: map['assistanceRequested'] as bool? ?? false,
      createdByUid: map['createdByUid'] as String? ?? '',
      updatedAt: FirestoreModelHelper.parseDateTime(map['updatedAt']),
      idempotencyKey: map['idempotencyKey'] as String? ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'scheduleId': scheduleId,
      'patientId': patientId,
      'title': title,
      'description': description,
      'scheduledAt': Timestamp.fromDate(scheduledAt),
      'status': status,
      'audioPromptEnabled': audioPromptEnabled,
      'completedAt':
          completedAt != null ? Timestamp.fromDate(completedAt!) : null,
      'assistanceRequested': assistanceRequested,
      'createdByUid': createdByUid,
      'updatedAt': Timestamp.fromDate(updatedAt),
      'idempotencyKey': idempotencyKey,
    };
  }
}

/// Reminder item in `reminders/{reminderId}`.
class ReminderItem {
  const ReminderItem({
    required this.reminderId,
    required this.patientId,
    required this.title,
    required this.triggerAt,
    required this.createdByUid,
    required this.updatedAt,
    this.scheduleId,
    this.spokenMessage,
    this.status = 'upcoming',
    this.postponedUntil,
  });

  final String reminderId;
  final String patientId;
  final String? scheduleId;
  final String title;
  final String? spokenMessage;
  final DateTime triggerAt;
  final String status; // upcoming | acknowledged | postponed | missed
  final DateTime? postponedUntil;
  final String createdByUid;
  final DateTime updatedAt;

  factory ReminderItem.fromMap(Map<String, dynamic> map, {String? id}) {
    return ReminderItem(
      reminderId: id ?? (map['reminderId'] as String? ?? ''),
      patientId: map['patientId'] as String? ?? '',
      scheduleId: map['scheduleId'] as String?,
      title: map['title'] as String? ?? '',
      spokenMessage: map['spokenMessage'] as String?,
      triggerAt: FirestoreModelHelper.parseDateTime(map['triggerAt']),
      status: map['status'] as String? ?? 'upcoming',
      postponedUntil:
          FirestoreModelHelper.parseNullableDateTime(map['postponedUntil']),
      createdByUid: map['createdByUid'] as String? ?? '',
      updatedAt: FirestoreModelHelper.parseDateTime(map['updatedAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'reminderId': reminderId,
      'patientId': patientId,
      'scheduleId': scheduleId,
      'title': title,
      'spokenMessage': spokenMessage,
      'triggerAt': Timestamp.fromDate(triggerAt),
      'status': status,
      'postponedUntil':
          postponedUntil != null ? Timestamp.fromDate(postponedUntil!) : null,
      'createdByUid': createdByUid,
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }
}
