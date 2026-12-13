import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:dementia_care/firebase_options.dart';

/// Initializes Firebase core services, Firestore offline cache, and App Check.
class FirebaseBootstrap {
  FirebaseBootstrap._();

  static bool _initialized = false;
  static String? _initError;

  static bool get isInitialized => _initialized;
  static String? get initError => _initError;

  /// Initializes the default [FirebaseApp] and configures Firestore persistence.
  static Future<void> initialize() async {
    if (_initialized) return;

    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        );
      }

      // Enable Firestore offline persistence for patient/caregiver continuity.
      FirebaseFirestore.instance.settings = const Settings(
        persistenceEnabled: true,
        cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
      );

      // Activate App Check (Debug provider in debug builds, Play Integrity in release).
      if (!kIsWeb) {
        try {
          await FirebaseAppCheck.instance.activate(
            providerAndroid: kDebugMode
                ? const AndroidDebugProvider()
                : const AndroidPlayIntegrityProvider(),
          );
        } catch (error) {
          // Non-fatal in early local dev before App Check enforcement is turned on.
          debugPrint('FirebaseAppCheck activation warning: $error');
        }
      }

      _initialized = true;
      _initError = null;
    } catch (error) {
      _initError = error.toString();
      debugPrint('Firebase initialization error: $error');
    }
  }
}
