import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:dementia_care/core/constants/firestore_collections.dart';

/// Android channel for caregiver alerts. The Cloud Function in `functions/`
/// sends pushes to this channel id; keep the two in sync.
const AndroidNotificationChannel alertsChannel = AndroidNotificationChannel(
  'smriticare_alerts',
  'Caregiver alerts',
  description: 'Safe-zone exits, missed activities, help requests and appointment changes',
  importance: Importance.high,
);

/// Registers this phone for push alerts and shows them while the app is open.
///
/// Delivery when the app is closed is handled by the `sendAlertPush` Cloud
/// Function: whenever a `notifications` document is created, it pushes to
/// every token stored on the recipient's `users/{uid}.fcmTokens`.
abstract class PushNotificationService {
  Future<void> registerDevice(String uid);
}

class FirebasePushNotificationService implements PushNotificationService {
  FirebasePushNotificationService({
    FirebaseMessaging? messaging,
    FirebaseFirestore? firestore,
    FlutterLocalNotificationsPlugin? local,
  })  : _messaging = messaging ?? FirebaseMessaging.instance,
        _firestore = firestore ?? FirebaseFirestore.instance,
        _local = local ?? FlutterLocalNotificationsPlugin();

  final FirebaseMessaging _messaging;
  final FirebaseFirestore _firestore;
  final FlutterLocalNotificationsPlugin _local;
  String? _registeredUid;
  bool _foregroundHooked = false;

  static bool get _supported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  Future<void> registerDevice(String uid) async {
    // Web push needs a VAPID key + service worker; Android only for now.
    if (!_supported || _registeredUid == uid) return;
    try {
      final settings = await _messaging.requestPermission();
      if (settings.authorizationStatus == AuthorizationStatus.denied) return;

      await _local.initialize(
        settings: const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')),
      );
      await _local
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(alertsChannel);

      // The Admin SDK used by the Cloud Function sends to registration
      // tokens, so this uses getToken() even though FCM 17 marks it deprecated
      // in favour of installation ids.
      // ignore: deprecated_member_use
      final token = await _messaging.getToken();
      if (token != null) await _saveToken(uid, token);
      // ignore: deprecated_member_use
      _messaging.onTokenRefresh.listen((t) => _saveToken(uid, t));

      // Android shows pushes itself only when the app is in the background;
      // while it is open, show the alert as a local notification.
      if (!_foregroundHooked) {
        _foregroundHooked = true;
        FirebaseMessaging.onMessage.listen((message) {
          final n = message.notification;
          if (n == null) return;
          _local.show(
            id: message.messageId.hashCode,
            title: n.title,
            body: n.body,
            notificationDetails: NotificationDetails(
              android: AndroidNotificationDetails(
                alertsChannel.id,
                alertsChannel.name,
                channelDescription: alertsChannel.description,
                importance: Importance.high,
                priority: Priority.high,
              ),
            ),
          );
        });
      }
      _registeredUid = uid;
    } catch (error) {
      debugPrint('Push registration skipped: $error');
    }
  }

  Future<void> _saveToken(String uid, String token) {
    return _firestore.collection(FirestoreCollections.users).doc(uid).update({
      'fcmTokens': FieldValue.arrayUnion([token]),
      'updatedAt': Timestamp.now(),
    });
  }
}
