import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:dementia_care/core/constants/firestore_collections.dart';
import 'package:dementia_care/core/services/patient_pairing_store.dart';
import 'package:dementia_care/features/authentication/services/memorable_credentials.dart';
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
    required String relationship,
    int? age,
    String? emergencyContactName,
    String? emergencyContactPhone,
    String? patientEmail,
  });

  /// Signs in with the caregiver-provided setup email + passcode and
  /// remembers the patient on this phone.
  Future<AuthSessionResult> pairPatientDevice({
    required String email,
    required String password,
  });

  /// Opens the paired patient's home (no PIN).
  Future<AuthSessionResult> openPairedPatient({
    required PairedPatientRecord pairedRecord,
  });

  Future<void> signOut();
}

/// Sign-in with a person's own Google account, and password-reset emails.
///
/// Separate from [AuthService] so offline and test sign-in services don't
/// have to offer it; screens show these options only when it's available.
abstract class AccountAccessService {
  /// Signs in with Google. A new caregiver gets an account straight away; a
  /// patient must already have been added by their caregiver with this Gmail.
  Future<AuthSessionResult> signInWithGoogle({required UserRole role});

  /// Emails a password-reset link.
  Future<void> sendPasswordReset(String email);
}

/// Made-up test addresses (see MemorableCredentials) can't receive email.
bool isTestOnlyEmail(String email) => email.trim().toLowerCase().endsWith('@smriticare.local');

/// Firebase Authentication + Firestore + [PatientPairingStore] implementation.
class FirebaseAuthService implements AuthService, AccountAccessService {
  FirebaseAuthService({
    FirebaseAuth? auth,
    UserRepository? userRepository,
    PatientPairingStore? pairingStore,
  })  : _auth = auth ?? FirebaseAuth.instance,
        _userRepository = userRepository ?? FirestoreUserRepository(),
        _pairingStore = pairingStore ?? PatientPairingStore();

  final MemorableCredentials _memorable = MemorableCredentials();

  static const String _provisionerAppName = 'smriticare_patient_provisioner';

  final FirebaseAuth _auth;
  final UserRepository _userRepository;
  final PatientPairingStore _pairingStore;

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
  Future<AuthSessionResult> signInWithGoogle({required UserRole role}) async {
    final provider = GoogleAuthProvider()
      ..addScope('email')
      ..setCustomParameters({'prompt': 'select_account'});
    final UserCredential credential;
    try {
      credential = kIsWeb
          ? await _auth.signInWithPopup(provider)
          : await _auth.signInWithCredential(await _nativeGoogleCredential());
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(_mapGoogleError(e));
    }
    final user = credential.user;
    if (user == null) throw const AuthFailure('Google did not return an account. Please try again.');
    // Firebase keeps one account per email address: a patient the caregiver
    // added with this Gmail signs in to that same account (same uid).
    final email = user.email ?? '';

    var appUser = await _userRepository.getUser(user.uid);
    if (appUser == null) {
      if (role != UserRole.caregiver) {
        // Don't leave an empty account behind for someone who isn't set up.
        if (credential.additionalUserInfo?.isNewUser ?? false) await _deleteProvisionedUser(user);
        await _auth.signOut();
        throw AuthFailure(
          role == UserRole.patient
              ? 'No patient profile uses $email yet. Ask your caregiver to add you with this Gmail address '
                  '(Patients → Add Patient → Patient\'s Gmail).'
              : 'No ${role.displayName} account uses $email yet. Create one with email and password first.',
        );
      }
      final now = DateTime.now();
      appUser = AppUser(
        uid: user.uid,
        email: email,
        displayName: (user.displayName?.trim().isNotEmpty ?? false) ? user.displayName!.trim() : email.split('@').first,
        role: UserRole.caregiver,
        phoneNumber: user.phoneNumber,
        createdAt: now,
        updatedAt: now,
      );
      await _userRepository.saveUser(appUser);
      return AuthSessionResult(user: appUser);
    }
    if (!appUser.isActive || appUser.role != role) {
      await _auth.signOut();
      throw AuthFailure(
        appUser.role != role
            ? '$email belongs to a ${appUser.role.displayName} account, not ${role.displayName}.'
            : 'This account has been turned off.',
      );
    }
    PatientProfile? patient;
    if (role == UserRole.patient) {
      patient = appUser.linkedPatientId != null
          ? await _userRepository.getPatientById(appUser.linkedPatientId!)
          : await _userRepository.getPatientByUid(appUser.uid);
    }
    return AuthSessionResult(user: appUser, patientProfile: patient);
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    final address = email.trim();
    if (isTestOnlyEmail(address)) {
      throw const AuthFailure(
        'This is a made-up test address, so no email can reach it. '
        'Ask the caregiver to tap Reset Passcode under Patients → Login Details.',
      );
    }
    try {
      await _auth.sendPasswordResetEmail(email: address);
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(_mapFirebaseAuthError(e));
    }
  }

