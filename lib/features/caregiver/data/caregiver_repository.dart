import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dementia_care/core/constants/firestore_collections.dart';
import 'package:dementia_care/shared/models/models.dart';

/// Everything the caregiver hub reads and writes for linked patients.
///
/// Queries filter on `patientId` (or `caregiverUids` / `recipientUid`) only and
/// sort in memory, so no composite Firestore indexes are required.
abstract class CaregiverRepository {
  /// A new document id for [collection] (used for idempotent creates).
  String newId(String collection);

  // Patients
  Stream<List<PatientProfile>> watchPatients(String caregiverUid);
  Future<void> updatePatient(String patientId, Map<String, Object?> fields);

  // Memory Lane
  Stream<List<MemoryAlbum>> watchAlbums(String patientId);
  Future<void> saveAlbum(MemoryAlbum album);

  /// Deletes the album and every memory inside it.
  Future<void> deleteAlbum({required String patientId, required String albumId});
  Stream<List<MemoryItem>> watchMemories(String patientId);
  Future<void> saveMemory(MemoryItem memory);
  Future<void> setMemoryApproved(String memoryId, bool approved);
  Future<void> deleteMemory(String memoryId);

  // My People
  Stream<List<FamiliarPerson>> watchPeople(String patientId);
  Future<void> savePerson(FamiliarPerson person);
  Future<void> deletePerson(String personId);

  // Schedule & reminders
  Stream<List<ScheduleActivity>> watchSchedules(String patientId);
  Future<void> saveSchedules(List<ScheduleActivity> activities);
  Future<void> markScheduleCompleted(String scheduleId, DateTime at);
  Future<void> deleteSchedule(String scheduleId);
  Stream<List<ReminderItem>> watchReminders(String patientId);
  Future<void> saveReminders(List<ReminderItem> reminders);
  Future<void> deleteReminder(String reminderId);

  // Activities
  Stream<List<GameSession>> watchGameSessions(String patientId);
  Stream<List<AiRecommendation>> watchRecommendations(String patientId);
  Stream<List<CaregiverFeedback>> watchFeedback(String patientId);
  Future<void> saveFeedback(CaregiverFeedback feedback);

  // Alerts
  Stream<List<AppNotification>> watchNotifications(String recipientUid);
  Future<void> markNotificationRead(String notificationId);
}

class FirestoreCaregiverRepository implements CaregiverRepository {
  FirestoreCaregiverRepository({FirebaseFirestore? firestore}) : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _col(String name) => _db.collection(name);

  Stream<List<T>> _byPatient<T>(
    String collection,
    String patientId,
    T Function(Map<String, dynamic>, String) parse,
    int Function(T, T) compare,
  ) {
    return _col(collection)
        .where('patientId', isEqualTo: patientId)
        .snapshots()
        .map((snap) => snap.docs.map((d) => parse(d.data(), d.id)).toList()..sort(compare));
  }

  Future<void> _writeAll(String collection, Iterable<(String, Map<String, dynamic>)> docs) {
    final batch = _db.batch();
    for (final (id, data) in docs) {
      batch.set(_col(collection).doc(id), data);
    }
    return batch.commit();
  }

  @override
  String newId(String collection) => _col(collection).doc().id;

  // ----------------------------------------------------------- patients

  @override
  Stream<List<PatientProfile>> watchPatients(String caregiverUid) {
    return _col(FirestoreCollections.patients).where('caregiverUids', arrayContains: caregiverUid).snapshots().map(
        (snap) => snap.docs.map((d) => PatientProfile.fromMap(d.data(), id: d.id)).toList()
          ..sort((a, b) => a.preferredName.toLowerCase().compareTo(b.preferredName.toLowerCase())));
  }

  @override
  Future<void> updatePatient(String patientId, Map<String, Object?> fields) {
    return _col(FirestoreCollections.patients).doc(patientId).update({...fields, 'updatedAt': Timestamp.now()});
  }

  // ------------------------------------------------------------ memories

