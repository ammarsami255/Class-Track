# Known Issues, Blockers, and Project Risks

This document tracks all verified bugs, missing features, native configuration gaps, security risks, assignment ambiguities, and pending human decisions across **ClassTrack**.

> **Governance Rule:** Do **not** delete unresolved entries without verified resolution evidence recorded in [`don't-edit-what.md`](./don't-edit-what.md). Update item statuses whenever root causes change.

---

## 1. Active Issues, Missing Features & Risks

### `ISSUE-01` — Features `05`–`13` Presentation Layer & Student Workspace Missing
- **Severity:** Critical
- **Description:** Stitch features `05`–`13` have no ViewModels or UI screens in `lib/features/`, and `AppRouter` currently routes signed-in students directly to `AppRoutes.profile` (`lib/app/router/app_router.dart`). Feature `04` `Launch Session` opens an informational dialog instead of launching `05_start_attendance_session`.
- **Impact:** Core attendance sessions, GPS check-in, 5-MCQ quizzes, live dashboard, QR scanning, and error recovery cannot be executed end-to-end.
- **Evidence:** `lib/app/router/app_router.dart` (`lines 31–38`), absence of Views/ViewModels under `lib/features/attendance/`, `lib/features/quiz/`, `lib/features/student_classes/`, and `lib/features/qr_scanner/`.
- **Suggested Solution:** Follow the dependency-aware implementation order in [`Tasks-and-progress.md`](./Tasks-and-progress.md) (`NATV-01/02` -> `QUIZ-01`/`SESS-01`/`DASH-01` + `STUD-01`/`SCAN-01`/`PUNCH-01`/`M2QZ-01`/`QRES-01`/`ERR-01`).
- **Current Status:** Open (`NOT STARTED`).

---

### `ISSUE-02` — Missing Native GPS / Camera Dependencies, Permissions & Real Permission Service
- **Severity:** Critical
- **Description:** `pubspec.yaml` lacks `geolocator`, `permission_handler`, a QR/ML Kit plugin, and `flutter_secure_storage`. Neither `android/app/src/main/AndroidManifest.xml` (`ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION`, `CAMERA`, `INTERNET`) nor `ios/Runner/Info.plist` (`NSLocationWhenInUseUsageDescription`, `NSCameraUsageDescription`) declares required permissions. Furthermore, `AppProviders.create()` injects `MockDevicePermissionsService()` in production (`lib/app/providers/app_providers.dart`).
- **Impact:** Profile screen always reports mocked `GRANTED` badges; Mode 1, Mode 2, Start Session, QR Scanner, and Permission Denied recovery flows (`13`) cannot function on physical Android/iOS hardware.
- **Evidence:** `pubspec.yaml`, `android/app/src/main/AndroidManifest.xml`, `ios/Runner/Info.plist`, `lib/app/providers/app_providers.dart` (`lines 50–51`), `lib/core/services/device_permissions_service.dart`.
- **Suggested Solution:** Execute tasks `NATV-01` & `NATV-02` first, following least-privilege permissions (`NFR2`, `NFR3`) and exact Geolocator permission sequence (`Task No.02 Q10`).
- **Current Status:** Open (`NOT STARTED`).

---

### `ISSUE-03` — Spark Plan Blocks Cloud Functions: Client Distance, Client Quiz Grading & Clock Skew (`P8` / `FR7` / `NFR2`)
- **Severity:** Critical
- **Description:** Live Firebase project `class-track-13e3a` has `Billing Enabled: No` (Spark plan), so no Cloud Functions exist. Consequently:
  1. `FirestoreAttendanceRepository.submitAttendanceRecord()` calculates Haversine distance (`GeoPointData.distanceMetersTo`) on the client and sends `status: present | rejected` + `distance`.
  2. `FirestoreQuizRepository.submitQuizAnswers()` fetches `questions` containing `correctOptionIndex` to compute `score` on the client (`FR7`/`P8` tampering risk).
  3. `FirestoreAttendanceRepository.startSession()` sets `startTime` using `FieldValue.serverTimestamp()` while setting `expiryTime` using client `DateTime.now().add(duration)`, creating a clock-skew vulnerability.
- **Impact:** A compromised client could extract quiz answers before submitting or manipulate local coordinates/client timestamps (`P8` client-only validation risk). Note: `firestore.rules` still enforces session status, server `request.time <= expiryTime`, enrollment existence, deterministic single submission, and `distance <= allowedRadius` for `present`.
- **Evidence:** Live `class-track-13e3a` config (`Billing Enabled: No`), `lib/features/attendance/repositories/firestore_attendance_repository.dart`, `lib/features/quiz/repositories/firestore_quiz_repository.dart`, `firestore.rules`.
- **Suggested Solution:** Decide (`DEC-01`): either upgrade `class-track-13e3a` to Blaze and deploy Cloud Functions for trusted session timing, server-side Haversine validation, and quiz grading (`answer_key` isolation), **OR** keep Spark + rules hardening, mitigate clock skew by computing/syncing offset, and document Spark-tier constraints explicitly in `R7`/`R8`/`R9`.
- **Current Status:** `BLOCKED` pending `DEC-01`.

---

### `ISSUE-04` — No Mock GPS (`Position.isMocked`) Detection
- **Severity:** High (`P8` Mandatory Risk)
- **Description:** Neither location acquisition nor submission checks `Position.isMocked` (Android mock location detection) or rejects mocked coordinates.
- **Impact:** Direct failure against `P8` requirement to address fake/mock GPS location risks.
- **Evidence:** No `geolocator` service exists in `lib/`.
- **Suggested Solution:** Implement `LocationService` (`NATV-02`) checking `position.isMocked` and rejecting mock locations with an explicit warning before attendance submission.
- **Current Status:** Open (`NOT STARTED`).

---

### `ISSUE-05` — Self-Selected Teacher Role During Sign-Up
- **Severity:** Medium
- **Description:** Sign-Up (`01_authentication`) and `firestore.rules` allow newly registering users to select `'teacher'` or `'student'` for `users/{uid}.role` (role updates afterward are blocked by `firestore.rules`).
- **Impact:** Without institutional verification or teacher invite codes, any student registering a fresh email can obtain Teacher privileges (`Q8` AuthZ).
- **Evidence:** `01_authentication/code.html`, `firestore.rules`, live `users` docs in `class-track-13e3a`.
- **Suggested Solution:** Keep `01_authentication` role selector matching Stitch while documenting the risk in `P8`/`R7`, or add optional teacher invite verification/admin provisioning if approved.
- **Current Status:** Open (Accepted/Needs policy review).

---

### `ISSUE-06` — GCP API Key Restrictions & Release Network Config Unverified
- **Severity:** High (`P8` / `NFR2`)
- **Description:** `lib/firebase_options.dart` holds public FlutterFire client configuration keys, and `android/app/src/main/AndroidManifest.xml` has no explicit network security verification yet. Google Cloud Console API key restrictions (Android SHA-1/package name, iOS bundle ID, HTTP referrer restrictions) are **`Not verified – requires further investigation`**. Also ensure no Cloud AI secret key or `.env` asset is ever bundled in Flutter if `P6` Option B is used.
- **Impact:** Required evidence for `P8`/`R7` API-key protection and `NFR2`.
- **Evidence:** `lib/firebase_options.dart`, `android/app/src/main/AndroidManifest.xml`, Assignment PDF pp. 3–4.
- **Suggested Solution:** Audit GCP Credentials API key restrictions before final submission, verify Android `usesCleartextTraffic` is false, and keep any Cloud AI secret key strictly on a secure backend.
- **Current Status:** Open (`Requires further investigation`).

---

### `ISSUE-07` — Missing Required Explicit & Second Implicit Animations (`P5`)
- **Severity:** High (Pass Criterion `P5` + `R2`)
- **Description:** Only one implicit animation (`AnimatedContainer` in `lib/features/authentication/views/authentication_screen.dart`) exists currently. Assignment `P5` requires **at least 2 implicit animations** and **at least 1 explicit `AnimationController` + `Tween` + `vsync` + `dispose()`**.
- **Impact:** Missing `P5` blocks Pass `R2` AND automatically blocks Merit `M3` (`R4`) per PDF page 5 gating rule.
- **Evidence:** `lib/features/authentication/views/authentication_screen.dart`; absence of `10_mode_1_location_punch_in` countdown ring (`AnimationController`).
- **Suggested Solution:** Implement explicit `AnimationController` + `Tween` circular `120s -> 0s` countdown ring and `AnimatedSwitcher` state banner inside `10_mode_1_location_punch_in` (`PUNCH-01`), adhering to `AppDurations`/`AppCurves` and disposing controllers safely.
- **Current Status:** Open (`NOT STARTED`).

---

### `ISSUE-08` — AI Capability (`P6`) Not Implemented
- **Severity:** High (Pass Criterion `P6` + `R3`)
- **Description:** Neither On-Device ML Kit (`09_qr_code_scanner` barcode scanning or Quiz OCR) nor Cloud AI 5-question generator is implemented yet. Stitch `09` specifies Google ML Kit QR detection; Stitch `06_quiz_editor` has no AI/OCR trigger.
- **Impact:** Missing `P6` blocks Pass `R3` and Merit/Distinction `M3`/`D3` (`R4`/`R5`).
- **Evidence:** `pubspec.yaml`, `stitch_classtrack_mobile_app_ui_ux_design/09_qr_code_scanner/code.html`, `06_quiz_editor/code.html`.
- **Suggested Solution:** Confirm `DEC-01` (`P6`) and implement `SCAN-01` (ML Kit QR scanner in `09`) matching Stitch design; add Cloud AI in `06` only if approved.
- **Current Status:** Open (`NOT STARTED`).

---

### `ISSUE-09` — Automated Test Gaps & Missing Coverage Metrics (`P7`, `M4`)
- **Severity:** High (Pass Criterion `P7` + `M4`)
- **Description:** Existing tests (`test/widget_test.dart`, `test/viewmodels_test.dart`, `test/mobile_validation_test.dart` — 12 test blocks passing) validate Features `01`–`04` and responsive widths (`360/375/390/430`), but do NOT yet cover:
  - Standalone `>=8` pure unit tests including explicit boundary `isWithinRadius(distance == radius)` (`Task 02 Q12`), 120s session expiry, single-record-per-student guard, quiz scoring `0..5`, and Attendance/Quiz ViewModels with fake repos.
  - `>=4` screen widget tests covering Mode 1 (`"Outside allowed area"` on rejection) and Mode 2 (`Submit` disabled until 5/5 questions answered).
  - `flutter test --coverage` execution (`M4` / `R8`).
- **Impact:** Incomplete `P7` blocks `R6` AND blocks Merit/Distinction `M4`/`D4` (`R8`/`R9`).
- **Evidence:** `test/viewmodels_test.dart`, `test/mobile_validation_test.dart`.
- **Suggested Solution:** Execute `TEST-01` cleanly as Features `05`–`12` are built, avoiding any shared/hacky test shortcuts.
- **Current Status:** Open (`NOT STARTED`).

---

### `ISSUE-10` — Host Android Emulator (`Pixel_9`) Incompatible ARM System Image
- **Severity:** High (Verification Blocker)
- **Description:** The host machine's configured `Pixel_9` AVD uses an ARM system image unsupported on x64 QEMU2. Consequently, `flutter build apk --debug` succeeded earlier, **but live runtime verification of the Flutter app has only been executed in widget tests and Chrome web build — never on a live Android emulator or hardware phone.**
- **Impact:** Live native Android GPS, camera preview, ML Kit, and `permission_handler` behaviors remain unverified on Android hardware; final Android app screenshots for `R1`–`R10` require a working Android device/emulator.
- **Evidence:** Prior Android build/emulator verification check (`Pixel_9` ARM vs x64 host).
- **Suggested Solution:** Install an x86_64 Google APIs Android emulator image via Android Studio / `sdkmanager` or connect a physical Android device via USB `adb` for `ANDR-01`.
- **Current Status:** `BLOCKED`.

---

### `ISSUE-11` — Ambiguity: `07_live_attendance_dashboard` Quiz Results Tab vs `FR8`
- **Severity:** Medium
- **Description:** Assignment `FR8` (PDF p. 3) states `"Teacher dashboard shows the attendance list in real time (stream) and quiz results after the session closes"`, whereas Stitch `07_live_attendance_dashboard/code.html` displays both `Attendance` and `Quiz Results` tabs when the session status pill says `SESSION ACTIVE`.
- **Impact:** Implementing `Quiz Results` open live vs gated until session closure directly impacts Stitch fidelity vs literal `FR8` interpretation.
- **Evidence:** `Assign-pdf/Mobile Programming II Assignment 2 2026.pdf` (p. 3), `stitch_classtrack_mobile_app_ui_ux_design/07_live_attendance_dashboard/code.html`.
- **Suggested Solution:** Request human confirmation (`DEC-01`): e.g. keep tab visible per Stitch while either displaying pending lock state until `status == closed` OR allowing live updates while highlighting `FR8` post-close summary.
- **Current Status:** Open (`BLOCKED` on `DEC-01`).

---

### `ISSUE-12` — Unspecified GPS Accuracy Tolerance Policy (`Task No.02 Q11`)
- **Severity:** Medium
- **Description:** `Task No.02 Q11` (PDF p. 6) asks how to handle `distance = 47m`, `radius = 50m`, `GPS accuracy = ±30m` (true position up to `77m`). Current `FirestoreAttendanceRepository.submitAttendanceRecord()` uses strict `distance <= session.allowedRadius` without rejecting poor accuracy (`accuracy > threshold`) or storing `accuracyMeters`.
- **Impact:** Indoor/poor-GPS punch-ins could pass or produce unreliable boundary behavior.
- **Evidence:** `lib/features/attendance/repositories/firestore_attendance_repository.dart` (`lines 149–153`), PDF p. 6.
- **Suggested Solution:** Confirm (`DEC-01`) whether to retain strict `distance <= allowedRadius` (matching `Q12` boundary test) while recording `accuracy` and warning/rejecting when GPS accuracy exceeds a threshold (e.g. `> 25m` or `> 30m`).
- **Current Status:** Open (`BLOCKED` on `DEC-01`).

---

### `ISSUE-13` — Minor Documentation/Asset Path Mismatches
- **Severity:** Low
- **Description:**
  1. Assignment prompt text refers to `Assig-pdf/`, whereas the actual workspace directory is `D:\Mobile_Assign\Assign-pdf\`.
  2. `classtrack_nctu_design_system.md` references `components/*.html` files that do not exist separately; components are inline in `*/code.html` with `data-component-id` attributes.
- **Impact:** Prevents confusion for agents searching paths literally.
- **Evidence:** Workspace root inspection + `stitch_classtrack_mobile_app_ui_ux_design/`.
- **Suggested Solution:** Documented clearly across `Agents/*.md`; do **not** rename `Assign-pdf/` without approval.
- **Current Status:** Mitigated / Documented.

---

### `ISSUE-14` — Academic Submission Deadline & Merit/Distinction Gating (`20-12-2026`)
- **Severity:** High
- **Description:** Assignment hand-in date is `20-12-2026` (4 days from discovery date `16-12-2026`). Report outputs `R1`–`R10` require live screenshots displaying the student's real Name/ID, demo video, and all Pass items (`P5`–`P8`) before Merit (`M3`, `M4`) or Distinction (`D3`, `D4`) are graded, plus handwritten paper answers for `Task No.02` (`Q1`–`Q16`, <=12 lines each).
- **Impact:** Time risk across 9 remaining Stitch screens, native integrations, tests, performance benchmarks, report, and handwritten work.
- **Evidence:** `Assign-pdf/Mobile Programming II Assignment 2 2026.pdf` (pp. 1, 4–6).
- **Suggested Solution:** Prioritize Pass completeness (`05`–`13`, `P5`, `P6` ML Kit QR, `P7`, `P8`) strictly before optimization/optional Cloud AI work.
- **Current Status:** Active Schedule Risk.

---

## 2. Decisions Requiring Human Approval (`DEC-01`)

| ID | Decision Topic | Options | Recommended Path (`Recommendation – not an explicit assignment requirement`) | Why Approval Is Needed |
|---|---|---|---|---|
| **D1** | **Backend Security & Cloud Functions (`class-track-13e3a`)** | (A) Upgrade `class-track-13e3a` to **Blaze** and deploy Cloud Functions for server time, GPS Haversine validation & quiz grading (`correctOptionIndex` hidden).<br>(B) Stay on **Spark** with `firestore.rules` + client calculation and document Spark limitations in `R7`/`R8`/`R9`. | **(A)** if billing upgrade is acceptable for full `FR7`/`P8` anti-tampering; **(B)** only if Blaze is unavailable for the university project. | Billing plan change & backend architecture ownership. |
| **D2** | **`P6` AI Capability Selection** | (A) On-device **ML Kit Barcode Scanning** (`09_qr_code_scanner`, already in Stitch).<br>(B) **Cloud AI** 5-question generator (`06_quiz_editor`, requires backend proxy + extra UI).<br>(C) **Both**. | **(A)** ML Kit QR scanning in `09` first (matches existing Stitch `09` spec directly and avoids unapproved `06` redesign or backend key risk); optionally add (B) if Blaze proxy is enabled. | Extending `06_quiz_editor` adds UI elements not in `06/code.html` and may need external AI API setup. |
| **D3** | **Stitch `07` vs `FR8` Live Quiz Results Visibility** | (A) Lock/blur Quiz Results tab with a message until session closes (`FR8` literal compliance).<br>(B) Stream partial quiz metrics live during active session matching Stitch `07` preview. | **(A)** keep `Quiz Results` tab matching Stitch `07` layout while unlocking full breakdown once session expires/closes (preserves both `FR8` and Stitch layout). | Reconciles Stitch visual mockup with literal PDF `FR8` rule. |
| **D4** | **GPS Accuracy & Boundary Handling (`Q11`)** | (A) Strict `distance <= allowedRadius` + record accuracy & warn/reject if accuracy exceeds max threshold (e.g. `>30m`).<br>(B) Require `distance + accuracy <= allowedRadius`. | **(A)** preserves `isWithinRadius(distance == radius)` boundary check (`P7`/`Q12`) while guarding unreliable GPS fixes (`Q11`). | Affects real-world classroom indoor GPS pass/fail rate. |
| **D5** | **Android Runtime Target (`ANDR-01`)** | (A) Create an **x86_64** Google APIs AVD.<br>(B) Test via a **physical Android device** over USB (`adb`). | **(B)** Physical Android device (also tests real GPS & Camera/ML Kit without emulation). | Needed for real Android testing, permissions, GPS, Camera, and report screenshots. |
| **D6** | **Teacher Self-Registration Policy** | (A) Keep open Sign-Up role selector matching `01_authentication`.<br>(B) Gate Teacher sign-up with a department code / admin approval. | **(A)** for university demo usability while explicitly documenting role-escalation mitigation in `R7`/`R8`. | Impacts grading/demo usability vs `P8` security model. |
