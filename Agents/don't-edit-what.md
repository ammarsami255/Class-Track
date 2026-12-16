# Agent Change Control & Documentation Ownership (`don't-edit-what.md`)

> **CRITICAL GOVERNANCE FILE:** Every AI agent MUST read this file second (immediately after [`README.md`](./README.md)) and follow both the **Before Editing** and **After Editing** workflows before touching any code, Firebase config, or `Agents/*.md` file.

---

## 1. Documentation Editing Rules

### What Agents ARE Allowed to Modify
- **Add** new verified technical details, implementation notes, or newly discovered requirements.
- **Update** task statuses in [`Tasks-and-progress.md`](./Tasks-and-progress.md) and implementation status in [`What-we-did-and-what-we-supposed-to-do.md`](./What-we-did-and-what-we-supposed-to-do.md).
- **Mark completed** requirements and tasks ONLY after executing verification checks and citing concrete file paths and test/runtime results.
- **Add** newly discovered bugs, risks, dependency conflicts, or blockers in [`Known-issues-and-risks.md`](./Known-issues-and-risks.md).
- **Update** screen-to-code mappings in [`UI-UX-design-and-screen-mapping.md`](./UI-UX-design-and-screen-mapping.md) when a Stitch screen is implemented in Flutter.
- **Replace** provisional or proposed details with verified implementation details while documenting why the previous proposal changed.
- **Remove** genuinely obsolete notes ONLY when verified obsolete, not referenced elsewhere, and recorded in the Change Log.

### What Agents MUST NOT Do
- **Do NOT repeat** work already marked `COMPLETED` in the Completed Work Registry unless fixing a verified bug, regression, or missing assignment criterion.
- **Do NOT delete** mandatory assignment requirements (`FR1`–`FR9`, `NFR1`–`NFR4`, `P5`–`P8`, `M3`–`M4`, `D3`–`D4`, `R1`–`R10`, `Task No.02`) after implementation.
- **Do NOT delete** unresolved issues or blockers in `Known-issues-and-risks.md` without verified resolution evidence.
- **Do NOT modify** another agent's completed work or confirmed architectural/database/design decisions without checking dependencies and getting owner/human approval.
- **Do NOT rewrite** unrelated sections of shared Markdown files or condense existing detailed specs into shorter summaries that lose requirement IDs, page numbers, or field names.
- **Do NOT rename** files inside `Agents/` or alter the documentation structure without explicit coordination.
- **Do NOT mark** planned or partially written code as `COMPLETED` without runtime/test verification.

---

## 2. Change Classification

Every modification to any `Agents/*.md` file MUST use one of these change types in the Change Log:

| Change Type | Meaning |
|---|---|
| `ADD` | New verified information or a new documentation section was added. |
| `UPDATE` | Existing information was modified or corrected with verified facts. |
| `REMOVE` | Genuinely obsolete or incorrect information was removed (with documented justification). |
| `REPLACE` | A prior proposal or implementation detail was replaced with a verified alternative while preserving decision history. |
| `COMPLETE` | A requirement or task was fully implemented, tested, and verified. |
| `CHECK` | An item was inspected and confirmed accurate without changes. |
| `BLOCKED` | Work cannot proceed because of an unresolved dependency, configuration gap, or human decision. |
| `DEFERRED` | Work was intentionally postponed with explicit justification. |

---

## 3. Status and Verification Evidence Rules

Use these exact status labels across `Tasks-and-progress.md` and `What-we-did-and-what-we-supposed-to-do.md`:

- `NOT STARTED`: No implementation work has begun.
- `IN PROGRESS`: Active work is underway by an assigned owner.
- `BLOCKED`: Work is halted by a missing prerequisite, blocker, or pending approval.
- `UNDER REVIEW`: Code/files exist, but full behavioral, UI, or assignment verification is incomplete.
- `COMPLETED`: Implemented AND verified (matching code, tests executed and passing, Stitch UI fidelity verified where applicable, backend/rules verified where applicable).
- `DEFERRED`: Intentionally postponed.

A task MUST NEVER be marked `COMPLETED` merely because:
- Code or boilerplate files exist.
- `flutter analyze` passes without executing tests or runtime behavior.
- A screen looks visually similar without validating interactions, ViewModel state, error paths, or mobile viewports.
- A Firestore collection or rule was drafted in a local file without deploying/testing against `class-track-13e3a`.

---

