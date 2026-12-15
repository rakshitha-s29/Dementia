import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:dementia_care/core/services/secure_pin_service.dart';
import 'package:dementia_care/firebase_options.dart';
import 'package:dementia_care/shared/models/models.dart';
import 'package:dementia_care/shared/repositories/firestore_user_repository.dart';

/// User-friendly authentication exception.
class AuthFailure implements Exception {
  const AuthFailure(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Authenticated user + optional patient profile resolved from backend.
class AuthSessionResult {
  const AuthSessionResult({
    required this.user,
    this.patientProfile,
  });

  final AppUser user;
  final PatientProfile? patientProfile;
}

/// Result returned when a caregiver creates & links a new patient profile.
class PatientProvisioningResult {
  const PatientProvisioningResult({
    required this.patientProfile,
    required this.patientLoginEmail,
    required this.assistedCredential,
  });

  final PatientProfile patientProfile;
  final String patientLoginEmail;
  final String assistedCredential;
}

/// Contract for role-based authentication across Patient, Caregiver, and Healthcare.
abstract class AuthService {
  Future<AuthSessionResult?> restoreActiveSession();

  Future<AuthSessionResult> signInWithEmailAndPassword({
    required String email,
    required String password,
    required UserRole expectedRole,
  });

  Future<AuthSessionResult> registerCaregiver({
    required String email,
    required String password,
    required String displayName,
    String? phoneNumber,
  });

  Future<AuthSessionResult> registerHealthcare({
    required String email,
    required String password,
    required String displayName,
    required String specialization,
    required String hospitalOrClinic,
    required String contactPhone,
  });

  Future<PatientProvisioningResult> createAndLinkPatient({
    required String caregiverUid,
    required String fullName,
    required String preferredName,
    required String pin,
    required String relationship,
    int? age,
    String? emergencyContactName,
    String? emergencyContactPhone,
    String? patientEmail,
  });

  Future<AuthSessionResult> pairPatientDevice({
    required String email,
    required String password,
    required String pin,
  });

  Future<AuthSessionResult> unlockPairedPatient({
    required String pin,
    required PairedPatientRecord pairedRecord,
  });

  Future<void> signOut();
}

/// Firebase Authentication + Firestore + [SecurePinService] implementation.
class FirebaseAuthService implements AuthService {
  FirebaseAuthService({
    FirebaseAuth? auth,
    UserRepository? userRepository,
    SecurePinService? pinService,
  })  : _auth = auth ?? FirebaseAuth.instance,
        _userRepository = userRepository ?? FirestoreUserRepository(),
        _pinService = pinService ?? SecurePinService();

  static const String _provisionerAppName = 'smriticare_patient_provisioner';

  final FirebaseAuth _auth;
  final UserRepository _userRepository;
  final SecurePinService _pinService;

  @override
  Future<AuthSessionResult?> restoreActiveSession() async {
    final firebaseUser = _auth.currentUser;
    if (firebaseUser == null) return null;

    final appUser = await _userRepository.getUser(firebaseUser.uid);
    if (appUser == null || !appUser.isActive) {
      await _auth.signOut();
      return null;
    }

    PatientProfile? patientProfile;
    if (appUser.role == UserRole.patient) {
      patientProfile = appUser.linkedPatientId != null
          ? await _userRepository.getPatientById(appUser.linkedPatientId!)
          : await _userRepository.getPatientByUid(appUser.uid);
    }

    return AuthSessionResult(user: appUser, patientProfile: patientProfile);
  }

  @override
  Future<AuthSessionResult> signInWithEmailAndPassword({
    required String email,
    required String password,
    required UserRole expectedRole,
  }) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final uid = credential.user?.uid;
      if (uid == null) {
        throw const AuthFailure('Unable to verify your account.');
      }

      final appUser = await _userRepository.getUser(uid);
      if (appUser == null) {
        await _auth.signOut();
        throw const AuthFailure(
          'Account profile not found. Please register or contact your caregiver.',
        );
      }
      if (appUser.role != expectedRole) {
        await _auth.signOut();
        throw AuthFailure(
          'This email belongs to a ${appUser.role.displayName} account, '
          'not ${expectedRole.displayName}.',
        );
      }

      PatientProfile? patient;
      if (appUser.role == UserRole.patient) {
        patient = await _userRepository.getPatientByUid(uid);
      }

      return AuthSessionResult(user: appUser, patientProfile: patient);
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(_mapFirebaseAuthError(e));
    }
  }

