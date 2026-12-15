# SmritiCare — AI-Powered Dementia Care & Memory Assistance App

A unified Flutter Android application (with future iOS support) built by a three-member student team for elderly dementia patients, caregivers, and healthcare professionals.

> **Important Scope Notice:** Cognitive games are for daily engagement and activity performance tracking only. They do not diagnose, treat, or cure dementia.

## Documentation & Continuity Across Devices

- [master_prompt.txt](master_prompt.txt) — Complete original project specification and constraints.
- [phases.txt](phases.txt) — Phase 1 completion snapshot, architectural decisions (Drift SQLite, Firestore schema, Gemini privacy boundaries), new-device setup, and detailed checklist for Phases 2–10.

## Current Status: Phases 2–5 Code Complete (Firebase Storage deploy & device testing pending)

Phase 3 (patient module), Phase 4 (cognitive games), and Phase 5 (caregiver hub) are merged into `main`; see [phases.txt](phases.txt) for per-phase notes. Phase 2 summary:

Implemented:
- Feature-based project structure (`lib/app`, `lib/core`, `lib/features`, `lib/shared`)
- Warm, high-contrast elderly-accessible Material 3 theme + text-scaling & high-contrast controller
- Role-guarded `GoRouter` navigation
- Firebase initialization (`FirebaseBootstrap`) with Cloud Firestore offline persistence & App Check
- Role-based Firebase Authentication (`CaregiverAuthScreen`, `HealthcareAuthScreen`, `PatientUnlockScreen`: caregiver-assisted pairing stored with `FlutterSecureStorage`, then one-tap open — no PIN)
- Shared Dart models (`lib/shared/models/`) & `FirestoreUserRepository` covering all 20 Firestore collections
- Role-isolated `firestore.rules` (deployed to `dementia-77259`) and `storage.rules` (ready to deploy once Firebase Storage is enabled in Console)
- Unit & widget tests (`test/models_and_pin_test.dart`, `test/widget_test.dart` — 8/8 passing) and `flutter analyze` (0 issues)

## Getting Started on a New Device

1. Install Flutter SDK (`3.50.3+` stable), Git, and Android Studio / Android SDK.
2. Clone and install dependencies:
   ```bash
   git clone https://github.com/rakshitha-s29/Dementia.git
   cd Dementia
   flutter pub get
   ```
3. Run static analysis and tests:
   ```bash
   flutter analyze
   flutter test
   ```
4. Run the app — see **Running the App** below.

## Running the App

Every command runs from the project folder.

**First time on a machine** (`lib/firebase_options.dart` is gitignored, so each machine generates its own):
```bash
flutter pub get
dart pub global activate flutterfire_cli   # once per machine
flutterfire configure --project=dementia-77259
```

**Run it:**

| Where | Command | Notes |
|---|---|---|
| Chrome (quickest) | `flutter run -d chrome` | Opens a Chrome window. First build takes 1–2 minutes. |
| Any browser | `flutter run -d web-server --web-port 8080` | Then open http://localhost:8080. |
| Android phone / emulator | `flutter devices` then `flutter run -d <device-id>` | Needs USB debugging on, or an emulator started from Android Studio (Device Manager). Use a real phone for microphone, camera, and text-to-speech. |
| Windows desktop | `flutter run -d windows` | Not yet tested. Needs Visual Studio "Desktop development with C++". |

While it runs, press `r` in the terminal to hot-reload after code changes, `R` to restart, and `q` to quit.

**In the Claude desktop app:** `.claude/launch.json` defines `smriticare-web`, so the app can be started in the built-in browser pane without typing a command.

**Signing in:** create a caregiver account from *Caregiver → New caregiver? Create an account*, then use *Patients → Create & Link Patient Profile* to make a test patient. On the patient device, enter the setup email and passcode the caregiver hub shows; after that the phone opens with one tap. Photo and voice uploads in Memory Lane / My People need Firebase Storage enabled for `dementia-77259` (`firebase deploy --only storage`).

**Checks before pushing:**
```bash
flutter analyze
flutter test
```

## Team Git Workflow

- `main`: Protected integration branch (`lib/main.dart`, `lib/app/`, `pubspec.yaml`, Firebase config).
- Feature branches:
  - `feat/patient-module` (Member 1)
  - `feat/caregiver-healthcare-geofence` (Member 2)
  - `feat/games-ai-reports` (Member 3)
