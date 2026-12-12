import 'package:material_ui/material_ui.dart';
import 'package:dementia_care/shared/models/user_role.dart';

/// Holds active session role and accessibility preferences across the app.
///
/// In Phase 2, [signInWithRole] will be backed by Firebase Authentication
/// and role claims stored in Cloud Firestore.
class SessionController extends ChangeNotifier {
  UserRole? _activeRole;
  double _textScale = 1.0;
  bool _highContrast = false;
  String _languageCode = 'en';

  UserRole? get activeRole => _activeRole;
  bool get isSignedIn => _activeRole != null;
  double get textScale => _textScale;
  bool get highContrast => _highContrast;
  String get languageCode => _languageCode;

  /// Phase 1 preview sign-in used to test role-based dashboards and routing.
  void enterRolePreview(UserRole role) {
    _activeRole = role;
    notifyListeners();
  }

  void signOut() {
    _activeRole = null;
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

  void setLanguageCode(String code) {
    if (_languageCode == code) return;
    _languageCode = code;
    notifyListeners();
  }
}