## 4. Mandatory Workflows

### Before Editing Any File
1. Read `Agents/README.md`.
2. Read `Agents/don't-edit-what.md` (this file).
3. Read the relevant assignment requirements in `Agents/assignment-critical-point-and-important-points.md` and `Assign-pdf/Mobile Programming II Assignment 2 2026.pdf`.
4. Read `Agents/Tasks-and-progress.md` and the **Completed Work Registry** below.
5. Check `Agents/Agent-coordination-and-handoff.md` to confirm file ownership and avoid concurrent edits.
6. Inspect the target Stitch folder (`stitch_classtrack_mobile_app_ui_ux_design/<folder>/`) if implementing UI.
7. Inspect the actual Dart/Firebase files before changing anything.
8. Edit only the files scoped to your assigned task.

### After Completing Any Task
1. Update relevant feature/architecture/Firebase/UI mapping docs if behavior or schemas changed.
2. Update `Agents/Tasks-and-progress.md` with new status and verification evidence.
3. Update `Agents/What-we-did-and-what-we-supposed-to-do.md` if overall feature status changed.
4. Update `Agents/Known-issues-and-risks.md` for resolved or newly discovered issues.
5. Append an entry to the **Change Log** below (`Section 7`).
6. Add verified finished items to the **Completed Work Registry** (`Section 5`) when applicable.
7. Write a concise **Handoff Summary** following `Agents/Agent-coordination-and-handoff.md`.

### Handling Removal or Replacement
Before removing or replacing any documented rule, schema field, or design note:
1. Verify whether it comes from `Assign-pdf/Mobile Programming II Assignment 2 2026.pdf` (if yes, NEVER delete the requirement).
2. Search all `Agents/*.md` files for cross-references.
3. Preserve why the old approach was replaced and link to the new verified evidence.

---

## 5. Completed Work Registry

> Agents MUST NOT re-implement items listed as `COMPLETED` below unless fixing a verified bug, missing assignment criterion, or approved extension.

