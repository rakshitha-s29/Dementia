import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dementia_care/core/constants/firestore_collections.dart';
import 'package:dementia_care/shared/models/models.dart';

/// Safe-zone settings, the patient phone's latest status, and boundary events.
abstract class SafeZoneRepository {
  Stream<SafeZoneConfig?> watchZone(String patientId);
  Future<SafeZoneConfig?> getZone(String patientId);
  Future<void> saveZone(SafeZoneConfig zone);

  Stream<PatientLocationStatus?> watchStatus(String patientId);
  Future<PatientLocationStatus?> getStatus(String patientId);
  Future<void> saveStatus(PatientLocationStatus status);

  Stream<List<LocationEvent>> watchEvents(String patientId);
  Future<void> addEvent(LocationEvent event);
  Future<void> sendNotification(AppNotification notification);

  /// Trail points recorded at or after [since], oldest first.
  Stream<List<TrailPoint>> watchTrail(String patientId, DateTime since);
  Future<void> addTrailPoint(TrailPoint point);

  String newId(String collection);
}

class FirestoreSafeZoneRepository implements SafeZoneRepository {
  FirestoreSafeZoneRepository({FirebaseFirestore? firestore}) : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _zone(String id) => _db.collection(FirestoreCollections.safeZone).doc(id);
  DocumentReference<Map<String, dynamic>> _status(String id) =>
      _db.collection(FirestoreCollections.patientLocations).doc(id);

  @override
  Stream<SafeZoneConfig?> watchZone(String patientId) =>
      _zone(patientId).snapshots().map((d) => d.exists ? SafeZoneConfig.fromMap(d.data()!, id: d.id) : null);

  @override
  Future<SafeZoneConfig?> getZone(String patientId) async {
    final d = await _zone(patientId).get();
    return d.exists ? SafeZoneConfig.fromMap(d.data()!, id: d.id) : null;
  }

  @override
  Future<void> saveZone(SafeZoneConfig zone) => _zone(zone.patientId).set(zone.toMap());

  @override
  Stream<PatientLocationStatus?> watchStatus(String patientId) => _status(patientId)
      .snapshots()
      .map((d) => d.exists ? PatientLocationStatus.fromMap(d.data()!, id: d.id) : null);

  @override
  Future<PatientLocationStatus?> getStatus(String patientId) async {
    final d = await _status(patientId).get();
    return d.exists ? PatientLocationStatus.fromMap(d.data()!, id: d.id) : null;
  }

  @override
  Future<void> saveStatus(PatientLocationStatus status) => _status(status.patientId).set(status.toMap());

  @override
  Stream<List<LocationEvent>> watchEvents(String patientId) => _db
      .collection(FirestoreCollections.locationEvents)
      .where('patientId', isEqualTo: patientId)
      .snapshots()
      .map((s) => s.docs.map((d) => LocationEvent.fromMap(d.data(), id: d.id)).toList()
        ..sort((a, b) => b.recordedAt.compareTo(a.recordedAt)));

  @override
  Future<void> addEvent(LocationEvent event) =>
      _db.collection(FirestoreCollections.locationEvents).doc(event.eventId).set(event.toMap());

  @override
  Future<void> sendNotification(AppNotification notification) =>
      _db.collection(FirestoreCollections.notifications).doc(notification.notificationId).set(notification.toMap());

  @override
  Stream<List<TrailPoint>> watchTrail(String patientId, DateTime since) => _db
      .collection(FirestoreCollections.locationTrail)
      .where('patientId', isEqualTo: patientId)
      .where('recordedAt', isGreaterThanOrEqualTo: Timestamp.fromDate(since))
      .orderBy('recordedAt', descending: true)
      .limit(300)
      .snapshots()
      .map((s) => s.docs.map((d) => TrailPoint.fromMap(d.data(), id: d.id)).toList().reversed.toList());

  @override
  Future<void> addTrailPoint(TrailPoint point) =>
      _db.collection(FirestoreCollections.locationTrail).doc(point.pointId).set(point.toMap());

  @override
  String newId(String collection) => _db.collection(collection).doc().id;
}
