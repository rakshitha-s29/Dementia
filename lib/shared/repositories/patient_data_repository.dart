import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dementia_care/core/constants/firestore_collections.dart';
import 'package:dementia_care/shared/models/models.dart';

/// Repository contract for all patient-facing Phase 3 data streams and actions.
abstract class PatientDataRepository {
  Stream<List<MemoryAlbum>> watchApprovedAlbums(String patientId);
  Stream<List<MemoryItem>> watchApprovedMemories(String patientId);
  Stream<List<FamiliarPerson>> watchFamiliarPeople(String patientId);

  Stream<List<JournalEntry>> watchJournalEntries(String patientId);
  Future<void> addJournalEntry(JournalEntry entry);
  Future<void> updateJournalEntryText({
    required String entryId,
    required String textContent,
  });
  Future<void> deleteJournalEntry(String entryId);

  /// Replaces a phone-local media path with its uploaded URL after sync.
  /// [field] is photoUrl or voiceNoteUrl.
  Future<void> updateJournalMedia({required String entryId, required String field, required String url});

  Stream<List<ScheduleActivity>> watchSchedules(String patientId);
  Future<void> updateScheduleStatus({
    required String scheduleId,
    required String status,
    DateTime? completedAt,
    bool? assistanceRequested,
  });

  Stream<List<ReminderItem>> watchReminders(String patientId);
  Future<void> updateReminderStatus({
    required String reminderId,
    required String status,
    DateTime? postponedUntil,
  });

  Future<void> sendAssistanceNotification({
    required String recipientUid,
    required String patientId,
    required String title,
    required String body,
    String type = 'schedule_update',
  });

  Future<void> updateLanguagePreference({
    required String uid,
    required String patientId,
    required String languageCode,
  });
}

/// Cloud Firestore implementation of [PatientDataRepository].
///
/// Uses single-field `patientId` queries with in-memory filtering/sorting so
/// no manual composite indexes are required during setup.
class FirestorePatientDataRepository implements PatientDataRepository {
  FirestorePatientDataRepository({FirebaseFirestore? firestore}) : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  @override
  Stream<List<MemoryAlbum>> watchApprovedAlbums(String patientId) {
    return _firestore
        .collection(FirestoreCollections.memoryAlbums)
        .where('patientId', isEqualTo: patientId)
        .snapshots()
        .map((snap) {
      final albums = snap.docs.map((d) => MemoryAlbum.fromMap(d.data(), id: d.id)).where((a) => a.isApproved).toList()
        ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      return albums;
    });
  }

  @override
  Stream<List<MemoryItem>> watchApprovedMemories(String patientId) {
    return _firestore
        .collection(FirestoreCollections.memories)
        .where('patientId', isEqualTo: patientId)
        .snapshots()
        .map((snap) {
      final items = snap.docs.map((d) => MemoryItem.fromMap(d.data(), id: d.id)).where((m) => m.isApproved).toList()
        ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      return items;
    });
  }

  @override
  Stream<List<FamiliarPerson>> watchFamiliarPeople(String patientId) {
    return _firestore
        .collection(FirestoreCollections.familiarPeople)
        .where('patientId', isEqualTo: patientId)
        .snapshots()
        .map((snap) {
      final people = snap.docs.map((d) => FamiliarPerson.fromMap(d.data(), id: d.id)).toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      return people;
    });
  }

  @override
  Stream<List<JournalEntry>> watchJournalEntries(String patientId) {
    return _firestore
        .collection(FirestoreCollections.journalEntries)
        .where('patientId', isEqualTo: patientId)
        .snapshots()
        .map((snap) {
      final entries = snap.docs.map((d) => JournalEntry.fromMap(d.data(), id: d.id)).toList()
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
      return entries;
    });
  }

  @override
  Future<void> addJournalEntry(JournalEntry entry) async {
    await _firestore.collection(FirestoreCollections.journalEntries).doc(entry.entryId).set(entry.toMap());
  }

