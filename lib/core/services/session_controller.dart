import 'package:material_ui/material_ui.dart';
import 'package:dementia_care/core/services/firebase_bootstrap.dart';
import 'package:dementia_care/core/services/secure_pin_service.dart';
import 'package:dementia_care/features/authentication/services/auth_service.dart';
import 'package:dementia_care/shared/models/models.dart';

/// Holds active authenticated session state and accessibility preferences.
class SessionController extends ChangeNotifier {
  SessionController({
    AuthService? authService,
    SecurePinService? pinService,
  })  : _authServiceOverride = authService,
        _pinService = pinService ?? SecurePinService();

  final AuthService? _authServiceOverride;
  final SecurePinService _pinService;

  AuthService? _resolvedAuthService;

  AppUser? _currentUser;
  PatientProfile? _activePatient;
  PairedPatientRecord? _pairedPatient;
  bool _isInitializing = false;
  bool _isBusy = false;
  String? _errorMessage;

  double _textScale = 1.0;
  bool _highContrast = false;
  bool _ttsEnabled = true;
  String _languageCode = 'en';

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
  bool get ttsEnabled => _ttsEnabled;
  String get languageCode => _languageCode;

  AuthService? get _authService {
    if (_authServiceOverride != null) return _authServiceOverride;
    if (!FirebaseBootstrap.isInitialized) return null;
    return _resolvedAuthService ??= FirebaseAuthService(pinService: _pinService);
  }

  /// Restores any existing paired patient metadata and active non-patient session.
  Future<void> initialize() async {
    _isInitializing = true;
    notifyListeners();

    try {
      _pairedPatient = await _pinService.getPairedPatient();
      final auth = _authService;
      if (auth != null) {
        final restored = await auth.restoreActiveSession();
        if (restored != null) {
          // Keep patient locked behind the elderly PIN pad on cold app launch
          // whenever a paired PIN record exists.
          if (restored.user.role == UserRole.patient &&
              _pairedPatient != null) {
            _currentUser = null;
            _activePatient = null;
          } else {
            _applySession(restored);
          }
        }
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
    required String pin,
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
        pin: pin,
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
    required String pin,
  }) async {
    return _runAuthAction(() async {
      final auth = _requireAuthService();
      final result = await auth.pairPatientDevice(
        email: email,
        password: password,
        pin: pin,
      );
      _pairedPatient = await _pinService.getPairedPatient();
      _applySession(result);
    });
  }

  Future<bool> pairProvisionedPatientOnThisDevice({
    required PatientProvisioningResult provisioned,
    required String pin,
  }) async {
    return _runAuthAction(() async {
      final profile = provisioned.patientProfile;
      final salt = profile.pinSalt ?? SecurePinService.generateSalt();
      final hash = profile.pinHash ?? SecurePinService.hashPin(pin, salt);
      final record = PairedPatientRecord(
        patientId: profile.patientId,
        patientUid: profile.patientUid,
        displayName: profile.preferredName,
        email: provisioned.patientLoginEmail,
        assistedCredential: provisioned.assistedCredential,
        pinSalt: salt,
        pinHash: hash,
      );
      await _pinService.savePairedPatient(record);
      _pairedPatient = record;
    });
  }

  /// After a caregiver resets a patient's PIN, keeps this phone's pairing in
  /// step when it is paired to that patient. Returns true if it was updated.
  Future<bool> updatePairedPinIfPaired({
    required String patientId,
    required String pinSalt,
    required String pinHash,
  }) async {
    final paired = _pairedPatient;
    if (paired == null || paired.patientId != patientId) return false;
    final updated = PairedPatientRecord(
      patientId: paired.patientId,
      patientUid: paired.patientUid,
      displayName: paired.displayName,
      email: paired.email,
      assistedCredential: paired.assistedCredential,
      pinSalt: pinSalt,
      pinHash: pinHash,
    );
    await _pinService.savePairedPatient(updated);
    _pairedPatient = updated;
    notifyListeners();
    return true;
  }

  Future<bool> unlockPatientWithPin(String pin) async {
    final paired = _pairedPatient;
    if (paired == null) {
      _errorMessage =
          'This device is not paired with a patient profile yet. Ask a caregiver to complete assisted setup.';
      notifyListeners();
      return false;
    }

    return _runAuthAction(() async {
      final auth = _requireAuthService();
      final result = await auth.unlockPairedPatient(
        pin: pin,
        pairedRecord: paired,
      );
      _applySession(result);
    });
  }

  Future<void> unpairPatientDevice() async {
    await _pinService.clearPairedPatient();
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
      await _pinService.clearPairedPatient();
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