| Item / Req ID | Feature | What Was Completed | Relevant Files | Verification Evidence | Owner | Status | Remaining Limitations |
|---|---|---|---|---|---|---|---|
| Foundation & Design Tokens | Shared Theme, Core Widgets & Navigation Shell | Extracted NCTU Design System (`#060D24`, `#0D1942`, `#111F46`, `#F59E0B`, `#2563EB`, Inter font weights, 8px spacing, radii, motion tokens) into core theme, reusable widgets, DI container, and router. | `lib/core/theme/*`, `lib/core/widgets/*`, `lib/core/constants/app_constants.dart`, `lib/app/app.dart`, `lib/app/providers/app_providers.dart`, `lib/app/router/app_router.dart`, `pubspec.yaml`, `assets/fonts/Inter-*.ttf` | `flutter analyze` (0 issues); `flutter test` (`12/12` passed across `360x800`, `375x812`, `390x844`, `430x932`). | Pre-Documentation Migration Phase | `COMPLETED` | `DevicePermissionsService` still uses `MockDevicePermissionsService`. |
| Feature 01 (`FR1` partial) | Authentication (`01_authentication`) | Native Flutter Sign In / Sign Up screen, Student/Teacher selector, password visibility toggle, Forgot Password dialog, validation, error/info banners, session restoration (`restoreSession`), `AuthenticationViewModel`, `FirebaseAuthRepository`, `MockAuthRepository`. | `lib/features/authentication/*`, `lib/main.dart` | `test/viewmodels_test.dart`, `test/mobile_validation_test.dart`, live Firebase Auth sign-in verified on `class-track-13e3a` via web build (`karim.elsayed@nctu.edu.eg`) and Auth user records in Firestore. | Pre-Documentation UI + Firebase Phases | `COMPLETED` (with documented limitation) | `08_student_classes_home` is not built yet, so Student role transitions to `ProfileIdentityScreen` instead of Student Classes Home. |
| Feature 02 (`FR1` partial) | Profile & Identity (`02_profile_identity`) | Native Flutter Profile screen displaying dynamic `AuthUser` identity (`fullName`, `role`, `academicId`, `email`, initials avatar), University Account card, Device Permissions card, Sign Out, `ProfileViewModel`, `UserRepository`, `ProfileRepository`. | `lib/features/profile_identity/*`, `lib/core/services/device_permissions_service.dart` | `test/viewmodels_test.dart`, `test/mobile_validation_test.dart`, live visual check at `390x844`. | Pre-Documentation UI + Firebase Phases | `COMPLETED` (with documented limitation) | Permissions card reads `MockDevicePermissionsService` instead of real OS `geolocator`/`permission_handler`; tapping `Classes` as Student shows placeholder snackbar until Feature 08 is built. |
| Feature 03 (`FR2` partial) | Teacher Classes Home (`03_teacher_classes_home`) | Native Flutter Teacher Classes list with real-time Firestore stream (`watchTeacherClasses`), active session badge/countdown, pull-to-refresh, loading/error/empty views, `CreateClassDialog`, `TeacherClassesViewModel`, `FirestoreClassRepository`. | `lib/features/teacher_classes/*` | `test/viewmodels_test.dart`, `test/mobile_validation_test.dart`, live `class-track-13e3a` Firestore stream verified in browser (`SE204`, `IT310`, `CS402` + live class `KQbO7jeU1eWINmQfpswH`). | Pre-Documentation UI + Firebase Phases | `COMPLETED` | None for Feature 03 UI; full end-to-end join flow depends on Student UI (Feature 08/09). |
| Feature 04 (`FR2`) | Class Details (`04_class_details`) | Native Flutter Class Details with `QrImageView`, tabular `Join Code`, clipboard `Copy` (`Copy`→`Copied`), `Share` clipboard copy, `ProjectorQrDialog`, live `watchClassEnrollments` stream, sticky `Launch Session` CTA navigating to Screen 05 (`StartSessionScreen`), `ClassDetailsViewModel`, `FirestoreEnrollmentRepository`. | `lib/features/class_details/*`, `lib/app/router/app_router.dart` | `test/viewmodels_test.dart`, `test/mobile_validation_test.dart`, `test/screens_05_06_test.dart` (`22/22` passed), live Firestore stream verified in browser. | Pre-Doc UI Phase + Screens 05–06 Agent | `COMPLETED` | `Share` copies invite text to clipboard instead of native OS share sheet. |
| Firebase Core Setup & Rules (`FR7` Spark-tier) | Firebase Project `class-track-13e3a` Backend Setup | Registered Android/iOS/Web/Windows apps via FlutterFire, enabled Email/Password Auth, deployed `firestore.rules` & 8 composite indexes (`firestore.indexes.json`), created models & Firestore repositories for all domain collections (`users`, `classes`, `join_codes`, `enrollments`, `attendance_sessions`, `attendance_records`, `quizzes`+`questions`, `quiz_submissions`). | `firebase.json`, `.firebaserc`, `firestore.rules`, `firestore.indexes.json`, `lib/firebase_options.dart`, `android/app/google-services.json`, `lib/features/attendance/models/*`, `lib/features/attendance/repositories/*`, `lib/features/quiz/models/*`, `lib/features/quiz/repositories/*` | `firebase_validate_security_rules` (`OK`), `firebase_deploy` Job `1797381550198` (`success`), 22 live REST/Rules checks on `class-track-13e3a` (`HTTP 200` / `HTTP 403`), `flutter build apk --debug` succeeded. | Pre-Documentation Firebase Phase | `COMPLETED` (Spark-plan rules) | `class-track-13e3a` has `Billing Enabled: No` (no Cloud Functions); GPS distance & quiz `correctOptionIndex` are still supplied/computed on client (see `Known-issues-and-risks.md`). |
| Initial `Agents/` Knowledge Base | Project Discovery & Multi-Agent Docs | Inspected `Assign-pdf/`, all 13 Stitch folders + design system, full Flutter codebase, and live `class-track-13e3a` Firebase state; created 11 coordinated Markdown docs. | `Agents/*.md` (11 files) | Verified against source PDF, HTML files, Dart files, test results, and live Firebase MCP queries. | Documentation Setup Agent | `COMPLETED` | Requires future agents to update as Features 05–13, P5–P8, and R1–R10 are implemented. |
| GitHub Repository Upload (`GIT-01`) | Remote Repository (`origin/main`) | Audited secrets, hardened `.gitignore` (excluded `android/build/` and private secret/keystore patterns), initialized `main`, committed 189 safe files, and pushed to `https://github.com/ammarsami255/Class-Track.git`. | `.gitignore`, entire workspace tracked on `main` | `git push -u origin main` succeeded; `git ls-remote origin` & `git ls-tree` verified commit `ecdf9a007f2d521b657c17bbd8f5b0192791e492`. | GitHub Publishing Agent | `COMPLETED` | Subsequent documentation update committed separately to preserve exact initial upload history. |
| Feature 05 & Feature 06 (`FR3`, `FR5`, `FR6`, `FR9`) + `LocationService` | Start Attendance Session (`05`) & Quiz Editor (`06`) | Added `geolocator: ^14.1.2` + `LocationService` (`GeolocatorLocationService` w/ `isMocked` guard + `MockLocationService`) + Android/iOS location permissions; built `QuizDraft`, `QuizEditorViewModel`, `QuizEditorScreen` (`Q1`–`Q5` stepper, `A`–`D` correct answer toggle, `5/5` validation); built `StartSessionViewModel`, `StartSessionScreen` (Mode 1/2 radio cards, `15m/25m/50m/100m`, live teacher GPS accuracy, `120s` session creation, `AnimatedContainer` + `AnimatedSwitcher`); wired `AppProviders`, `AppRouter`, and `ClassDetailsScreen` `Launch Session` CTA. | `lib/core/services/location_service.dart`, `lib/features/quiz/{models/quiz_draft.dart,viewmodels/quiz_editor_viewmodel.dart,views/quiz_editor_screen.dart}`, `lib/features/attendance/{viewmodels/start_session_viewmodel.dart,views/start_session_screen.dart,repositories/firestore_attendance_repository.dart}`, `lib/app/*`, `lib/features/class_details/views/class_details_screen.dart`, `pubspec.yaml`, `android/app/src/main/AndroidManifest.xml`, `ios/Runner/Info.plist`, `test/{viewmodels_test.dart,screens_05_06_test.dart}` | `flutter analyze --no-pub` (0 issues); `flutter test --no-pub` (`22/22` passed across `360x800`, `375x812`, `390x844`, `430x932` viewports, keyboard safety, full Screen 04→05→06→Mode 2 launch, and GPS error recovery). | Screens 05–06 Agent | `COMPLETED` *(Upgraded further under Dynamic Quiz Upgrade below)* | Starting a session displays an active session confirmation modal until Feature 07 (`07_live_attendance_dashboard`) is implemented. |
| Dynamic Quiz Upgrade (`QUIZ-01`, `M2QZ-01`, `QRES-01`, `FIRE-01`) | Dynamic Quiz Editor (`06`), Student Quiz Runner (`11`), Quiz Result (`12`) & Compat Firestore Rules | Upgraded Quiz models (`Quiz`, `QuizQuestion` w/ `QuizQuestionType` & `QuizMatchingPair`, `QuizDraft`, `QuizSubmission` w/ `QuizQuestionAnswer`) & repos (`FirestoreQuizRepository`, `MockQuizRepository`, shared `buildEvaluatedSubmission`) for variable questions (`1..50` UI / `1..100` rules), all 6 question types (`MCQ` 2–10 single/multi, `True/False`, `Short Answer`, `Essay`, `Fill in Blanks`, `Matching`), per-question marks/title/attachment/explanation, `QuizSettingsSheet`, & full legacy 5-question compatibility; built `LocationQuizViewModel`, `LocationQuizScreen` (plus teacher `Preview` mode), & `QuizResultScreen`; updated `StartSessionViewModel` & deployed updated `firestore.rules` (Job `1797418323583`). | `lib/features/quiz/models/*`, `lib/features/quiz/repositories/*`, `lib/features/quiz/viewmodels/*`, `lib/features/quiz/views/*`, `lib/features/attendance/viewmodels/start_session_viewmodel.dart`, `lib/features/attendance/views/start_session_screen.dart`, `lib/app/{providers/app_providers.dart,router/app_router.dart}`, `firestore.rules`, `test/{viewmodels_test.dart,screens_05_06_test.dart}` | `firebase_validate_security_rules` (`OK`), `firebase_deploy` Job `1797418323583` (`success`), `flutter analyze --no-pub` (0 issues), `flutter test --no-pub` (`29/29` passed across all 4 mobile viewports + keyboard insets), `flutter build apk --debug --no-pub` (`43.4s`). | Dynamic Quiz Upgrade Agent | `COMPLETED` (with documented Screen `08` student-home trigger pending) | `08_student_classes_home` is not built yet, so students cannot yet launch live Mode 2 attempts from their enrolled class list; essay manual grading UI for teachers belongs to Screen `07`. |
| Feature 07 (`DASH-01`, `FR7`, `FR8`, `NFR4`) | Live Attendance Dashboard (`07_live_attendance_dashboard`) & `05 -> 07` Transition | Implemented `LiveDashboardViewModel` and `LiveAttendanceDashboardScreen` matching `07_live_attendance_dashboard/code.html` (sticky elevated header w/ `PRESENT/REJECTED/ABSENT` counters, `32px` live countdown, `End Session`, real-time Attendance list w/ roster-derived `ABSENT` rows, and `FR8`-compliant `Quiz Results` tab unlocking post-close with Class Average, Score Distribution bars, & Individual Scores); wired `AppProviders`, `AppRoutes.liveDashboard`, `StartSessionScreen` direct `05 -> 07` transition, and active `ClassDetailsScreen` `Open Live Attendance Dashboard` entry button. | `lib/features/attendance/viewmodels/live_dashboard_viewmodel.dart`, `lib/features/attendance/views/{live_attendance_dashboard_screen,start_session_screen}.dart`, `lib/features/class_details/views/class_details_screen.dart`, `lib/app/{providers/app_providers.dart,router/app_router.dart}`, `test/{screen_07_test,screens_05_06_test,viewmodels_test}.dart` | `flutter analyze --no-pub` (0 issues), `flutter test --no-pub` (`38/38` passed across `360x800`, `375x812`, `390x844`, `430x932`, live stream updates, and `FR8` close/unlock flow). | Screen 07 Agent | `COMPLETED` | `08_student_classes_home` & `10_mode_1_location_punch_in` remain pending for multi-device student check-ins against live Firebase. |
| Feature 08 (`STUD-01`, `FR2`, `FR4`, `FR5`) | Student Classes Home (`08_student_classes_home`) & Student Workspace Shell | Implemented `StudentEnrolledClass`, `StudentClassesViewModel` (live enrollment/class/session streams + 1s countdown ticker), `StudentClassesHomeScreen`, `JoinClassBottomSheet` (`Scan Class QR Code` + manual `CT-XXXX` entry), `EnrollmentRepository` student enrollment methods (`fetchStudentEnrollments`, `watchStudentEnrollments`), `StudentWorkspaceShell` in `AppRouter`, `AppProviders` DI, and Mode 2 `08 -> 11 -> 12` navigation. | `lib/features/student_classes/*`, `lib/features/class_details/repositories/{enrollment,firestore_enrollment,mock_enrollment}_repository.dart`, `lib/core/services/mock_classtrack_store.dart`, `lib/app/{providers/app_providers,router/app_router}.dart`, `test/{screen_08_test,viewmodels_test,mobile_validation_test}.dart` | `flutter analyze --no-pub` (0 issues), `flutter test --no-pub` (`46/46` passed across `360x800`, `375x812`, `390x844`, `430x932`, open keyboard sheet insets, manual join validation, and `08 -> 11 -> 12` Mode 2 flow). | Screen 08 Agent | `COMPLETED` | `Scan Class QR Code` (`09`) and Mode 1 `Open Attendance Session` (`10`) show calm placeholder feedback until Features `09` and `10` are built. |

