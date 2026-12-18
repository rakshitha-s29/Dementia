import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dementia_care/core/constants/firestore_collections.dart';
import 'package:dementia_care/shared/models/models.dart';

/// Live patient profile plus the fields a patient may edit about themselves
/// (gender and "About me"); caregivers may edit these too.
abstract class ProfileRepository {
  Stream<PatientProfile?> watchPatient(String patientId);

  Future<void> saveAboutMe(String patientId, {String? gender, required Map<String, String> aboutMe});
}

class FirestoreProfileRepository implements ProfileRepository {
  FirestoreProfileRepository({FirebaseFirestore? firestore}) : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _doc(String id) => _db.collection(FirestoreCollections.patients).doc(id);

  @override
  Stream<PatientProfile?> watchPatient(String patientId) =>
      _doc(patientId).snapshots().map((d) => d.exists ? PatientProfile.fromMap(d.data()!, id: d.id) : null);

  @override
  Future<void> saveAboutMe(String patientId, {String? gender, required Map<String, String> aboutMe}) =>
      _doc(patientId).update({'gender': gender, 'aboutMe': aboutMe, 'updatedAt': Timestamp.now()});
}
