import 'dart:async';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:dementia_care/core/constants/firestore_collections.dart';
import 'package:dementia_care/shared/models/models.dart';

/// Reports may be at most this size (matches storage.rules).
const int maxReportBytes = 25 * 1024 * 1024;

/// Reminder ids for appointment reminders. firestore.rules lets assigned
/// healthcare professionals manage only reminders with this prefix.
String appointmentReminderId(String appointmentId) => 'appt_$appointmentId';

/// Healthcare data shared by the healthcare portal and the caregiver hub:
/// doctors, clinical records, medical reports, and appointments.
///
/// Every query filters on a single field that firestore.rules can check
/// (`patientId`, `assignedHealthcareUids`, or a document id), and results are
/// sorted in memory, so no composite indexes are needed.
abstract class HealthcareRepository {
  String newId(String collection);

  // Doctors
  Stream<DoctorProfile?> watchDoctor(String doctorUid);
  Future<void> saveDoctor(DoctorProfile doctor);
  Future<DoctorProfile?> findDoctorByEmail(String email);
  Future<List<DoctorProfile>> getDoctors(List<String> doctorUids);

  // Patients & clinical records
  Stream<List<PatientProfile>> watchAssignedPatients(String healthcareUid);
  Stream<PatientProfile?> watchPatient(String patientId);
  Future<void> updateClinicalRecord(
    String patientId, {
    required String? diagnosisNote,
    required String severityCategory,
    required String maxAllowedDifficulty,
    required ClinicalInfo clinicalInfo,
  });
  Future<void> assignDoctor({required String patientId, required String doctorUid, required String caregiverUid});
  Future<void> unassignDoctor({required String patientId, required String doctorUid});

  // Medical reports
  Stream<List<MedicalReport>> watchReports(String patientId);
  Future<void> uploadReport({
    required String patientId,
    required String uploadedByUid,
    required String title,
    required DateTime reportDate,
    required Uint8List bytes,
    required String fileName,
    required String fileType, // pdf | image
    required String contentType,
    String? notes,
  });
  Future<void> deleteReport(MedicalReport report);

  // Appointments
  Stream<List<AppointmentRecord>> watchAppointments(String patientId);

  /// Saves an appointment, and in the same batch writes or removes its
  /// patient reminder and (optionally) notifies the caregiver.
  Future<void> saveAppointment(
    AppointmentRecord appointment, {
    ReminderItem? reminder,
    bool removeReminder = false,
    AppNotification? notification,
  });
}

class FirestoreHealthcareRepository implements HealthcareRepository {
  FirestoreHealthcareRepository({FirebaseFirestore? firestore, FirebaseStorage? storage})
      : _db = firestore ?? FirebaseFirestore.instance,
        _storage = storage ?? FirebaseStorage.instance;

  final FirebaseFirestore _db;
  final FirebaseStorage _storage;

  CollectionReference<Map<String, dynamic>> _col(String name) => _db.collection(name);

  @override
  String newId(String collection) => _col(collection).doc().id;

  // ------------------------------------------------------------- doctors

  @override
  Stream<DoctorProfile?> watchDoctor(String doctorUid) => _col(FirestoreCollections.doctors)
      .doc(doctorUid)
      .snapshots()
      .map((d) => d.exists ? DoctorProfile.fromMap(d.data()!, id: d.id) : null);

  @override
  Future<void> saveDoctor(DoctorProfile doctor) =>
      _col(FirestoreCollections.doctors).doc(doctor.doctorUid).set(doctor.toMap(), SetOptions(merge: true));

  @override
  Future<DoctorProfile?> findDoctorByEmail(String email) async {
    final snap =
        await _col(FirestoreCollections.doctors).where('email', isEqualTo: email.trim().toLowerCase()).limit(1).get();
    if (snap.docs.isNotEmpty) return DoctorProfile.fromMap(snap.docs.first.data(), id: snap.docs.first.id);
    // Older profiles may have saved the email with capitals.
    final exact = await _col(FirestoreCollections.doctors).where('email', isEqualTo: email.trim()).limit(1).get();
    return exact.docs.isEmpty ? null : DoctorProfile.fromMap(exact.docs.first.data(), id: exact.docs.first.id);
  }