---

## 6. Protected Decisions and Sections

Agents MUST NOT alter the following without explicit approval from the decision owner or human lead:

| Protected Item | Where Documented | Owner / Authority | Approval Required To Change | Status |
|---|---|---|---|---|
| **University Assignment Requirements (`FR1`–`FR9`, `NFR1`–`NFR4`, `P5`–`P8`, `M3`–`M4`, `D3`–`D4`, `R1`–`R10`, `Task No.02`)** | `Assign-pdf/Mobile Programming II Assignment 2 2026.pdf`, [`assignment-critical-point-and-important-points.md`](./assignment-critical-point-and-important-points.md) | University / Dr. Amany Arafa | Cannot be changed (immutable assignment brief) | Confirmed |
| **Approved Stitch UI/UX Designs & NCTU Design System (`#060D24`, `#0D1942`, `#111F46`, `#F59E0B`, `#2563EB`, `Inter`)** | `stitch_classtrack_mobile_app_ui_ux_design/`, [`UI-UX-design-and-screen-mapping.md`](./UI-UX-design-and-screen-mapping.md) | Stitch Project `6390836056123637531` | Human approval required for any layout/style deviation | Confirmed |
| **MVVM + Repository + Constructor DI + `ChangeNotifier`/`Provider`** | [`Project-architecture-and-decisions.md`](./Project-architecture-and-decisions.md), `lib/app/providers/app_providers.dart` | Assignment (`FR9`) + Existing Codebase | Human approval required to switch state management or architecture | Confirmed |
| **Existing Firebase Project ID `class-track-13e3a`** | `.firebaserc`, `lib/firebase_options.dart`, [`Firebase-database-and-security.md`](./Firebase-database-and-security.md) | Project Brief / User | Human approval required; never create another project | Confirmed |
| **Deterministic Composite IDs (`enrollments/{classId}_{uid}`, `attendance_records/{sessionId}_{uid}`, `quiz_submissions/{sessionId}_{uid}`) & Immutable `users.role`** | `firestore.rules`, [`Firebase-database-and-security.md`](./Firebase-database-and-security.md) | Backend Security Architecture | Human + Firebase Security Lead approval required | Confirmed |
| **No-Storage Decision (Initials avatars, no file uploads)** | [`Firebase-database-and-security.md`](./Firebase-database-and-security.md) | Existing UI & Spark-plan constraints | Human approval required if profile photo uploads are added | Provisional (Confirmed unless requirements change) |

