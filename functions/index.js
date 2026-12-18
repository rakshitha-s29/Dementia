// SmritiCare Cloud Functions.
//
// sendAlertPush: whenever the app writes a document to `notifications`
// (safe-zone exit/return, missed activity, help request, appointment change),
// push it to every phone the recipient has registered in users/{uid}.fcmTokens.
// The in-app alert inbox keeps working even if this function is not deployed.
//
// resetPatientPasscode: a linked caregiver gives the patient a new passcode
// (memorable "Word-Word-NN" unless they typed one) and the details are saved
// to patientLogins/{patientId} for linked caregivers to look up.
//
// synthesizeSpeech: reads text aloud with Google Cloud Text-to-Speech, for
// languages the phone or browser has no voice for (Kannada on most computers).
// Needs the Cloud Text-to-Speech API turned on for the project.

const { onDocumentCreated } = require("firebase-functions/v2/firestore");
const { onCall, HttpsError } = require("firebase-functions/v2/https");
const { setGlobalOptions, logger } = require("firebase-functions/v2");
const { initializeApp, applicationDefault } = require("firebase-admin/app");
const { getAuth } = require("firebase-admin/auth");
const { randomInt } = require("node:crypto");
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

// Keep in step with MemorableCredentials.words in
// lib/features/authentication/services/memorable_credentials.dart.
const PASSCODE_WORDS = [
  "Apple", "Banana", "Mango", "Lotus", "Tiger", "River", "Garden", "Sunny",
  "Coffee", "Rose", "Lemon", "Cloud", "Peacock", "Temple", "Silver", "Golden",
  "Happy", "Orange", "Mint", "Pearl", "Candle", "Rainbow", "Morning", "Honey",
  "Jasmine", "Coconut", "Parrot", "Kite", "Breeze", "Ocean", "Forest", "Meadow",
  "Sparrow", "Maple", "Cherry", "Olive", "Ruby", "Amber", "Coral", "Daisy",
  "Tulip", "Willow", "Pepper", "Ginger", "Cotton", "Velvet", "Marble", "Harbor",
  "Lantern", "Pebble", "Saffron", "Monsoon", "Valley", "Hill", "Star", "Moon",
  "Lake", "Bridge", "Island", "Melody", "Window", "Basket", "Button", "Feather",
];

function memorablePasscode() {
  const first = randomInt(PASSCODE_WORDS.length);
  let second = randomInt(PASSCODE_WORDS.length - 1);
  if (second >= first) second++;
  return `${PASSCODE_WORDS[first]}-${PASSCODE_WORDS[second]}-${randomInt(10, 100)}`;
}

exports.resetPatientPasscode = onCall(async (request) => {
  const uid = request.auth && request.auth.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Sign in as the caregiver first.");

  const { patientId, passcode: typed } = request.data || {};
  if (typeof patientId !== "string" || !/^[A-Za-z0-9_-]{1,128}$/.test(patientId)) {
    throw new HttpsError("invalid-argument", "Unknown patient.");
  }
  let passcode = memorablePasscode();
  if (typed !== undefined && typed !== null) {
    if (typeof typed !== "string" || typed.trim().length < 6 || typed.trim().length > 64) {
      throw new HttpsError("invalid-argument", "The passcode must be 6 to 64 characters long.");
    }
    passcode = typed.trim();
  }

  const db = getFirestore();
  const patient = await db.doc(`patients/${patientId}`).get();
  if (!patient.exists) throw new HttpsError("failed-precondition", "This patient profile no longer exists.");
  const caregivers = patient.get("caregiverUids") || [];
  if (!caregivers.includes(uid)) {
    throw new HttpsError("permission-denied", "Only a caregiver linked to this patient can reset the passcode.");
  }
  const patientUid = patient.get("patientUid");
  if (typeof patientUid !== "string" || patientUid === "") {
    throw new HttpsError("failed-precondition", "This patient has no sign-in account.");
  }

  const auth = getAuth();
  await auth.updateUser(patientUid, { password: passcode });
  const user = await auth.getUser(patientUid);
  const email = user.email || "";
  await db.doc(`patientLogins/${patientId}`).set({
    patientId,
    email,
    passcode,
    updatedAt: FieldValue.serverTimestamp(),
    updatedByUid: uid,
  });
  logger.info("Patient passcode reset", { patientId, by: uid });
  return { email, passcode };
});

const TTS_ENDPOINT = "https://texttospeech.googleapis.com/v1/text:synthesize";

exports.synthesizeSpeech = onCall(async (request) => {
  if (!request.auth) throw new HttpsError("unauthenticated", "Sign in first.");
  const { text, languageCode } = request.data || {};
  if (typeof text !== "string" || text.trim() === "" || text.length > 1500) {
    throw new HttpsError("invalid-argument", "Text must be 1 to 1500 characters.");
  }
  if (typeof languageCode !== "string" || !/^[a-z]{2,3}(-[A-Z]{2})?$/.test(languageCode)) {
    throw new HttpsError("invalid-argument", "Unknown language.");
  }

  const { access_token: token } = await applicationDefault().getAccessToken();
  const response = await fetch(TTS_ENDPOINT, {
    method: "POST",
    headers: { "Authorization": `Bearer ${token}`, "Content-Type": "application/json" },
    body: JSON.stringify({
      input: { text: text.trim() },
      voice: { languageCode, ssmlGender: "FEMALE" },
      // A little slower than normal: calm and clear for older listeners.
      audioConfig: { audioEncoding: "MP3", speakingRate: 0.85 },
    }),
  });
  if (!response.ok) {
    const detail = await response.text();
    logger.error("Text-to-Speech failed", { status: response.status, languageCode, detail: detail.slice(0, 500) });
    if (response.status === 403) {
      throw new HttpsError("failed-precondition", "Cloud Text-to-Speech API is not enabled for this project.");
    }
    if (response.status === 400) throw new HttpsError("invalid-argument", `No voice for ${languageCode}.`);
    throw new HttpsError("unavailable", "Speech service is busy. Try again.");
  }
  const { audioContent } = await response.json();
  return { audio: audioContent, mimeType: "audio/mpeg" };
});

// caregiverAssistant: the caregiver's AI chat (see assistant.js).
exports.caregiverAssistant = require("./assistant").caregiverAssistant;