  @override
  Future<void> updateJournalEntryText({
    required String entryId,
    required String textContent,
  }) async {
    await _firestore.collection(FirestoreCollections.journalEntries).doc(entryId).update({
      'textContent': textContent,
      'updatedAt': Timestamp.now(),
    });
  }

  @override
  Future<void> updateJournalMedia({required String entryId, required String field, required String url}) async {
    if (field != 'photoUrl' && field != 'voiceNoteUrl') throw ArgumentError.value(field, 'field');
    await _firestore
        .collection(FirestoreCollections.journalEntries)
        .doc(entryId)
        .update({field: url, 'updatedAt': Timestamp.now()});
  }

  @override
  Future<void> deleteJournalEntry(String entryId) async {
    await _firestore.collection(FirestoreCollections.journalEntries).doc(entryId).delete();
  }

  @override
  Stream<List<ScheduleActivity>> watchSchedules(String patientId) {
    return _firestore
        .collection(FirestoreCollections.schedules)
        .where('patientId', isEqualTo: patientId)
        .snapshots()
        .map((snap) {
      final items = snap.docs.map((d) => ScheduleActivity.fromMap(d.data(), id: d.id)).toList()
        ..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
      return items;
    });
  }

  @override
  Future<void> updateScheduleStatus({
    required String scheduleId,
    required String status,
    DateTime? completedAt,
    bool? assistanceRequested,
  }) async {
    final updates = <String, dynamic>{
      'status': status,
      'updatedAt': Timestamp.now(),
    };
    if (completedAt != null) {
      updates['completedAt'] = Timestamp.fromDate(completedAt);
    }
    if (assistanceRequested != null) {
      updates['assistanceRequested'] = assistanceRequested;
    }

    await _firestore.collection(FirestoreCollections.schedules).doc(scheduleId).update(updates);
  }

  @override
  Stream<List<ReminderItem>> watchReminders(String patientId) {
    return _firestore
        .collection(FirestoreCollections.reminders)
        .where('patientId', isEqualTo: patientId)
        .snapshots()
        .map((snap) {
      final items = snap.docs.map((d) => ReminderItem.fromMap(d.data(), id: d.id)).toList()
        ..sort((a, b) => a.triggerAt.compareTo(b.triggerAt));
      return items;
    });
  }

  @override
  Future<void> updateReminderStatus({
    required String reminderId,
    required String status,
    DateTime? postponedUntil,
  }) async {
    final updates = <String, dynamic>{
      'status': status,
      'updatedAt': Timestamp.now(),
    };
    if (postponedUntil != null) {
      updates['postponedUntil'] = Timestamp.fromDate(postponedUntil);
    }

    await _firestore.collection(FirestoreCollections.reminders).doc(reminderId).update(updates);
  }

  @override
  Future<void> sendAssistanceNotification({
    required String recipientUid,
    required String patientId,
    required String title,
    required String body,
    String type = 'schedule_update',
  }) async {
    final docRef = _firestore.collection(FirestoreCollections.notifications).doc();
    final notification = AppNotification(
      notificationId: docRef.id,
      recipientUid: recipientUid,
      patientId: patientId,
      type: type,
      title: title,
      body: body,
      createdAt: DateTime.now(),
    );
    await docRef.set(notification.toMap());
  }

  @override
  Future<void> updateLanguagePreference({
    required String uid,
    required String patientId,
    required String languageCode,
  }) async {
    final now = Timestamp.now();
    final batch = _firestore.batch();
    batch.update(
      _firestore.collection(FirestoreCollections.users).doc(uid),
      {'preferredLanguage': languageCode, 'updatedAt': now},
    );
    if (patientId.isNotEmpty) {
      batch.update(
        _firestore.collection(FirestoreCollections.patients).doc(patientId),
        {'preferredLanguage': languageCode, 'updatedAt': now},
      );
    }
    await batch.commit();
  }
}
