# SmritiCare — AI-Powered Dementia Care & Memory Assistance App

A unified Flutter Android application (with future iOS support) built by a three-member student team for elderly dementia patients, caregivers, and healthcare professionals.

> **Important Scope Notice:** Cognitive games are for daily engagement and activity performance tracking only. They do not diagnose, treat, or cure dementia.

## Documentation & Continuity Across Devices

- [master_prompt.txt](master_prompt.txt) — Complete original project specification and constraints.
- [phases.txt](phases.txt) — Phase 1 completion snapshot, architectural decisions (Drift SQLite, Firestore schema, Gemini privacy boundaries), new-device setup, and detailed checklist for Phases 2–10.

## Current Status: Phase 1 (Foundation)

Implemented:
- Feature-based project structure (`lib/app`, `lib/core`, `lib/features`, `lib/shared`)
- Warm, high-contrast elderly-accessible Material 3 theme + text-scaling & high-contrast controller
- Role-guarded `GoRouter` navigation
- Three role-based dashboard shells (Patient 8-tile home, Caregiver Hub, Healthcare Portal)
- Phase 1 widget tests (`test/widget_test.dart` — 3/3 passing)
- Verified `flutter analyze` (0 issues), `flutter test`, and Chrome web build (`Flutter 3.50.3` / `Dart 3.14.3`)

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
4. Run on Chrome or an Android emulator/device:
   ```bash
   flutter run -d chrome
   flutter run
   ```

## Team Git Workflow

- `main`: Protected integration branch (`lib/main.dart`, `lib/app/`, `pubspec.yaml`, Firebase config).
- Feature branches:
  - `feat/patient-module` (Member 1)
  - `feat/caregiver-healthcare-geofence` (Member 2)
  - `feat/games-ai-reports` (Member 3)