  @override
  Future<AuthSessionResult> registerCaregiver({
    required String email,
    required String password,
    required String displayName,
    String? phoneNumber,
  }) async {
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final uid = credential.user?.uid;
      if (uid == null) {
        throw const AuthFailure('Could not create caregiver account.');
      }

      await credential.user?.updateDisplayName(displayName.trim());

      final now = DateTime.now();
      final appUser = AppUser(
        uid: uid,
        email: email.trim(),
        displayName: displayName.trim(),
        role: UserRole.caregiver,
        phoneNumber: phoneNumber?.trim(),
        createdAt: now,
        updatedAt: now,
      );
      await _userRepository.saveUser(appUser);
      return AuthSessionResult(user: appUser);
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(_mapFirebaseAuthError(e));
    }
  }

  @override
  Future<AuthSessionResult> registerHealthcare({
    required String email,
    required String password,
    required String displayName,
    required String specialization,
    required String hospitalOrClinic,
    required String contactPhone,
  }) async {
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final uid = credential.user?.uid;
      if (uid == null) {
        throw const AuthFailure('Could not create healthcare account.');
      }

      await credential.user?.updateDisplayName(displayName.trim());

      final now = DateTime.now();
      final appUser = AppUser(
        uid: uid,
        email: email.trim(),
        displayName: displayName.trim(),
        role: UserRole.healthcare,
        phoneNumber: contactPhone.trim(),
        createdAt: now,
        updatedAt: now,
      );
      final doctor = DoctorProfile(
        doctorUid: uid,
        name: displayName.trim(),
        specialization: specialization.trim(),
        contactPhone: contactPhone.trim(),
        hospitalOrClinic: hospitalOrClinic.trim(),
        email: email.trim(),
        updatedAt: now,
      );

      await _userRepository.saveUser(appUser);
      await _userRepository.saveDoctorProfile(doctor);
      return AuthSessionResult(user: appUser);
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(_mapFirebaseAuthError(e));
    }
  }

  @override
  Future<PatientProvisioningResult> createAndLinkPatient({
    required String caregiverUid,
    required String fullName,
    required String preferredName,
    required String pin,
    required String relationship,
    int? age,
    String? emergencyContactName,
    String? emergencyContactPhone,
    String? patientEmail,
  }) async {
    if (!SecurePinService.isValidPin(pin)) {
      throw const AuthFailure('Patient PIN must be exactly 4 digits.');
    }

    final secondaryApp = await _getProvisionerApp();
    final secondaryAuth = FirebaseAuth.instanceFor(app: secondaryApp);

    final sanitizedSlug = preferredName.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    final randomSuffix = Random.secure().nextInt(900000) + 100000; // 6-digit suffix
    final email = (patientEmail != null && patientEmail.trim().isNotEmpty)
        ? patientEmail.trim()
        : 'patient.${sanitizedSlug.isEmpty ? 'user' : sanitizedSlug}.$randomSuffix@smriticare.local';
    final assistedCredential = _generateStrongSecret();

    UserCredential? credential;
    try {
      credential = await secondaryAuth.createUserWithEmailAndPassword(
        email: email,
        password: assistedCredential,
      );
      final patientUid = credential.user?.uid;
      if (patientUid == null) {
        throw const AuthFailure('Could not provision patient account.');
      }

      await credential.user?.updateDisplayName(preferredName.trim());

      final now = DateTime.now();
      final patientId = 'pat_$patientUid';
      final pinSalt = SecurePinService.generateSalt();
      final pinHash = SecurePinService.hashPin(pin, pinSalt);

      final patientUser = AppUser(
        uid: patientUid,
        email: email,
        displayName: preferredName.trim(),
        role: UserRole.patient,
        linkedPatientId: patientId,
        createdAt: now,
        updatedAt: now,
      );

      final patientProfile = PatientProfile(
        patientId: patientId,
        patientUid: patientUid,
        fullName: fullName.trim(),
        preferredName: preferredName.trim(),
        primaryCaregiverUid: caregiverUid,
        caregiverUids: [caregiverUid],
        age: age,
        emergencyContactName: emergencyContactName?.trim(),
        emergencyContactPhone: emergencyContactPhone?.trim(),
        pinHash: pinHash,
        pinSalt: pinSalt,
        createdAt: now,
        updatedAt: now,
      );

      final caregiverLink = CaregiverLink(
        linkId: '${caregiverUid}_$patientId',
        caregiverUid: caregiverUid,
        patientId: patientId,
        patientUid: patientUid,
        relationship: relationship.trim(),
        isPrimary: true,
        createdAt: now,
      );

      // 1. The patient's own user document, written while signed in as the
      //    new patient on the secondary app (rules: users may only create
      //    their own user document).
      await FirestoreUserRepository(
        firestore: FirebaseFirestore.instanceFor(app: secondaryApp),
      ).saveUser(patientUser);

      // 2. Patient profile + caregiver link, written as the caregiver.
      await _userRepository.createPatientWithCaregiverLink(
        patientProfile: patientProfile,
        caregiverLink: caregiverLink,
      );

      await secondaryAuth.signOut();

      return PatientProvisioningResult(
        patientProfile: patientProfile,
        patientLoginEmail: email,
        assistedCredential: assistedCredential,
      );
    } catch (error) {
      // Don't leave an orphaned patient login behind when setup fails part-way.
      await _deleteProvisionedUser(credential?.user);
      await secondaryAuth.signOut();
      debugPrint('Patient provisioning failed: $error');
      if (error is AuthFailure) rethrow;
      if (error is FirebaseAuthException) throw AuthFailure(_mapFirebaseAuthError(error));
      if (error is FirebaseException && error.code == 'permission-denied') {
        throw const AuthFailure(
          'Firebase refused to save the patient (permission denied). '
          'Make sure the latest firestore.rules are deployed.',
        );
      }
      throw AuthFailure('Could not create the patient profile: $error');
    }
  }

  Future<void> _deleteProvisionedUser(User? user) async {
    if (user == null) return;
    try {
      await user.delete();
    } catch (deleteError) {
      debugPrint('Could not remove partially created patient login: $deleteError');
    }
  }

  @override
  Future<AuthSessionResult> pairPatientDevice({
    required String email,
    required String password,
    required String pin,
  }) async {
    if (!SecurePinService.isValidPin(pin)) {
      throw const AuthFailure('Enter the 4-digit patient PIN.');
    }

    final session = await signInWithEmailAndPassword(
      email: email,
      password: password,
      expectedRole: UserRole.patient,
    );

    final patient = session.patientProfile;
    if (patient == null) {
      await _auth.signOut();
      throw const AuthFailure('Linked patient profile was not found.');
    }

    if (patient.pinSalt != null &&
        patient.pinHash != null &&
        !SecurePinService.verifyPin(
          pin: pin,
          salt: patient.pinSalt!,
          expectedHash: patient.pinHash!,
        )) {
      await _auth.signOut();
      throw const AuthFailure('The 4-digit PIN does not match this patient.');
    }

    final salt = patient.pinSalt ?? SecurePinService.generateSalt();
    final hash = patient.pinHash ?? SecurePinService.hashPin(pin, salt);

    await _pinService.savePairedPatient(
      PairedPatientRecord(
        patientId: patient.patientId,
        patientUid: patient.patientUid,
        displayName: patient.preferredName,
        email: email.trim(),
        assistedCredential: password,
        pinSalt: salt,
        pinHash: hash,
      ),
    );

    return session;
  }

  @override
  Future<AuthSessionResult> unlockPairedPatient({
    required String pin,
    required PairedPatientRecord pairedRecord,
  }) async {
    if (!SecurePinService.verifyPin(
      pin: pin,
      salt: pairedRecord.pinSalt,
      expectedHash: pairedRecord.pinHash,
    )) {
      throw const AuthFailure('Incorrect 4-digit PIN. Please try again.');
    }

    final current = _auth.currentUser;
    if (current != null && current.uid == pairedRecord.patientUid) {
      final restored = await restoreActiveSession();
      if (restored != null && restored.user.role == UserRole.patient) {
        return restored;
      }
    }

    return signInWithEmailAndPassword(
      email: pairedRecord.email,
      password: pairedRecord.assistedCredential,
      expectedRole: UserRole.patient,
    );
  }

  @override
  Future<void> signOut() async {
    await _auth.signOut();
  }

  Future<FirebaseApp> _getProvisionerApp() async {
    for (final app in Firebase.apps) {
      if (app.name == _provisionerAppName) return app;
    }
    return Firebase.initializeApp(
      name: _provisionerAppName,
      options: DefaultFirebaseOptions.currentPlatform,
    );
  }

  String _generateStrongSecret() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnpqrstuvwxyz23456789!@#%';
    final rand = Random.secure();
    return List<String>.generate(
      20,
      (_) => chars[rand.nextInt(chars.length)],
    ).join();
  }

  String _mapFirebaseAuthError(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Incorrect email or password.';
      case 'email-already-in-use':
        return 'An account with this email already exists.';
      case 'weak-password':
        return 'Password must be at least 6 characters long.';
      case 'network-request-failed':
        return 'Network unavailable. Please check your internet connection.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait a moment and try again.';
      default:
        return e.message ?? 'Authentication failed (${e.code}).';
    }
  }
}
