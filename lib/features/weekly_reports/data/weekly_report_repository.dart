import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dementia_care/core/constants/firestore_collections.dart';
import 'package:dementia_care/features/weekly_reports/domain/weekly_report.dart';

/// Caregivers' weekly reports in Firestore.
abstract class WeeklyReportRepository {
  /// Newest week first. With [sharedOnly], only reports shared with the
  /// doctor (the only ones a doctor may read).
  Stream<List<WeeklyReport>> watchReports(String patientId, {bool sharedOnly = false});

  /// Creates or updates the caregiver's part of a report.
  Future<void> save(WeeklyReport report);

  Future<void> delete(String reportId);

  /// The doctor's reply.
  Future<void> saveDoctorComment({
    required String reportId,
    required String comment,
    required String doctorUid,
    required String doctorName,
  });
}

class FirestoreWeeklyReportRepository implements WeeklyReportRepository {
  FirestoreWeeklyReportRepository({FirebaseFirestore? firestore}) : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _col => _db.collection(FirestoreCollections.weeklyReports);

  @override
  Stream<List<WeeklyReport>> watchReports(String patientId, {bool sharedOnly = false}) {
    Query<Map<String, dynamic>> q = _col.where('patientId', isEqualTo: patientId);
    if (sharedOnly) q = q.where('sharedWithDoctor', isEqualTo: true);
    return q
        .orderBy('weekStart', descending: true)
        .limit(52)
        .snapshots()
        .map((s) => s.docs.map((d) => WeeklyReport.fromMap(d.data())).toList());
  }

  @override
  Future<void> save(WeeklyReport report) => _col.doc(report.id).set(report.toCaregiverMap(), SetOptions(merge: true));

  @override
  Future<void> delete(String reportId) => _col.doc(reportId).delete();

  @override
  Future<void> saveDoctorComment({
    required String reportId,
    required String comment,
    required String doctorUid,
    required String doctorName,
  }) =>
      _col.doc(reportId).update({
        'doctorComment': comment,
        'reviewedAt': FieldValue.serverTimestamp(),
        'reviewedByUid': doctorUid,
        'reviewedByName': doctorName,
      });
}