  @override
  Future<List<DoctorProfile>> getDoctors(List<String> doctorUids) async {
    final docs = await Future.wait(doctorUids.map((uid) => _col(FirestoreCollections.doctors).doc(uid).get()));
    return [
      for (final d in docs)
        if (d.exists) DoctorProfile.fromMap(d.data()!, id: d.id),
    ];
  }

  // ------------------------------------------------------------ patients

  @override
  Stream<List<PatientProfile>> watchAssignedPatients(String healthcareUid) => _col(FirestoreCollections.patients)
      .where('assignedHealthcareUids', arrayContains: healthcareUid)
      .snapshots()
      .map((snap) => snap.docs.map((d) => PatientProfile.fromMap(d.data(), id: d.id)).toList()
        ..sort((a, b) => a.fullName.toLowerCase().compareTo(b.fullName.toLowerCase())));

  @override
  Stream<PatientProfile?> watchPatient(String patientId) => _col(FirestoreCollections.patients)
      .doc(patientId)
      .snapshots()
      .map((d) => d.exists ? PatientProfile.fromMap(d.data()!, id: d.id) : null);

  @override
  Future<void> updateClinicalRecord(
    String patientId, {
    required String? diagnosisNote,
    required String severityCategory,
    required String maxAllowedDifficulty,
    required ClinicalInfo clinicalInfo,
  }) {
    // Only clinician-owned fields: firestore.rules rejects anything else
    // coming from a healthcare professional.
    return _col(FirestoreCollections.patients).doc(patientId).update({
      'clinicianDiagnosisNote': diagnosisNote,
      'clinicianSeverityCategory': severityCategory,
      'maxAllowedDifficulty': maxAllowedDifficulty,
      'clinicalInfo': clinicalInfo.toMap(),
      'updatedAt': Timestamp.now(),
    });
  }

  @override
  Future<void> assignDoctor(
      {required String patientId, required String doctorUid, required String caregiverUid}) async {
    final patientDoc = await _col(FirestoreCollections.patients).doc(patientId).get();
    final patientUid = patientDoc.data()?['patientUid'] as String? ?? '';
    final assignment = HealthcareAssignment(
      assignmentId: '${doctorUid}_$patientId',
      healthcareUid: doctorUid,
      patientId: patientId,
      patientUid: patientUid,
      assignedByCaregiverUid: caregiverUid,
      createdAt: DateTime.now(),
    );
    final batch = _db.batch()
      ..update(_col(FirestoreCollections.patients).doc(patientId), {
        'assignedHealthcareUids': FieldValue.arrayUnion([doctorUid]),
        'updatedAt': Timestamp.now(),
      })
      ..set(_col(FirestoreCollections.healthcareAssignments).doc(assignment.assignmentId), assignment.toMap());
    await batch.commit();
  }

  @override
  Future<void> unassignDoctor({required String patientId, required String doctorUid}) async {
    final batch = _db.batch()
      ..update(_col(FirestoreCollections.patients).doc(patientId), {
        'assignedHealthcareUids': FieldValue.arrayRemove([doctorUid]),
        'updatedAt': Timestamp.now(),
      })
      ..delete(_col(FirestoreCollections.healthcareAssignments).doc('${doctorUid}_$patientId'));
    await batch.commit();
  }

  // ------------------------------------------------------------- reports

  @override
  Stream<List<MedicalReport>> watchReports(String patientId) => _col(FirestoreCollections.medicalReports)
      .where('patientId', isEqualTo: patientId)
      .snapshots()
      .map((snap) => snap.docs.map((d) => MedicalReport.fromMap(d.data(), id: d.id)).toList()
        ..sort((a, b) => b.reportDate.compareTo(a.reportDate)));

