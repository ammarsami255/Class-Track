# Agent Coordination and Handoff Protocol

This document defines how specialized AI agents coordinate, own features without collisions, manage shared files, verify deliverables, and hand off work across the **ClassTrack** project.

> **MANDATORY COMPLETION RULE:**
> **No agent may consider a task fully completed until its implementation, verification, and documentation updates are complete.**
> Every agent must communicate its work through `Agents/Tasks-and-progress.md`, `Agents/What-we-did-and-what-we-supposed-to-do.md`, `Agents/Known-issues-and-risks.md`, and `Agents/don't-edit-what.md` so the next agent continues from verified ground truth instead of guessing or repeating finished tasks.

---

## 1. General Operating Rules for Every Agent

1. **Mandatory Onboarding Sequence:** Always read [`README.md`](./README.md) first, [`don't-edit-what.md`](./don't-edit-what.md) second, and follow the full 10-step reading order before modifying any file.
2. **Inspect Requirements First:** Verify every functional/non-functional rule (`FR1`–`FR9`, `NFR1`–`NFR4`, `P5`–`P8`, `M3`–`M4`, `D3`–`D4`) against [`assignment-critical-point-and-important-points.md`](./assignment-critical-point-and-important-points.md) and `Assign-pdf/Mobile Programming II Assignment 2 2026.pdf`.
3. **Inspect Stitch Designs First (UI Agents):** Before building or modifying any screen, open its exact folder under `stitch_classtrack_mobile_app_ui_ux_design/` and read [`UI-UX-design-and-screen-mapping.md`](./UI-UX-design-and-screen-mapping.md). Implement native Flutter widgets matching the approved Stitch layout and `AppColors`/`AppTypography`/`AppSpacing`. Do not invent an alternate UI.
4. **Inspect Code Before Editing:** Read existing models, repositories, ViewModels, tests, and routes before proposing or writing code. Do not re-implement items marked `COMPLETED` in the Completed Work Registry ([`don't-edit-what.md`](./don't-edit-what.md)).
5. **Respect Architecture Boundaries (`FR9`):** No `FirebaseFirestore`, `FirebaseAuth`, `Geolocator`, or `PermissionHandler` calls inside Flutter `views/`. All ViewModels extend `ChangeNotifier` and take abstractions via constructor injection.
6. **Verify Before Reporting:** Never assume another agent's feature or your own edits work without executing `flutter analyze`, unit/widget tests, or live verification and recording exact tool output.

---

## 2. Feature & Module Ownership Structure

*(Note: During this documentation phase, no implementation work is assigned or started; the slots below define clear boundaries for future agents.)*

| Ownership Slot | Covered Scope / Stitch Design(s) | Primary Code & Config Scope | Pre-Existing Verified Assets |
|---|---|---|---|
| **Shared Architecture, Core & Native Platform Agent** | Design tokens, shared widgets, DI, navigation shell, OS permissions, GPS `LocationService` (`NFR1`, `NFR3`) | `lib/app/`, `lib/core/`, `pubspec.yaml`, `android/app/src/main/AndroidManifest.xml`, `ios/Runner/Info.plist` | Theme, `AppBottomNavBar`, `AppRouter`, `AppProviders`, `AppPrimaryButton`, `AppStatusBadge`, `state_feedback_views.dart` |
| **Feature 01 – Authentication Owner** | `01_authentication` (`FR1`) | `lib/features/authentication/` | **COMPLETED** (only Student post-auth route handoff remains once `08` exists) |
| **Feature 02 – Profile & Identity Owner** | `02_profile_identity` (`FR1`, `NFR3`) | `lib/features/profile_identity/`, OS permission binding in `DevicePermissionsService` | **COMPLETED UI** (swap `MockDevicePermissionsService` -> real OS permission status) |
| **Feature 03 – Teacher Classes Owner** | `03_teacher_classes_home` (`FR2`) | `lib/features/teacher_classes/` | **COMPLETED** |
| **Feature 04 – Class Details Owner** | `04_class_details` (`FR2`, `FR3`) | `lib/features/class_details/` | **COMPLETED UI** (wire `Launch Session` CTA -> `05`) |
| **Feature 05 – Attendance Session Creation Owner** | `05_start_attendance_session` (`FR3`, `FR6`) | `lib/features/attendance/` (Start Session VM + View) | `GeoPointData`, `AttendanceSession`, `AttendanceRepository` exist |
| **Feature 06 – Quiz Editor Owner** | `06_quiz_editor` (`FR5`, optional `P6` Cloud AI) | `lib/features/quiz/` (Quiz Editor VM + View) | `Quiz`, `QuizQuestion`, `QuizRepository` exist |
| **Feature 07 – Live Attendance Dashboard Owner** | `07_live_attendance_dashboard` (`FR7`, `FR8`, `NFR4`) | `lib/features/attendance/` (Live Dashboard VM + View consuming `AttendanceRepository` & `QuizRepository` streams) | Stream queries exist in `FirestoreAttendanceRepository` & `FirestoreQuizRepository` |
| **Feature 08 – Student Classes Home Owner** | `08_student_classes_home` (`FR2`, `FR4`, `FR5`) | `lib/features/student_classes/` + Student 2-tab workspace shell in `app_router.dart` | `EnrollmentRepository` & `ClassRepository` lookup methods exist |
| **Feature 09 – QR Code Scanner Owner** | `09_qr_code_scanner` (`FR2`, `P6` ML Kit Barcode) | `lib/features/qr_scanner/`, camera permission flow | Needs ML Kit / scanner plugin + `CAMERA` manifest/plist declarations |
| **Feature 10 – Mode 1 Location Punch-In Owner** | `10_mode_1_location_punch_in` (`FR4`, `FR6`, `P5` countdown ring + `AnimatedSwitcher`) | `lib/features/attendance/` (Punch-In VM + View) | `GeoPointData.distanceMetersTo` & `AttendanceRepository` exist |
| **Feature 11 – Mode 2 Location-Restricted Quiz Owner** | `11_mode_2_location_quiz` (`FR5`, `FR6`, `NFR2`) | `lib/features/quiz/` (Location Quiz VM + View) | `Quiz`, `QuizQuestion`, `QuizSubmission`, `AttendanceRecord` repos exist |
| **Feature 12 – Quiz Results Owner** | `12_quiz_result` (`FR5`, `FR8`) | `lib/features/quiz/` (Quiz Result View/VM) | `QuizSubmission` model exists |
| **Feature 13 – Error & Edge Cases Owner** | `13_error_edge_cases` (`NFR3`, `FR4`, `Q10`) | `lib/core/widgets/state_feedback_views.dart` + dedicated error recovery views/handlers | `AppErrorBanner`, `AppErrorStateView` exist |
| **Firebase Infrastructure & Security Owner** | `class-track-13e3a` Auth, Firestore, Rules, Indexes, Cloud Functions/Blaze decision (`FR7`, `P8`, `M4`) | `firestore.rules`, `firestore.indexes.json`, `functions/` (if Blaze approved), GCP API key settings | Spark-tier rules, 8 composite indexes, 8 collections verified deployed |
| **QA, Testing, Performance & Documentation Owner** | `P7`, `M3`, `M4`, `D3`, `D4`, `R1`–`R10`, Android emulator/device verification | `test/`, coverage reports, DevTools metrics, academic report artifacts | `test/widget_test.dart`, `test/viewmodels_test.dart`, `test/mobile_validation_test.dart` (12 test blocks passing) |

---

## 3. Conflict Prevention Rules

1. **Shared Files Lock & Minimal Diffs:**
   - High-contention shared files: `lib/app/providers/app_providers.dart`, `lib/app/router/app_router.dart`, `lib/core/widgets/*`, `pubspec.yaml`, `android/app/src/main/AndroidManifest.xml`, `ios/Runner/Info.plist`, `firestore.rules`, `firestore.indexes.json`, and all `Agents/*.md`.
   - Before editing a shared file, inspect its latest contents, add only the registrations/routes/rules scoped to your task, and preserve all unrelated existing registrations and comments.
   - Never run parallel write agents on the same workspace directory (`lib/app/` or `Agents/`) without isolating edits or using sequential handoffs.
2. **Contract-First Schema & Interface Changes:**
   - Existing signatures in `AttendanceRepository`, `QuizRepository`, `EnrollmentRepository`, `ClassRepository`, `AuthRepository`, and `UserRepository` MUST NOT be broken silently.
   - If a screen needs a new repository method (for example, `EnrollmentRepository.watchStudentEnrolledClassIds()`), add the method cleanly to the interface and update **both** the `Firestore*Repository` implementation, the `Mock*Repository` implementation, and any fake test doubles in `test/viewmodels_test.dart` (like `_FailingEnrollmentRepository`).
   - Document any schema or index update in [`Firebase-database-and-security.md`](./Firebase-database-and-security.md).
3. **Navigation Contracts:**
   - `AppRoutes` constants in `lib/app/router/app_router.dart` are the single source of truth for route names and typed argument expectations (`classId`, `sessionId`, `quizId`, `AuthUser`, etc.). Document every new route cleanly.
4. **Shared Component Integrity:**
   - Do not modify `AppColors`, `AppTypography`, `AppSpacing`, `AppPrimaryButton`, or `AppBottomNavBar` visual tokens without verifying Features `01`–`04` remain pixel-faithful (`test/mobile_validation_test.dart`).
5. **Merge & Conflict Handling:**
   - If you detect unexpected changes in a file outside your ownership scope or conflicting documentation edits, **stop**, report the conflict in [`Known-issues-and-risks.md`](./Known-issues-and-risks.md), and request coordination before overwriting.
6. **Mandatory Pre-Handoff Verification:**
   - Run `flutter analyze` (must pass cleanly with zero issues).
   - Run `flutter test` (verify all existing tests still pass + new feature unit/widget tests pass).
   - Validate responsive mobile layouts at `360×800`, `375×812`, `390×844`, and `430×932` with open keyboard checks (`viewInsets`) where inputs exist.

---

## 4. Mandatory Agent Handoff Template

Every agent finishing (or pausing/blocking on) a task MUST output a handoff summary and reflect the changes in `Agents/` docs:

```markdown
### Handoff Report — <Feature / Task ID>
- **Assigned Feature:** <e.g., Feature 05 – Start Attendance Session (FR3)>
- **Files Inspected:** <exact paths read>
- **Files Created or Modified:** <exact paths touched>
- **Completed Work:** <specific behaviors & screens finished>
- **Incomplete Work:** <anything deferred or outside scope>
- **Dependencies:** <what this work relies on or unblocks>
- **Known Issues:** <bugs, edge cases, emulator/Firebase limitations>
- **Tests Performed:** <exact commands + actual observed pass/fail counts>
- **Documentation Updated:** <Tasks-and-progress.md, What-we-did..., Known-issues..., don't-edit-what.md Change Log>
- **Required Actions from Other Agents / Human Approval:** <clear next handoff actions>
```
