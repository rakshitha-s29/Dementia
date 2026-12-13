import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dementia_care/shared/models/firestore_model_helper.dart';

/// Personal patient journal entry in `journalEntries/{entryId}`.
class JournalEntry {
  const JournalEntry({
    required this.entryId,
    required this.patientId,
    required this.authorUid,
    required this.createdAt,
    required this.updatedAt,
    required this.idempotencyKey,
    this.textContent,
    this.photoUrl,
    this.voiceNoteUrl,
    this.voiceDurationSeconds,
    this.canPatientDelete = true,
  });

  final String entryId;
  final String patientId;
  final String authorUid;
  final String? textContent;
  final String? photoUrl;
  final String? voiceNoteUrl;
  final int? voiceDurationSeconds;
  final bool canPatientDelete;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String idempotencyKey;

  factory JournalEntry.fromMap(Map<String, dynamic> map, {String? id}) {
    return JournalEntry(
      entryId: id ?? (map['entryId'] as String? ?? ''),
      patientId: map['patientId'] as String? ?? '',
      authorUid: map['authorUid'] as String? ?? '',
      textContent: map['textContent'] as String?,
      photoUrl: map['photoUrl'] as String?,
      voiceNoteUrl: map['voiceNoteUrl'] as String?,
      voiceDurationSeconds: (map['voiceDurationSeconds'] as num?)?.toInt(),
      canPatientDelete: map['canPatientDelete'] as bool? ?? true,
      createdAt: FirestoreModelHelper.parseDateTime(map['createdAt']),
      updatedAt: FirestoreModelHelper.parseDateTime(map['updatedAt']),
      idempotencyKey: map['idempotencyKey'] as String? ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'entryId': entryId,
      'patientId': patientId,
      'authorUid': authorUid,
      'textContent': textContent,
      'photoUrl': photoUrl,
      'voiceNoteUrl': voiceNoteUrl,
      'voiceDurationSeconds': voiceDurationSeconds,
      'canPatientDelete': canPatientDelete,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
      'idempotencyKey': idempotencyKey,
    };
  }
}
