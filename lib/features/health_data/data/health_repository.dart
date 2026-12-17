import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dementia_care/core/constants/firestore_collections.dart';
import 'package:dementia_care/features/health_data/domain/daily_health.dart';

/// Daily sleep and activity summaries in Firestore.
abstract class HealthRepository {
  /// Days on or after [since], oldest first.
  Stream<List<DailyHealth>> watchDays(String patientId, DateTime since);

  Future<void> saveDays(List<DailyHealth> days);
}

class FirestoreHealthRepository implements HealthRepository {
  FirestoreHealthRepository({FirebaseFirestore? firestore}) : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _col => _db.collection(FirestoreCollections.healthDaily);

  @override
  Stream<List<DailyHealth>> watchDays(String patientId, DateTime since) => _col
      .where('patientId', isEqualTo: patientId)
      .where('date', isGreaterThanOrEqualTo: dayKey(since))
      .orderBy('date', descending: true)
      .limit(60)
      .snapshots()
      .map((s) => s.docs.map((d) => DailyHealth.fromMap(d.data())).toList().reversed.toList());

  @override
  Future<void> saveDays(List<DailyHealth> days) async {
    final batch = _db.batch();
    for (final d in days) {
      batch.set(_col.doc(d.docId), d.toMap());
    }
    await batch.commit();
  }
}