  @override
  Future<void> uploadReport({
    required String patientId,
    required String uploadedByUid,
    required String title,
    required DateTime reportDate,
    required Uint8List bytes,
    required String fileName,
    required String fileType,
    required String contentType,
    String? notes,
  }) async {
    if (bytes.length > maxReportBytes) {
      throw StateError('Reports must be smaller than 25 MB.');
    }
    final reportId = newId(FirestoreCollections.medicalReports);
    final safeName = fileName.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final storagePath = 'patients/$patientId/reports/${reportId}_$safeName';
    final ref = _storage.ref(storagePath);
    await ref.putData(bytes, SettableMetadata(contentType: contentType)).timeout(const Duration(minutes: 2));
    final url = await ref.getDownloadURL();
    final now = DateTime.now();
    await _col(FirestoreCollections.medicalReports).doc(reportId).set(MedicalReport(
          reportId: reportId,
          patientId: patientId,
          uploadedByUid: uploadedByUid,
          title: title,
          fileUrl: url,
          fileType: fileType,
          reportDate: reportDate,
          notes: notes,
          createdAt: now,
          storagePath: storagePath,
        ).toMap());
  }

  @override
  Future<void> deleteReport(MedicalReport report) async {
    await _col(FirestoreCollections.medicalReports).doc(report.reportId).delete();
    final path = report.storagePath;
    if (path != null && path.isNotEmpty) {
      try {
        await _storage.ref(path).delete();
      } on FirebaseException catch (e) {
        // The record is gone; a missing file is not worth failing over.
        if (e.code != 'object-not-found') rethrow;
      }
    }
  }

  // -------------------------------------------------------- appointments

  @override
  Stream<List<AppointmentRecord>> watchAppointments(String patientId) => _col(FirestoreCollections.appointments)
      .where('patientId', isEqualTo: patientId)
      .snapshots()
      .map((snap) => snap.docs.map((d) => AppointmentRecord.fromMap(d.data(), id: d.id)).toList()
        ..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt)));

  @override
  Future<void> saveAppointment(
    AppointmentRecord appointment, {
    ReminderItem? reminder,
    bool removeReminder = false,
    AppNotification? notification,
  }) {
    final batch = _db.batch()
      ..set(_col(FirestoreCollections.appointments).doc(appointment.appointmentId), appointment.toMap());
    final reminderRef = _col(FirestoreCollections.reminders).doc(appointmentReminderId(appointment.appointmentId));
    if (reminder != null) {
      batch.set(reminderRef, reminder.toMap());
    } else if (removeReminder) {
      batch.delete(reminderRef);
    }
    if (notification != null) {
      batch.set(_col(FirestoreCollections.notifications).doc(notification.notificationId), notification.toMap());
    }
    return batch.commit();
  }
}

/// Merges per-patient list streams into one list (sorted by [compare]).
/// Used where firestore.rules require one query per patient.
Stream<List<T>> mergeListStreams<T>(List<Stream<List<T>>> streams, int Function(T, T) compare) {
  if (streams.isEmpty) return Stream.value(<T>[]);
  late StreamController<List<T>> controller;
  final latest = List<List<T>?>.filled(streams.length, null);
  final subs = <StreamSubscription<List<T>>>[];
  void emit() {
    if (latest.every((l) => l != null)) {
      controller.add([for (final l in latest) ...l!]..sort(compare));
    }
  }

  controller = StreamController<List<T>>(
    onListen: () {
      for (var i = 0; i < streams.length; i++) {
        subs.add(streams[i].listen((value) {
          latest[i] = value;
          emit();
        }, onError: controller.addError));
      }
    },
    onCancel: () async {
      for (final s in subs) {
        await s.cancel();
      }
    },
  );
  return controller.stream;
}
