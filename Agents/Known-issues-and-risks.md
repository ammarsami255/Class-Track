# Known Issues, Blockers, and Project Risks

This document tracks all verified bugs, missing features, native configuration gaps, security risks, assignment ambiguities, and pending human decisions across **ClassTrack**.

> **Governance Rule:** Do **not** delete unresolved entries without verified resolution evidence recorded in [`don't-edit-what.md`](./don't-edit-what.md). Update item statuses whenever root causes change.

---

## 1. Active Issues, Missing Features & Risks

### `ISSUE-01` — Resolved: All Features `01`–`15` Complete (Live Android Device Verification Pending `ANDR-01`)
- **Severity:** Low *(down from Medium)*
- **Description:** All Stitch UI/UX screens (`01`–`15`), including standardized Feature `13` (`SystemErrorCase`, `ErrorEdgeCaseViewModel`, `ErrorEdgeCaseView`, `ErrorEdgeCaseScreen`) covering all 6 recovery states (`GPS Off`, `GPS Denied`, `GPS Permanent`, `Camera Denied`, `No Internet`, `Expired`), plus upgraded Screens `11` & `12` (`watchSession` expiration, `FR6` duplicate submission guard, inline GPS/network recovery, empty-breakdown fallback), are implemented, routed, and verified across all 4 mobile viewports (`72/72` tests). Only live physical Android runtime checks (`ANDR-01`) remain.
- **Evidence:** `lib/features/error_edge_cases/*`, `lib/features/quiz/{viewmodels/location_quiz_viewmodel,views/location_quiz_screen,views/quiz_result_screen}.dart`, `test/screens_11_12_13_test.dart`, `test/viewmodels_test.dart`.
- **Current Status:** Mitigated (`ERR-01` `COMPLETED`; physical Android verification tracked under `ISSUE-10` / `ANDR-01`).

---

### `ISSUE-02` — Camera/Permission Dependencies Complete; `flutter_secure_storage` (`P8`) Optional Hardening Remaining
- **Severity:** Low *(down from High)*
- **Description:** `geolocator: ^14.1.2`, `mobile_scanner: ^7.5.1`, and `permission_handler: ^12.0.1` are configured in `pubspec.yaml`; `CAMERA` / `NSCameraUsageDescription` are declared in `AndroidManifest.xml` / `Info.plist`; and `AppProviders.create()` now injects `NativeDevicePermissionsService()`. Only `flutter_secure_storage` (`P8` hardening) and live physical Android hardware permission/camera tests remain.
- **Impact:** Profile (`02`), Scanner (`09`), Start Session (`05`), and Punch-In (`10`) bind real OS permissions in production; only physical device verification (`ANDR-01`) and optional `flutter_secure_storage` remain.
- **Evidence:** `pubspec.yaml`, `AndroidManifest.xml`, `Info.plist`, `lib/app/providers/app_providers.dart`, `lib/core/services/device_permissions_service.dart`.
- **Suggested Solution:** Verify permission dialogs on physical Android (`ANDR-01`) and decide on `flutter_secure_storage` for `SECU-01`.
- **Current Status:** Mitigated (`NATV-01`/`NATV-02` complete; physical hardware check pending `ANDR-01`).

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

### `ISSUE-04` — Mock GPS (`Position.isMocked`) Student & Teacher Enforcement (`P8`)
- **Severity:** Medium (`P8` Mandatory Risk)
- **Description:** `GeolocatorLocationService.getCurrentLocation()` rejects `position.isMocked` across Teacher Session Start (`05`), Student Mode 1 Punch-In (`10`), and Student Mode 2 Location Quiz (`11`). However, server-side Cloud Functions still cannot re-verify client-submitted coordinates under Spark plan (`ISSUE-03`).
- **Impact:** Client-side mock GPS defense (`P8`) is complete across all location screens (`05`, `10`, `11`); backend verification depends on `DEC-01` Spark vs Blaze.
- **Evidence:** `lib/core/services/location_service.dart`, `lib/features/attendance/viewmodels/{start_session,mode_1_punch_in}_viewmodel.dart`, `lib/features/quiz/viewmodels/location_quiz_viewmodel.dart`.
- **Suggested Solution:** Document both client `isMocked` check and Blaze/Spark tradeoff in `R7`/`R8`.
- **Current Status:** Mitigated on Client (`05`, `10`, `11` wired; server verification subject to `DEC-01`).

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

### `ISSUE-07` — Explicit & Implicit Animations (`P5`) Implemented; FPS Benchmarking Pending (`M3`)
- **Severity:** Low *(Pass `P5` complete; Merit `M3` benchmark pending)*
- **Description:** Pass Criterion `P5` is now satisfied: explicit `AnimationController` + `Tween<double>` + `SingleTickerProviderStateMixin` + `dispose()` drives the `176×176` circular countdown ring in `Mode1LocationPunchInScreen` (`10`), alongside implicit `AnimatedContainer` and `AnimatedSwitcher` animations (`01`, `05`, `06`, `08`, `09`, `10`). DevTools FPS/jank measurement (`M3` / `R4`) remains to be captured on physical Android (`PERF-01`).
- **Evidence:** `lib/features/attendance/views/mode_1_location_punch_in_screen.dart`, `test/screens_08_09_10_test.dart`.
- **Current Status:** Mitigated / Implemented (`P5` Pass complete; `M3` benchmark pending).

---

### `ISSUE-08` — On-Device ML Kit AI Capability (`P6`) Implemented; Physical Camera Benchmark Pending
- **Severity:** Low *(Pass `P6` complete; hardware scan & latency log pending `ANDR-01`/`PERF-01`)*
- **Description:** `QrCodeScannerScreen` (`09`) now integrates on-device Google ML Kit barcode scanning (`mobile_scanner: ^7.5.1`) + `QrScannerViewModel`, parsing plain `CT-XXXX` and URL join payloads cleanly and tested with widget hooks/ViewModel fakes. Live camera autofocus scan & 10-run latency profiling (`R4`/`R5`) await physical Android hardware (`ANDR-01`).
- **Evidence:** `pubspec.yaml`, `lib/features/qr_scanner/*`, `test/screens_08_09_10_test.dart`, `test/viewmodels_test.dart`.
- **Current Status:** Mitigated / Implemented (`P6` Pass complete; `ANDR-01` / `PERF-01` pending).

---

### `ISSUE-09` — Automated Test Coverage Percentage Pending (`M4`)
- **Severity:** Medium *(Pass `P7` complete; Merit `M4` coverage report pending)*
- **Description:** All `P7` Pass test requirements and AI Essay Grading tests are now met and passing (`89/89` Flutter tests across all 8 `test/*.dart` files + `12/12` Node.js worker tests in `backend/ai-grading/test/*.test.js`), covering rubric approval & versioning (`06`), `SubmissionReviewViewModel` criterion overrides/approval/immutability (`07`), student unapproved-mark isolation (`12`), centralized real-time GPS off/on monitoring, role-mismatch auth, exact-radius boundary `isWithinRadius(50, 50)`, history ViewModels, and all 4 mobile widths (`360/375/390/430`). Running `flutter test --coverage` for `M4` / `R8` remains.
- **Evidence:** `test/*.dart` (`89/89` passing), `backend/ai-grading/test/*.test.js` (`12/12` passing).
- **Current Status:** Mitigated (`P7` complete; `--coverage` percentage generation pending).

---

### `ISSUE-10` — Host Android Emulator (`Pixel_9`) Incompatible ARM System Image
- **Severity:** High (Verification Blocker)
- **Description:** The host machine's configured `Pixel_9` AVD uses an ARM system image unsupported on x64 QEMU2. An attached physical Xiaomi Android 15 device (`24117RN76G` / `tgfqdezl6hr4ditg`) accepted `adb install -r build\app\outputs\flutter-apk\app-debug.apk` and launched `edu.nctu.classtrack/.MainActivity` cleanly (`screencap` verified Teacher Classes Home), **but Xiaomi HyperOS denies `INJECT_EVENTS` and `WRITE_SECURE_SETTINGS` over standard USB ADB, so automated agent execution of physical quick-settings GPS toggles (Tests 1–5) on the device could not be completed without manual user interaction.** All `81/81` offline/widget tests (including simulated real-time GPS status stream & foreground resume tests) and `Web` deployment passed.
- **Impact:** Live native Android GPS, camera preview, ML Kit, and `permission_handler` behaviors remain unverified on Android hardware; final Android app screenshots for `R1`–`R10` require a working Android device/emulator.
- **Evidence:** Prior Android build/emulator verification check (`Pixel_9` ARM vs x64 host).
- **Suggested Solution:** Install an x86_64 Google APIs Android emulator image via Android Studio / `sdkmanager` or connect a physical Android device via USB `adb` for `ANDR-01`.
- **Current Status:** `BLOCKED`.

---

### `ISSUE-11` — Resolved Design Alignment: `07_live_attendance_dashboard` Quiz Results Tab vs `FR8`
- **Severity:** Low *(Mitigated in `07`)*
- **Description:** Assignment `FR8` (PDF p. 3) states `"Teacher dashboard shows the attendance list in real time (stream) and quiz results after the session closes"`, whereas Stitch `07_live_attendance_dashboard/code.html` displays both `Attendance` and `Quiz Results` tabs. `LiveAttendanceDashboardScreen` keeps both Stitch tabs visible while locking the full quiz score breakdown until the session closes/expires (with a 1-tap `End Session & View Results` action).
- **Impact:** Preserves both `FR8` compliance and Stitch `07` visual structure.
- **Evidence:** `lib/features/attendance/views/live_attendance_dashboard_screen.dart`, `lib/features/attendance/viewmodels/live_dashboard_viewmodel.dart`.
- **Suggested Solution:** Adjust gating only if course instructor requests live score preview prior to session close.
- **Current Status:** Mitigated / Implemented (`FR8` lock + Stitch tab structure).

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
- **Impact:** Time risk across remaining Stitch screens (`07`, `08`, `09`, `10`, `13`), camera/QR integration, Mode 1 tests, performance benchmarks, report, and handwritten work.
- **Evidence:** `Assign-pdf/Mobile Programming II Assignment 2 2026.pdf` (pp. 1, 4–6).
- **Suggested Solution:** Prioritize Pass completeness (`07`–`13`, `P5` explicit controller, `P6` ML Kit QR, `P7`, `P8`) strictly before optimization/optional Cloud AI work.
- **Current Status:** Active Schedule Risk.

---

### `ISSUE-15` — Local Node.js AI Grading Worker Operational Dependency
- **Severity:** Medium
- **Description:** Because Firebase project `class-track-13e3a` runs on the **Spark plan (`Billing Enabled: No`)**, Cloud Functions cannot be deployed. The AI Essay Grading Worker (`backend/ai-grading/`) runs locally via `npm start` using Firebase Admin SDK (`class-track-13e3a-firebase-adminsdk-*.json` auto-detected) and Google Gemini (`gemini-3.5-flash-lite` with automatic fallback to `gemini-3.1-flash-lite`, `gemini-flash-lite-latest`, and `gemini-3.1-flash-lite-preview` on `503`/`429` spikes). Both `.env` and the Firebase Admin JSON are `.gitignore`-excluded. While the local worker is offline, pending Essay grading jobs and rubric suggestion requests remain queued safely in Firestore (`ai_grading_jobs`, `rubric_suggestion_requests`) and resume on restart.
- **Impact:** Automatic AI essay evaluation and live Gemini suggestions pause whenever `npm start` is not running locally; Essay questions without an approved Rubric cleanly fall back to manual grading (`NO_APPROVED_RUBRIC` -> `Manual grading · No rubric attached`).
- **Evidence:** `backend/ai-grading/README.md`, `backend/ai-grading/src/{index,worker,providers/geminiProvider}.js`, `.gitignore`, `12/12` `npm test`, `89/89` `flutter test --no-pub`.
- **Suggested Solution:** Keep `npm start` running locally inside `backend/ai-grading/` during demonstrations, and click **Approve Rubric (vN)** in Quiz Editor before saving Essay questions meant for AI grading.
- **Current Status:** Operational Dependency (Live Credentials Configured & Verified Locally).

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