  @override
  Stream<List<MemoryAlbum>> watchAlbums(String patientId) => _byPatient(
        FirestoreCollections.memoryAlbums,
        patientId,
        (m, id) => MemoryAlbum.fromMap(m, id: id),
        (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
      );

  @override
  Future<void> saveAlbum(MemoryAlbum album) =>
      _col(FirestoreCollections.memoryAlbums).doc(album.albumId).set(album.toMap());

  @override
  Future<void> deleteAlbum({required String patientId, required String albumId}) async {
    final memories = await _col(FirestoreCollections.memories).where('patientId', isEqualTo: patientId).get();
    final batch = _db.batch();
    for (final doc in memories.docs.where((d) => d.data()['albumId'] == albumId)) {
      batch.delete(doc.reference);
    }
    batch.delete(_col(FirestoreCollections.memoryAlbums).doc(albumId));
    await batch.commit();
  }

  @override
  Stream<List<MemoryItem>> watchMemories(String patientId) => _byPatient(
        FirestoreCollections.memories,
        patientId,
        (m, id) => MemoryItem.fromMap(m, id: id),
        (a, b) => b.updatedAt.compareTo(a.updatedAt),
      );

  @override
  Future<void> saveMemory(MemoryItem memory) =>
      _col(FirestoreCollections.memories).doc(memory.memoryId).set(memory.toMap());

  @override
  Future<void> setMemoryApproved(String memoryId, bool approved) =>
      _col(FirestoreCollections.memories).doc(memoryId).update({'isApproved': approved, 'updatedAt': Timestamp.now()});

  @override
  Future<void> deleteMemory(String memoryId) => _col(FirestoreCollections.memories).doc(memoryId).delete();

  // -------------------------------------------------------------- people

  @override
  Stream<List<FamiliarPerson>> watchPeople(String patientId) => _byPatient(
        FirestoreCollections.familiarPeople,
        patientId,
        (m, id) => FamiliarPerson.fromMap(m, id: id),
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );

  @override
  Future<void> savePerson(FamiliarPerson person) =>
      _col(FirestoreCollections.familiarPeople).doc(person.personId).set(person.toMap());

  @override
  Future<void> deletePerson(String personId) => _col(FirestoreCollections.familiarPeople).doc(personId).delete();

  // ------------------------------------------------------------ schedule

  @override
  Stream<List<ScheduleActivity>> watchSchedules(String patientId) => _byPatient(
        FirestoreCollections.schedules,
        patientId,
        (m, id) => ScheduleActivity.fromMap(m, id: id),
        (a, b) => a.scheduledAt.compareTo(b.scheduledAt),
      );

  @override
  Future<void> saveSchedules(List<ScheduleActivity> activities) =>
      _writeAll(FirestoreCollections.schedules, activities.map((a) => (a.scheduleId, a.toMap())));

  @override
  Future<void> markScheduleCompleted(String scheduleId, DateTime at) =>
      _col(FirestoreCollections.schedules).doc(scheduleId).update({
        'status': 'completed',
        'completedAt': Timestamp.fromDate(at),
        'updatedAt': Timestamp.now(),
      });

  @override
  Future<void> deleteSchedule(String scheduleId) => _col(FirestoreCollections.schedules).doc(scheduleId).delete();

  @override
  Stream<List<ReminderItem>> watchReminders(String patientId) => _byPatient(
        FirestoreCollections.reminders,
        patientId,
        (m, id) => ReminderItem.fromMap(m, id: id),
        (a, b) => a.triggerAt.compareTo(b.triggerAt),
      );

  @override
  Future<void> saveReminders(List<ReminderItem> reminders) =>
      _writeAll(FirestoreCollections.reminders, reminders.map((r) => (r.reminderId, r.toMap())));

  @override
  Future<void> deleteReminder(String reminderId) => _col(FirestoreCollections.reminders).doc(reminderId).delete();

  // ---------------------------------------------------------- activities

  @override
  Stream<List<GameSession>> watchGameSessions(String patientId) => _byPatient(
        FirestoreCollections.gameSessions,
        patientId,
        (m, id) => GameSession.fromMap(m, id: id),
        (a, b) => b.completedAt.compareTo(a.completedAt),
      );

  @override
  Stream<List<AiRecommendation>> watchRecommendations(String patientId) => _byPatient(
        FirestoreCollections.aiRecommendations,
        patientId,
        (m, id) => AiRecommendation.fromMap(m, id: id),
        (a, b) => b.createdAt.compareTo(a.createdAt),
      );

  @override
  Stream<List<CaregiverFeedback>> watchFeedback(String patientId) => _byPatient(
        FirestoreCollections.caregiverFeedback,
        patientId,
        (m, id) => CaregiverFeedback.fromMap(m, id: id),
        (a, b) => b.createdAt.compareTo(a.createdAt),
      );

  @override
  Future<void> saveFeedback(CaregiverFeedback feedback) =>
      _col(FirestoreCollections.caregiverFeedback).doc(feedback.feedbackId).set(feedback.toMap());

  // -------------------------------------------------------------- alerts

  @override
  Stream<List<AppNotification>> watchNotifications(String recipientUid) {
    return _col(FirestoreCollections.notifications).where('recipientUid', isEqualTo: recipientUid).snapshots().map(
        (snap) => snap.docs.map((d) => AppNotification.fromMap(d.data(), id: d.id)).toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt)));
  }

  @override
  Future<void> markNotificationRead(String notificationId) =>
      _col(FirestoreCollections.notifications).doc(notificationId).update({'isRead': true});
}
