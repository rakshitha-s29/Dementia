import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dementia_care/core/constants/firestore_collections.dart';
import 'package:dementia_care/shared/models/models.dart';

/// Repository contract for user accounts, patient profiles, and role links.
abstract class UserRepository {
  Future<AppUser?> getUser(String uid);
  Future<void> saveUser(AppUser user);
  Future<void> saveDoctorProfile(DoctorProfile doctor);

  Future<PatientProfile?> getPatientById(String patientId);
  Future<PatientProfile?> getPatientByUid(String patientUid);
  Stream<List<PatientProfile>> watchPatientsForCaregiver(String caregiverUid);
  Stream<List<PatientProfile>> watchPatientsForHealthcare(String healthcareUid);

  /// Writes the patient profile and the caregiver link, as the caregiver.
  ///
  /// The patient's own `users/{uid}` document must be written separately while
  /// signed in as the patient: `firestore.rules` only lets a user create their
  /// own user document.
  Future<void> createPatientWithCaregiverLink({
    required PatientProfile patientProfile,
    required CaregiverLink caregiverLink,
  });

  Future<void> linkExistingPatientToCaregiver({
    required String patientId,
    required String caregiverUid,
    required String relationship,
  });

  Future<void> assignHealthcareProfessional({
    required String patientId,
    required String healthcareUid,
    required String assignedByCaregiverUid,
    String? clinicName,
  });
}

/// Cloud Firestore implementation of [UserRepository].
class FirestoreUserRepository implements UserRepository {
  FirestoreUserRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  @override
  Future<AppUser?> getUser(String uid) async {
    final doc =
        await _firestore.collection(FirestoreCollections.users).doc(uid).get();
    final data = doc.data();
    if (!doc.exists || data == null) return null;
    return AppUser.fromMap(data, id: doc.id);
  }

  @override
  Future<void> saveUser(AppUser user) async {
    await _firestore
        .collection(FirestoreCollections.users)
        .doc(user.uid)
        .set(user.toMap(), SetOptions(merge: true));
  }

  @override
  Future<void> saveDoctorProfile(DoctorProfile doctor) async {
    await _firestore
        .collection(FirestoreCollections.doctors)
        .doc(doctor.doctorUid)
        .set(doctor.toMap(), SetOptions(merge: true));
  }

  @override
  Future<PatientProfile?> getPatientById(String patientId) async {
    final doc = await _firestore
        .collection(FirestoreCollections.patients)
        .doc(patientId)
        .get();
    final data = doc.data();
    if (!doc.exists || data == null) return null;
    return PatientProfile.fromMap(data, id: doc.id);
  }

  @override
  Future<PatientProfile?> getPatientByUid(String patientUid) async {
    final snapshot = await _firestore
        .collection(FirestoreCollections.patients)
        .where('patientUid', isEqualTo: patientUid)
        .limit(1)
        .get();
    if (snapshot.docs.isEmpty) return null;
    final doc = snapshot.docs.first;
    return PatientProfile.fromMap(doc.data(), id: doc.id);
  }

  @override
  Stream<List<PatientProfile>> watchPatientsForCaregiver(String caregiverUid) {
    return _firestore
        .collection(FirestoreCollections.patients)
        .where('caregiverUids', arrayContains: caregiverUid)
        .snapshots()
        .map((snap) => snap.docs
            .map((doc) => PatientProfile.fromMap(doc.data(), id: doc.id))
            .toList());
  }

  @override
  Stream<List<PatientProfile>> watchPatientsForHealthcare(
      String healthcareUid) {
    return _firestore
        .collection(FirestoreCollections.patients)
        .where('assignedHealthcareUids', arrayContains: healthcareUid)
        .snapshots()
        .map((snap) => snap.docs
            .map((doc) => PatientProfile.fromMap(doc.data(), id: doc.id))
            .toList());
  }

  @override
  Future<void> createPatientWithCaregiverLink({
    required PatientProfile patientProfile,
    required CaregiverLink caregiverLink,
  }) async {
    final batch = _firestore.batch();

    final patientRef = _firestore
        .collection(FirestoreCollections.patients)
        .doc(patientProfile.patientId);
    final linkRef = _firestore
        .collection(FirestoreCollections.caregiverLinks)
        .doc(caregiverLink.linkId);

    batch.set(patientRef, patientProfile.toMap());
    batch.set(linkRef, caregiverLink.toMap());

    await batch.commit();
  }

  @override
  Future<void> linkExistingPatientToCaregiver({
    required String patientId,
    required String caregiverUid,
    required String relationship,
  }) async {
    final patient = await getPatientById(patientId);
    if (patient == null) {
      throw StateError('Patient profile "$patientId" was not found.');
    }

    final batch = _firestore.batch();
    final patientRef =
        _firestore.collection(FirestoreCollections.patients).doc(patientId);
    batch.update(patientRef, {
      'caregiverUids': FieldValue.arrayUnion([caregiverUid]),
      'updatedAt': Timestamp.now(),
    });

    final linkId = '${caregiverUid}_$patientId';
    final link = CaregiverLink(
      linkId: linkId,
      caregiverUid: caregiverUid,
      patientId: patientId,
      patientUid: patient.patientUid,
      relationship: relationship,
      isPrimary: false,
      createdAt: DateTime.now(),
    );
    batch.set(
      _firestore.collection(FirestoreCollections.caregiverLinks).doc(linkId),
      link.toMap(),
      SetOptions(merge: true),
    );

    await batch.commit();
  }

  @override
  Future<void> assignHealthcareProfessional({
    required String patientId,
    required String healthcareUid,
    required String assignedByCaregiverUid,
    String? clinicName,
  }) async {
    final patient = await getPatientById(patientId);
    if (patient == null) {
      throw StateError('Patient profile "$patientId" was not found.');
    }

    final batch = _firestore.batch();
    final patientRef =
        _firestore.collection(FirestoreCollections.patients).doc(patientId);
    batch.update(patientRef, {
      'assignedHealthcareUids': FieldValue.arrayUnion([healthcareUid]),
      'updatedAt': Timestamp.now(),
    });

    final assignmentId = '${healthcareUid}_$patientId';
    final assignment = HealthcareAssignment(
      assignmentId: assignmentId,
      healthcareUid: healthcareUid,
      patientId: patientId,
      patientUid: patient.patientUid,
      assignedByCaregiverUid: assignedByCaregiverUid,
      clinicName: clinicName,
      createdAt: DateTime.now(),
    );
    batch.set(
      _firestore
          .collection(FirestoreCollections.healthcareAssignments)
          .doc(assignmentId),
      assignment.toMap(),
      SetOptions(merge: true),
    );

    await batch.commit();
  }
}
