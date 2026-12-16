// SmritiCare Cloud Functions.
//
// sendAlertPush: whenever the app writes a document to `notifications`
// (safe-zone exit/return, missed activity, help request, appointment change),
// push it to every phone the recipient has registered in users/{uid}.fcmTokens.
// The in-app alert inbox keeps working even if this function is not deployed.

const { onDocumentCreated } = require("firebase-functions/v2/firestore");
const { setGlobalOptions, logger } = require("firebase-functions/v2");
const { initializeApp } = require("firebase-admin/app");
const { getFirestore, FieldValue } = require("firebase-admin/firestore");
const { getMessaging } = require("firebase-admin/messaging");

initializeApp();

// Same region as the Firestore database (asia-south1). Few instances: this
// only runs when an alert is created.
setGlobalOptions({ region: "asia-south1", maxInstances: 5 });

// Must match alertsChannel in lib/core/services/push_notification_service.dart.
const ANDROID_CHANNEL_ID = "smriticare_alerts";

// Error codes meaning a stored token will never work again.
const DEAD_TOKEN_CODES = new Set([
  "messaging/registration-token-not-registered",
  "messaging/invalid-registration-token",
]);

exports.sendAlertPush = onDocumentCreated("notifications/{notificationId}", async (event) => {
  const alert = event.data && event.data.data();
  if (!alert || typeof alert.recipientUid !== "string" || alert.recipientUid === "") return;

  const userRef = getFirestore().doc(`users/${alert.recipientUid}`);
  const user = await userRef.get();
  const tokens = (user.get("fcmTokens") || []).filter((t) => typeof t === "string" && t.length > 0);
  if (tokens.length === 0) {
    logger.info("No registered phones for recipient", { notificationId: event.params.notificationId });
    return;
  }

  const response = await getMessaging().sendEachForMulticast({
    tokens,
    notification: {
      title: String(alert.title || "SmritiCare").slice(0, 100),
      body: String(alert.body || "").slice(0, 300),
    },
    data: {
      type: String(alert.type || ""),
      patientId: String(alert.patientId || ""),
      notificationId: event.params.notificationId,
    },
    android: {
      priority: "high",
      notification: { channelId: ANDROID_CHANNEL_ID },
    },
  });

  // Remove tokens for uninstalled apps / reset phones so they aren't retried forever.
  const dead = [];
  response.responses.forEach((r, i) => {
    if (!r.success && r.error && DEAD_TOKEN_CODES.has(r.error.code)) dead.push(tokens[i]);
  });
  if (dead.length > 0) {
    await userRef.update({ fcmTokens: FieldValue.arrayRemove(...dead) });
  }

  logger.info("Alert push sent", {
    notificationId: event.params.notificationId,
    type: alert.type,
    sent: response.successCount,
    failed: response.failureCount,
    removedTokens: dead.length,
  });
});
