import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:dementia_care/core/constants/firestore_collections.dart';

/// Registers this device for Firebase Cloud Messaging push alerts.
///
/// The Firebase Installation ID (FCM 17's direct-send target) is stored on
/// `users/{uid}.fcmInstallationIds`. Delivering a push when the
/// app is closed needs a server-side sender (e.g. a Cloud Function triggered
/// by new `notifications` documents); while the app is open, the caregiver
/// hub's live alert inbox shows the same notifications.
abstract class PushNotificationService {
  Future<void> registerDevice(String uid);
}

class FirebasePushNotificationService implements PushNotificationService {
  FirebasePushNotificationService({FirebaseMessaging? messaging, FirebaseFirestore? firestore})
      : _messaging = messaging ?? FirebaseMessaging.instance,
        _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseMessaging _messaging;
  final FirebaseFirestore _firestore;
  String? _registeredUid;

  @override
  Future<void> registerDevice(String uid) async {
    // Web push needs a VAPID key + service worker; mobile only for now.
    if (kIsWeb || _registeredUid == uid) return;
    try {
      final settings = await _messaging.requestPermission();
      if (settings.authorizationStatus == AuthorizationStatus.denied) return;
      // Listen before registering so the first id is not missed; the stream
      // also fires again if the installation id ever changes.
      _messaging.onRegistered.listen((id) => _saveTarget(uid, id));
      await _messaging.register();
      _registeredUid = uid;
    } catch (error) {
      debugPrint('Push registration skipped: $error');
    }
  }

  Future<void> _saveTarget(String uid, String installationId) {
    return _firestore.collection(FirestoreCollections.users).doc(uid).update({
      'fcmInstallationIds': FieldValue.arrayUnion([installationId]),
      'updatedAt': Timestamp.now(),
    });
  }
}
