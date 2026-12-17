import 'package:material_ui/material_ui.dart';
import 'package:dementia_care/core/services/firebase_bootstrap.dart';
import 'package:dementia_care/core/services/patient_pairing_store.dart';
import 'package:dementia_care/features/authentication/services/auth_service.dart';
import 'package:dementia_care/shared/models/models.dart';

/// Holds active authenticated session state and accessibility preferences.
class SessionController extends ChangeNotifier {
  SessionController({
    AuthService? authService,
    PatientPairingStore? pairingStore,
  })  : _authServiceOverride = authService,
        _pairingStore = pairingStore ?? PatientPairingStore();

  final AuthService? _authServiceOverride;
  final PatientPairingStore _pairingStore;

  AuthService? _resolvedAuthService;

  AppUser? _currentUser;
  PatientProfile? _activePatient;
  PairedPatientRecord? _pairedPatient;
  bool _isInitializing = false;
  bool _isBusy = false;
  String? _errorMessage;

  double _textScale = 1.0;
  bool _highContrast = false;
  bool _darkMode = false;
  bool _ttsEnabled = true;
  String _languageCode = 'en';

  /// This device's small encrypted store (pairing, preferences).
  PatientPairingStore get pairingStore => _pairingStore;

  AppUser? get currentUser => _currentUser;
  PatientProfile? get activePatient => _activePatient;
  PairedPatientRecord? get pairedPatient => _pairedPatient;
  UserRole? get activeRole => _currentUser?.role;

  /// Patient document id for the signed-in patient (profile first, then user link).
  String? get activePatientId {
    final id = _activePatient?.patientId ?? _currentUser?.linkedPatientId;
    return (id == null || id.isEmpty) ? null : id;
  }
  bool get isSignedIn => _currentUser != null;
  bool get isInitializing => _isInitializing;
  bool get isBusy => _isBusy;
  String? get errorMessage => _errorMessage;
  bool get isFirebaseReady =>
      _authServiceOverride != null || FirebaseBootstrap.isInitialized;

  double get textScale => _textScale;
  bool get highContrast => _highContrast;
  bool get darkMode => _darkMode;
  bool get ttsEnabled => _ttsEnabled;
  String get languageCode => _languageCode;

  AuthService? get _authService {
    if (_authServiceOverride != null) return _authServiceOverride;
    if (!FirebaseBootstrap.isInitialized) return null;
    return _resolvedAuthService ??= FirebaseAuthService(pairingStore: _pairingStore);
  }

  /// Restores any existing paired patient metadata and active non-patient session.
  Future<void> initialize() async {
    _isInitializing = true;
    notifyListeners();

    try {
      _pairedPatient = await _pairingStore.getPairedPatient();
      try {
        _darkMode = await _pairingStore.readDarkMode();
      } catch (error) {
        debugPrint('Dark mode preference unavailable: $error');
      }
      final auth = _authService;
      if (auth != null) {
        final restored = await auth.restoreActiveSession();
        // No PIN: a phone still signed in (patient or caregiver) opens
        // straight to that person's home.
        if (restored != null) _applySession(restored);
      }
    } catch (error) {
      debugPrint('Session initialize warning: $error');
    } finally {
      _isInitializing = false;
      notifyListeners();
    }
  }

  void clearError() {
    if (_errorMessage == null) return;
    _errorMessage = null;
    notifyListeners();
  }

  Future<bool> signInWithEmail({
    required String email,
    required String password,
    required UserRole role,
  }) async {
    return _runAuthAction(() async {
      final auth = _requireAuthService();
      final result = await auth.signInWithEmailAndPassword(
        email: email,
        password: password,
        expectedRole: role,
      );
      _applySession(result);
    });
  }

  /// Google sign-in and reset emails, when the sign-in service offers them.
  AccountAccessService? get accountAccess {
    final auth = _authService;
    return auth is AccountAccessService ? auth as AccountAccessService : null;
  }

  Future<bool> signInWithGoogle(UserRole role) {
    return _runAuthAction(() async {
      final access = accountAccess;
      if (access == null) throw const AuthFailure('Google sign-in needs Firebase to be set up.');
      _applySession(await access.signInWithGoogle(role: role));
    });
  }

  /// Sends a reset link; returns null on success, or what went wrong.
  Future<String?> sendPasswordReset(String email) async {
    final access = accountAccess;
    if (access == null) return 'Password reset needs Firebase to be set up.';
    try {
      await access.sendPasswordReset(email);
      return null;
    } on AuthFailure catch (e) {
      return e.message;
    } catch (e) {
      return 'Could not send the email: $e';
    }
  }

  Future<bool> registerCaregiver({
    required String email,
    required String password,
    required String displayName,
    String? phoneNumber,
  }) async {
    return _runAuthAction(() async {
      final auth = _requireAuthService();
      final result = await auth.registerCaregiver(
        email: email,
        password: password,
        displayName: displayName,
        phoneNumber: phoneNumber,
      );
      _applySession(result);
    });
  }

  Future<bool> registerHealthcare({
    required String email,
    required String password,
    required String displayName,
    required String specialization,
    required String hospitalOrClinic,
    required String contactPhone,
  }) async {
    return _runAuthAction(() async {
      final auth = _requireAuthService();
      final result = await auth.registerHealthcare(
        email: email,
        password: password,
        displayName: displayName,
        specialization: specialization,
        hospitalOrClinic: hospitalOrClinic,
        contactPhone: contactPhone,
      );
      _applySession(result);
    });
  }