---

## 7. Documentation Change Log

| Date | Agent | Document | Change Type | What Changed | Reason | Evidence | Status |
|---|---|---|---|---|---|---|---|
| 2026-12-16 | Documentation Setup Agent | `Agents/*.md` (all 11 files) | `ADD` | Created centralized knowledge base (`README.md`, `don't-edit-what.md`, `What-we-did-and-what-we-supposed-to-do.md`, `assignment-critical-point-and-important-points.md`, `Assignment-general-point.md`, `Project-architecture-and-decisions.md`, `Firebase-database-and-security.md`, `UI-UX-design-and-screen-mapping.md`, `Agent-coordination-and-handoff.md`, `Tasks-and-progress.md`, `Known-issues-and-risks.md`). | Establish verified shared truth before implementing remaining features (`05`–`13`, P5–P8, R1–R10). | Inspected `Assign-pdf/Mobile Programming II Assignment 2 2026.pdf` (6 pages), all 13 Stitch folders, `lib/` + `test/`, and live `class-track-13e3a` Firebase state. | Verified |
| 2026-12-16 | GitHub Publishing Agent | `What-we-did-and-what-we-supposed-to-do.md`, `Tasks-and-progress.md`, `don't-edit-what.md` | `COMPLETE` | Recorded GitHub publication (`https://github.com/ammarsami255/Class-Track`, branch `main`, initial commit `ecdf9a007f2d521b657c17bbd8f5b0192791e492`) and marked `GIT-01` completed. | Satisfy publishing audit trail after remote verification without rewriting unrelated doc sections. | `git push -u origin main` exit 0, `git ls-remote origin`, and `git ls-tree` confirming `Agents/`, `Assign-pdf/`, `stitch_classtrack_mobile_app_ui_ux_design/`, `lib/`, `test/`, and `assets/`. | Verified |
| 2026-12-16 | Screens 05–06 Agent | `What-we-did-and-what-we-supposed-to-do.md`, `UI-UX-design-and-screen-mapping.md`, `Project-architecture-and-decisions.md`, `Tasks-and-progress.md`, `Known-issues-and-risks.md`, `don't-edit-what.md` | `COMPLETE` | Implemented Screens `05_start_attendance_session` (`StartSessionScreen`, `StartSessionViewModel`) & `06_quiz_editor` (`QuizEditorScreen`, `QuizEditorViewModel`, `QuizDraft`), added `LocationService` (`geolocator: ^14.1.2`) + Android/iOS location permissions, wired `AppProviders`/`AppRouter`/`ClassDetailsScreen`, and marked `SESS-01`, `QUIZ-01`, `CLSD-01` complete. | Reflect completed Screens 05 & 06, newly added `LocationService` prerequisite, and updated test/APK build verification results. | `flutter analyze --no-pub` (`0` issues), `flutter test --no-pub` (`22/22` passed across `360x800`, `375x812`, `390x844`, `430x932`), `flutter build apk --debug --no-pub` (`30.7s`). | Verified |
| 2026-12-16 | Dynamic Quiz Upgrade Agent | `Firebase-database-and-security.md`, `Project-architecture-and-decisions.md`, `UI-UX-design-and-screen-mapping.md`, `What-we-did-and-what-we-supposed-to-do.md`, `Tasks-and-progress.md`, `Known-issues-and-risks.md`, `don't-edit-what.md` | `COMPLETE` | Upgraded `Quiz`, `QuizQuestion`, `QuizSubmission`, `QuizDraft`, `QuizRepository` implementations, `StartSessionViewModel`, & `QuizEditorScreen` to support variable question counts (`1..50` UI / `1..100` rules), 6 question types (`MCQ` multi/single, `True/False`, `Short Answer`, `Essay`, `Fill in Blanks`, `Matching`), per-question marks/metadata, `QuizSettingsSheet`, and adaptive `LocationQuizViewModel`/`LocationQuizScreen`/`QuizResultScreen` with full legacy 5-question backward compatibility; deployed dynamic `firestore.rules` (Job `1797418323583`). | Synchronize schema, architecture, UI mapping, task board, and known issues after upgrading dynamic quiz builder & adaptive student runner/result views. | `firebase_validate_security_rules` (`OK`), `firebase_deploy` Job `1797418323583` (`success`), `flutter analyze --no-pub` (`0` issues), `flutter test --no-pub` (`29/29` passed across `360x800`, `375x812`, `390x844`, `430x932`), `flutter build apk --debug --no-pub` (`43.4s`). | Verified |
| 2026-12-16 | Real-Time Timer Fix | `Tasks-and-progress.md`, `don't-edit-what.md` | `UPDATE` | Added real-time 1-second countdown ticker to `TeacherClassesViewModel`, live wall-clock expiration `ClassSummary.isSessionCurrentlyActive`, and wall-clock sync in `LocationQuizViewModel`; verified all 8 Firestore composite indexes already active on `class-track-13e3a`. | Fix frozen `SESSION ACTIVE · MM:SS` countdown on Teacher Classes Home (`03`) and prevent stale active badge after expiry. | `firebase firestore:indexes --project class-track-13e3a` (8 indexes verified), `flutter analyze --no-pub` (`0` issues), `flutter test --no-pub` (`31/31` passed including live tick/expiry unit & widget tests). | Verified |
| 2026-12-16 | Screen 07 Agent | `What-we-did-and-what-we-supposed-to-do.md`, `Project-architecture-and-decisions.md`, `UI-UX-design-and-screen-mapping.md`, `Tasks-and-progress.md`, `Known-issues-and-risks.md`, `don't-edit-what.md` | `COMPLETE` | Implemented Screen `07_live_attendance_dashboard` (`LiveDashboardViewModel`, `LiveAttendanceDashboardScreen`), wired `AppRoutes.liveDashboard` directly from `StartSessionScreen` (`05`) and active `ClassDetailsScreen` (`04`), marked `DASH-01` & `FR8` complete, and verified `38/38` tests across all 4 mobile widths. | Document completed Feature 07 implementation, `FR8` post-close unlock design decision, and test results. | `flutter analyze --no-pub` (`0` issues), `flutter test --no-pub` (`38/38` passed), `test/screen_07_test.dart`, `test/viewmodels_test.dart`, `test/screens_05_06_test.dart`. | Verified |
| 2026-12-16 | Screen 08 Agent | `What-we-did-and-what-we-supposed-to-do.md`, `Project-architecture-and-decisions.md`, `Firebase-database-and-security.md`, `UI-UX-design-and-screen-mapping.md`, `Tasks-and-progress.md`, `Known-issues-and-risks.md`, `don't-edit-what.md` | `COMPLETE` | Implemented Screen `08_student_classes_home` (`StudentEnrolledClass`, `StudentClassesViewModel`, `StudentClassesHomeScreen`, `JoinClassBottomSheet`), extended `EnrollmentRepository` with `fetchStudentEnrollments`/`watchStudentEnrollments` (avoiding non-existent doc `get` under `firestore.rules`), wired `StudentWorkspaceShell` (`AppRouter`) and Mode 2 `08 -> 11 -> 12` launch, and marked `STUD-01` complete. | Document completed Feature 08 implementation, student routing handoff from Feature `01`, and test results on branch `Continue_Screens`. | `flutter analyze --no-pub` (`0` issues), `flutter test --no-pub` (`46/46` passed across `360x800`, `375x812`, `390x844`, `430x932`), `test/screen_08_test.dart`, `test/viewmodels_test.dart`, `test/mobile_validation_test.dart`. | Verified |
