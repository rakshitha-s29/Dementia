import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:dementia_care/core/constants/firestore_collections.dart';

/// A patient's sign-in details, kept so a caregiver can look them up later.
class PatientLogin {
  const PatientLogin({
    required this.patientId,
    required this.email,
    required this.passcode,
    required this.updatedAt,
  });

  final String patientId;
  final String email;
  final String passcode;
  final DateTime updatedAt;

  factory PatientLogin.fromMap(String patientId, Map<String, dynamic> map) {
    final at = map['updatedAt'];
    return PatientLogin(
      patientId: patientId,
      email: map['email'] as String? ?? '',
      passcode: map['passcode'] as String? ?? '',
      updatedAt: at is Timestamp ? at.toDate() : DateTime.fromMillisecondsSinceEpoch(0),
    );
  }

  Map<String, Object?> toMap(String updatedByUid) => {
        'patientId': patientId,
        'email': email,
        'passcode': passcode,
        'updatedAt': Timestamp.fromDate(updatedAt),
        'updatedByUid': updatedByUid,
      };
}

class PatientLoginFailure implements Exception {
  const PatientLoginFailure(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Reads, saves and resets patient sign-in details. Only the patient's linked
/// caregivers can read them (see patientLogins in firestore.rules).
abstract class PatientLoginService {
  Stream<PatientLogin?> watch(String patientId);
  Future<void> save(PatientLogin login, {required String caregiverUid});

  /// Gives the patient a new passcode ([passcode], or a memorable one made by
  /// the server) and returns the details now in force.
  Future<PatientLogin> resetPasscode(String patientId, {String? passcode});
}

class FirebasePatientLoginService implements PatientLoginService {
  FirebasePatientLoginService({FirebaseFirestore? firestore, FirebaseFunctions? functions})
      : _firestore = firestore ?? FirebaseFirestore.instance,
        _functions = functions ?? FirebaseFunctions.instanceFor(region: 'asia-south1');

  final FirebaseFirestore _firestore;
  final FirebaseFunctions _functions;

  DocumentReference<Map<String, dynamic>> _doc(String patientId) =>
      _firestore.collection(FirestoreCollections.patientLogins).doc(patientId);

  @override
  Stream<PatientLogin?> watch(String patientId) => _doc(patientId).snapshots().map(
        (snap) => snap.exists ? PatientLogin.fromMap(patientId, snap.data()!) : null,
      );

  @override
  Future<void> save(PatientLogin login, {required String caregiverUid}) =>
      _doc(login.patientId).set(login.toMap(caregiverUid));

  @override
  Future<PatientLogin> resetPasscode(String patientId, {String? passcode}) async {
    try {
      final result = await _functions.httpsCallable('resetPatientPasscode').call<Map<String, dynamic>>({
        'patientId': patientId,
        if (passcode != null && passcode.trim().isNotEmpty) 'passcode': passcode.trim(),
      });
      final data = Map<String, dynamic>.from(result.data);
      return PatientLogin(
        patientId: patientId,
        email: data['email'] as String? ?? '',
        passcode: data['passcode'] as String? ?? '',
        updatedAt: DateTime.now(),
      );
    } on FirebaseFunctionsException catch (e) {
      throw PatientLoginFailure(switch (e.code) {
        'not-found' || 'internal' =>
          'Could not reach the passcode reset service. Make sure the resetPatientPasscode Cloud Function is deployed.',
        'permission-denied' => 'Only a caregiver linked to this patient can reset the passcode.',
        'invalid-argument' || 'failed-precondition' => e.message ?? 'That passcode is not allowed.',
        'unavailable' || 'deadline-exceeded' => 'No internet connection. Try again when you are online.',
        _ => e.message ?? 'Could not reset the passcode (${e.code}).',
      });
    }
  }
}