  Future<PatientProvisioningResult?> createAndLinkPatient({
    required String fullName,
    required String preferredName,
    required String relationship,
    int? age,
    String? emergencyContactName,
    String? emergencyContactPhone,
    String? patientEmail,
  }) async {
    final user = _currentUser;
    if (user == null || user.role != UserRole.caregiver) {
      _errorMessage = 'Only signed-in caregivers can create patient profiles.';
      notifyListeners();
      return null;
    }

    _isBusy = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final auth = _requireAuthService();
      return await auth.createAndLinkPatient(
        caregiverUid: user.uid,
        fullName: fullName,
        preferredName: preferredName,
        relationship: relationship,
        age: age,
        emergencyContactName: emergencyContactName,
        emergencyContactPhone: emergencyContactPhone,
        patientEmail: patientEmail,
      );
    } on AuthFailure catch (e) {
      _errorMessage = e.message;
      return null;
    } catch (e) {
      _errorMessage = 'Could not create patient profile: $e';
      return null;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<bool> pairPatientDevice({
    required String email,
    required String password,
  }) async {
    return _runAuthAction(() async {
      final auth = _requireAuthService();
      final result = await auth.pairPatientDevice(
        email: email,
        password: password,
      );
      _pairedPatient = await _pairingStore.getPairedPatient();
      _applySession(result);
    });
  }

  Future<bool> pairProvisionedPatientOnThisDevice({
    required PatientProvisioningResult provisioned,
  }) async {
    return _runAuthAction(() async {
      final profile = provisioned.patientProfile;
      final record = PairedPatientRecord(
        patientId: profile.patientId,
        patientUid: profile.patientUid,
        displayName: profile.preferredName,
        email: provisioned.patientLoginEmail,
        assistedCredential: provisioned.assistedCredential,
      );
      await _pairingStore.savePairedPatient(record);
      _pairedPatient = record;
    });
  }

  /// After a passcode reset, keeps this device's pairing working when it is
  /// paired with that patient. Other phones must be paired again.
  Future<void> updatePairedLogin({
    required String patientId,
    required String email,
    required String passcode,
  }) async {
    final paired = _pairedPatient;
    if (paired == null || paired.patientId != patientId) return;
    final record = PairedPatientRecord(
      patientId: paired.patientId,
      patientUid: paired.patientUid,
      displayName: paired.displayName,
      email: email.isEmpty ? paired.email : email,
      assistedCredential: passcode,
    );
    await _pairingStore.savePairedPatient(record);
    _pairedPatient = record;
    notifyListeners();
  }

  /// Opens the paired patient's home on this phone. No PIN.
  Future<bool> openPairedPatientHome() async {
    final paired = _pairedPatient;
    if (paired == null) {
      _errorMessage =
          'This device is not paired with a patient profile yet. Ask a caregiver to complete assisted setup.';
      notifyListeners();
      return false;
    }

    return _runAuthAction(() async {
      final auth = _requireAuthService();
      final result = await auth.openPairedPatient(pairedRecord: paired);
      _applySession(result);
    });
  }

  Future<void> unpairPatientDevice() async {
    await _pairingStore.clearPairedPatient();
    _pairedPatient = null;
    if (_currentUser?.role == UserRole.patient) {
      await _authService?.signOut();
      _currentUser = null;
      _activePatient = null;
    }
    notifyListeners();
  }

  Future<void> signOut({bool clearPatientPairing = false}) async {
    final wasPatient = _currentUser?.role == UserRole.patient;
    _currentUser = null;
    _activePatient = null;
    _errorMessage = null;

    if (clearPatientPairing) {
      await _pairingStore.clearPairedPatient();
      _pairedPatient = null;
    }

    if (!wasPatient || clearPatientPairing) {
      await _authService?.signOut();
    }
    notifyListeners();
  }

  void setTextScale(double scale) {
    final clamped = scale.clamp(1.0, 1.35);
    if (_textScale == clamped) return;
    _textScale = clamped;
    notifyListeners();
  }

  void toggleHighContrast() {
    _highContrast = !_highContrast;
    notifyListeners();
  }

  void toggleDarkMode() {
    _darkMode = !_darkMode;
    notifyListeners();
    _pairingStore.saveDarkMode(_darkMode).catchError((Object e) => debugPrint('Dark mode not saved: $e'));
  }

  void toggleTts() {
    _ttsEnabled = !_ttsEnabled;
    notifyListeners();
  }

  void setLanguageCode(String code) {
    if (_languageCode == code) return;
    _languageCode = code;
    notifyListeners();
  }

  void _applySession(AuthSessionResult result) {
    _currentUser = result.user;
    _activePatient = result.patientProfile;
    if (result.user.preferredLanguage == 'en' ||
        result.user.preferredLanguage == 'kn') {
      _languageCode = result.user.preferredLanguage;
    }
  }

  AuthService _requireAuthService() {
    final auth = _authService;
    if (auth == null) {
      throw AuthFailure(
        FirebaseBootstrap.initError ??
            'Firebase is not configured yet. Run flutterfire configure.',
      );
    }
    return auth;
  }

  Future<bool> _runAuthAction(Future<void> Function() action) async {
    _isBusy = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await action();
      return true;
    } on AuthFailure catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (e) {
      _errorMessage = 'Something went wrong: $e';
      return false;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }
}