  /// Web client ID of dementia-77259 (Firebase → Authentication → Google).
  /// Not a secret: it tells Google which project the sign-in token is for.
  static const _googleWebClientId = '736070216758-qg31emubp8didcbfvo2blkrmbrjnnl47.apps.googleusercontent.com';

  static Future<void>? _googleInit;

  /// Shows the phone's own Google account picker and turns the chosen
  /// account into a Firebase credential.
  ///
  /// The browser-based flow (`signInWithProvider`) bounced through a web page
  /// that lost its state on some phones ("missing initial state"); the native
  /// picker never leaves the app.
  Future<AuthCredential> _nativeGoogleCredential() async {
    final google = GoogleSignIn.instance;
    try {
      await (_googleInit ??= google.initialize(serverClientId: _googleWebClientId));
      // Forget the last choice so the picker always asks which account.
      await google.signOut();
      final account = await google.authenticate(scopeHint: const ['email']);
      final idToken = account.authentication.idToken;
      if (idToken == null) throw const AuthFailure('Google did not return an account. Please try again.');
      return GoogleAuthProvider.credential(idToken: idToken);
    } on GoogleSignInException catch (e) {
      throw AuthFailure(switch (e.code) {
        GoogleSignInExceptionCode.canceled => 'Google sign-in was cancelled.',
        GoogleSignInExceptionCode.clientConfigurationError || GoogleSignInExceptionCode.providerConfigurationError =>
          'Google sign-in is not set up for this copy of the app. Ask for an updated app.',
        _ => 'Google sign-in did not work (${e.description ?? e.code.name}). Check the internet and try again.',
      });
    }
  }

  String _mapGoogleError(FirebaseAuthException e) => switch (e.code) {
        'popup-closed-by-user' || 'cancelled-popup-request' || 'web-context-canceled' || 'canceled' =>
          'Google sign-in was cancelled.',
        'popup-blocked' => 'The browser blocked the Google window. Allow pop-ups for this site and try again.',
        'operation-not-allowed' => 'Google sign-in is not turned on yet. In the Firebase console, open '
            'Authentication → Sign-in method and enable Google.',
        'unauthorized-domain' => 'This web address is not allowed to use Google sign-in. Add it in the Firebase '
            'console under Authentication → Settings → Authorized domains.',
        'account-exists-with-different-credential' =>
          'This Gmail already has an account with a different sign-in. Sign in with email and password.',
        _ => _mapFirebaseAuthError(e),
      };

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
    required String relationship,
    int? age,
    String? emergencyContactName,
    String? emergencyContactPhone,
    String? patientEmail,
  }) async {

    final secondaryApp = await _getProvisionerApp();
    final secondaryAuth = FirebaseAuth.instanceFor(app: secondaryApp);

    final customEmail = patientEmail?.trim() ?? '';
    final assistedCredential = _memorable.passcode();
    var email = customEmail.isNotEmpty ? customEmail : _memorable.email(preferredName);

    UserCredential? credential;
    try {
      // A made-up address can already be taken; try a few others before giving up.
      for (var attempt = 1;; attempt++) {
        try {
          credential = await secondaryAuth.createUserWithEmailAndPassword(
            email: email,
            password: assistedCredential,
          );
          break;
        } on FirebaseAuthException catch (e) {
          if (e.code != 'email-already-in-use' || customEmail.isNotEmpty || attempt >= 5) rethrow;
          email = _memorable.email(preferredName, attempt: attempt + 1);
        }
      }
      final patientUid = credential.user?.uid;
      if (patientUid == null) {
        throw const AuthFailure('Could not provision patient account.');
      }

      await credential.user?.updateDisplayName(preferredName.trim());

      final now = DateTime.now();
      final patientId = 'pat_$patientUid';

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

      // 3. Keep the sign-in details where linked caregivers can look them up.
      //    Not fatal: the details are also shown once in the success dialog.
      try {
        await FirebaseFirestore.instance.collection(FirestoreCollections.patientLogins).doc(patientId).set({
          'patientId': patientId,
          'email': email,
          'passcode': assistedCredential,
          'updatedAt': Timestamp.fromDate(now),
          'updatedByUid': caregiverUid,
        });
      } catch (saveError) {
        debugPrint('Could not save patient login details: $saveError');
      }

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
  }) async {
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

    await _pairingStore.savePairedPatient(
      PairedPatientRecord(
        patientId: patient.patientId,
        patientUid: patient.patientUid,
        displayName: patient.preferredName,
        email: email.trim(),
        assistedCredential: password,
      ),
    );

    return session;
  }

  @override
  Future<AuthSessionResult> openPairedPatient({
    required PairedPatientRecord pairedRecord,
  }) async {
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
    if (!kIsWeb && _googleInit != null) {
      try {
        await GoogleSignIn.instance.signOut();
      } catch (_) {
        // Firebase is already signed out; the Google picker just remembers.
      }
    }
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
