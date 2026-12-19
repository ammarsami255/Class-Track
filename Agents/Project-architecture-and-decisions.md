# ClassTrack — Project Architecture and Technical Decisions

This document defines the verified current Flutter architecture of **ClassTrack**, clarifies MVVM / Repository / DI responsibilities, distinguishes mandatory assignment rules from project-level technical decisions, and records architectural gaps and pending decisions for Features `05`–`13`.

> Read [README.md](./README.md) and [don't-edit-what.md](./don't-edit-what.md) before altering architectural contracts, shared providers, or routing.

---

## 1. Current Verified Flutter Architecture

ClassTrack follows a **feature-first MVVM + Repository architecture** backed by **Constructor Dependency Injection**, **`ChangeNotifier` ViewModels**, and the **`provider` package** (`^6.1.6`).

### Existing `lib/` Structure (Verified)

```text
lib/
├── main.dart                                      # Ensures binding, initializes Firebase, sets dark system UI overlays, runs ClassTrackApp
├── firebase_options.dart                          # FlutterFire config for project class-track-13e3a
├── app/
│   ├── app.dart                                   # ClassTrackApp (MultiProvider + _LocationLifecycleWatcher + MaterialApp + AppRouter)
│   ├── providers/app_providers.dart               # AppProviders.create() (Firebase + Native perms/GPS w/ dispose) & createForTesting()
│   └── router/app_router.dart                     # AppRoutes, AppRouter.onGenerateRoute, TeacherWorkspaceShell, StudentWorkspaceShell
├── core/
│   ├── constants/app_constants.dart               # Brand & academic constants (ClassTrack, NCTU, 2026/27, v2.4)
│   ├── services/
│   │   ├── device_permissions_service.dart        # DevicePermissionsService + NativeDevicePermissionsService + MockDevicePermissionsService
│   │   ├── location_service.dart                  # Centralized LocationService (real-time Geolocator.getServiceStatusStream() + resume + permission separation)
│   │   └── mock_classtrack_store.dart             # In-memory store w/ updates stream backing Mock* repositories
│   ├── theme/
│   │   ├── app_colors.dart                        # NCTU dark-navy semantic palette tokens
│   │   ├── app_typography.dart                    # Inter font text styles + tabular numbers
│   │   ├── app_spacing.dart                       # 8px spacing scale & radii tokens
│   │   └── app_theme.dart                         # AppTheme.darkTheme
│   ├── utils/firestore_helpers.dart               # parseFirestoreDateTime() & FirestoreCollections constants
│   └── widgets/
│       ├── app_bottom_nav_bar.dart                # 2-tab persistent navigation (Classes / Profile)
│       ├── app_buttons.dart                       # Primary, secondary, and outlined action buttons
│       ├── app_grouped_card.dart                  # Surface card container with subtle border
│       ├── app_status_badge.dart                  # Semantic pill badges (ACTIVE, PRESENT, REJECTED, ABSENT, GRANTED)
│       ├── app_text_field.dart                    # Styled form inputs + labels
│       ├── nctu_logo_mark.dart                    # Custom-rendered NCTU shield emblem (no WebView/HTML)
│       └── state_feedback_views.dart              # AppErrorBanner, AppLoadingView, AppErrorStateView, empty states
└── features/
    ├── authentication/                            # COMPLETE UI + MVVM + Mock & FirebaseAuth repositories
    ├── profile_identity/                          # UI + MVVM + Mock & Firestore user/profile repositories (mock OS permissions)
    ├── teacher_classes/                           # COMPLETE UI + MVVM + Mock & Firestore repositories
    ├── class_details/                             # COMPLETE UI + MVVM + Mock & Firestore enrollment repositories (Launch CTA -> Screen 05; History -> Screen 14)
    ├── class_history/                             # COMPLETE: TeacherClassHistoryScreen (`14`), StudentClassHistoryScreen (`15`), shared HistoryFilterTabs & ViewModels
    ├── error_edge_cases/                          # COMPLETE: SystemErrorCase, ErrorEdgeCaseViewModel, ErrorEdgeCaseView, ErrorEdgeCaseScreen (`13`)
    ├── attendance/                                # COMPLETE: Models/Repos + Feature 05 StartSession, 07 LiveDashboard, 10 Mode1PunchIn
    ├── student_classes/                           # COMPLETE: StudentClassesHomeScreen (`08` w/ Open Session + History CTAs), StudentClassesViewModel, StudentEnrolledClassItem
    ├── qr_scanner/                                # COMPLETE: QrCodeScannerScreen (`09` ML Kit `mobile_scanner`), QrScannerViewModel
    ├── ai_question_generation/                    # COMPLETE (Isolated): AI Draft Quiz Question Generator UI, ViewModel, Models & Repos
    └── quiz/                                      # COMPLETE: Models/Repos + Dynamic Feature 06 QuizEditor, 11 LocationQuiz, 12 QuizResult
```

---

## 2. Mandatory Architecture Layers & Responsibilities

The university assignment mandates **MVVM**, the **Repository Pattern**, **Constructor Dependency Injection**, and **strict separation between UI widgets and business/data/location logic** (`FR9`, `p. 3`; `Task No.02`, `p. 5`).

| Layer | Responsibility | Strict Prohibitions | Verified Examples in Codebase |
|---|---|---|---|
| **Model** | Pure-Dart domain models, enums, serialization/deserialization (`fromMap`/`toMap`), and pure domain helpers | No `BuildContext`, no Flutter Material imports, no direct Firebase or GPS plugin calls | `AuthUser`, `ClassSummary`, `ClassDetail`, `EnrolledStudent`, `GeoPointData` (pure-Dart Haversine `distanceMetersTo`), `AttendanceSession`, `AttendanceRecord`, `Quiz`, `QuizQuestion`, `QuizSubmission` |
| **View** | Declarative native Flutter widgets, form controllers/focus management, `Provider`/`Consumer`/`watch` state observation, sending user events to ViewModels | Never call `FirebaseAuth`, `FirebaseFirestore`, `Geolocator`, or `PermissionHandler` directly from widgets | `AuthenticationScreen`, `ProfileIdentityScreen`, `TeacherClassesHomeScreen`, `CreateClassDialog`, `ClassDetailsScreen`, `ProjectorQrDialog`, `StartSessionScreen`, `LiveAttendanceDashboardScreen`, `TeacherSubmissionReviewScreen`, `TeacherClassHistoryScreen`, `StudentClassHistoryScreen`, `StudentClassesHomeScreen`, `QrCodeScannerScreen`, `Mode1LocationPunchInScreen`, `QuizEditorScreen`, `QuizSettingsSheet`, `LocationQuizScreen`, `QuizResultScreen`, `ErrorEdgeCaseScreen`, `ErrorEdgeCaseView` |
| **ViewModel** | Extends `ChangeNotifier`; holds screen loading/error/success/data state; orchestrates repositories & services via constructor DI; calls `notifyListeners()` safely | Never imports `package:flutter/material.dart` widgets or pushes Navigator routes directly (screens react to state or callbacks) | `AuthenticationViewModel`, `ProfileViewModel`, `TeacherClassesViewModel`, `ClassDetailsViewModel`, `TeacherClassHistoryViewModel`, `StudentClassHistoryViewModel`, `ErrorEdgeCaseViewModel`, `StartSessionViewModel`, `LiveDashboardViewModel`, `SubmissionReviewViewModel`, `StudentClassesViewModel`, `QrScannerViewModel`, `Mode1PunchInViewModel`, `QuizEditorViewModel`, `LocationQuizViewModel` |
| **Repository** | `abstract interface class` contract decoupling domain logic from `FirebaseAuth`, `FirebaseFirestore`, or `MockClassTrackStore`; maps external docs/exceptions to clean domain models | Zero UI dependencies; easily swapped with fakes in `AppProviders.createForTesting()` and `test/viewmodels_test.dart` | `AuthRepository`, `UserRepository`, `ProfileRepository`, `ClassRepository`, `EnrollmentRepository`, `AttendanceRepository`, `QuizRepository` |
| **Service** | Wraps platform/hardware capabilities (GPS location, OS permissions, QR ML Kit camera, secure storage, in-memory store) behind mockable interfaces | Never embedded in Views | `LocationService` (`GeolocatorLocationService` / `MockLocationService`), `DevicePermissionsService` (`NativeDevicePermissionsService` / `MockDevicePermissionsService`) |

---

## 3. Repository Contracts & Verified Implementation Pairs

All seven repository interfaces live in feature folders and have both **Firebase/Firestore** and **Mock** implementations wired in `lib/app/providers/app_providers.dart`:

1. **`AuthRepository`** (`lib/features/authentication/repositories/auth_repository.dart`) -> `FirebaseAuthRepository` / `MockAuthRepository`
   - Methods: `currentUser`, `restoreCurrentUser()`, `signIn()`, `signUp()`, `sendPasswordResetEmail()`, `signOut()`.
2. **`UserRepository`** (`lib/features/profile_identity/repositories/user_repository.dart`) -> `FirestoreUserRepository` / `MockUserRepository`
   - Methods: `getUserProfile()`, `watchUserProfile()`, `createUserProfile()`, `updateUserProfile()`.
3. **`ProfileRepository`** (`lib/features/profile_identity/repositories/profile_repository.dart`) -> `FirebaseProfileRepository` / `MockProfileRepository`
   - Coordinates current user + `UserRepository` + `DevicePermissionsService`.
4. **`ClassRepository`** (`lib/features/teacher_classes/repositories/class_repository.dart`) -> `FirestoreClassRepository` / `MockClassRepository`
   - Methods: `watchTeacherClasses()`, `fetchTeacherClasses()`, `watchClassById()`, `getClassById()`, `findClassByJoinCode()`, `createClass()`.
5. **`EnrollmentRepository`** (`lib/features/class_details/repositories/enrollment_repository.dart`) -> `FirestoreEnrollmentRepository` / `MockEnrollmentRepository`
   - Methods: `watchClassEnrollments()`, `fetchClassEnrollments()`, `fetchStudentEnrolledClassIds()`, `watchStudentEnrollments()`, `joinClassByCode()`.
6. **`AttendanceRepository`** (`lib/features/attendance/repositories/attendance_repository.dart`) -> `FirestoreAttendanceRepository` / `MockAttendanceRepository`
   - Methods: `startSession()`, `closeSession()`, `getSession()`, `fetchClassSessions()`, `watchSession()`, `watchSessionAttendanceRecords()`, `fetchSessionAttendanceRecords()`, `fetchStudentClassAttendanceRecords()`, `getStudentSessionRecord()`, `submitAttendanceRecord()`, `updateStudentQuizScore()`.
7. **`QuizRepository`** (`lib/features/quiz/repositories/quiz_repository.dart`) -> `FirestoreQuizRepository` / `MockQuizRepository`
   - Methods: `createQuizWithQuestions()` (supports dynamic `1..100` questions & cleans up stale question docs on count shrink), `getQuiz()`, `fetchQuizQuestions()`, `submitQuizAnswers()`, `getStudentSubmission()`, `gradeSubmissionQuestion()`, `watchSessionQuizSubmissions()`, `fetchSessionQuizSubmissions()`, `fetchStudentClassSubmissions()`.

---

## 4. State Management & Dependency Injection

### State Management
- **Assignment requirement:** Use MVVM with `ChangeNotifier` and `notifyListeners()` (as shown in Assignment PDF `Task No.02`, e.g., `SessionViewModel(this._repo)`).
- **Project choice (`Recommendation – not an explicit assignment requirement`):** `provider: ^6.1.6` is already installed and integrated via `MultiProvider`, `Provider<Repo>.value`, and `ChangeNotifierProvider<ViewModel>`. Future agents **must keep `ChangeNotifier` + `Provider`** and must **not** introduce Bloc, Riverpod, GetX, or MobX alongside it.

### Constructor Dependency Injection (`lib/app/providers/app_providers.dart`)
- Production wiring: `AppProviders.create(...)` injects `FirebaseAuth.instance`, `FirebaseFirestore.instance`, `Firestore*`/`Firebase*` repositories, `GeolocatorLocationService()`, and `NativeDevicePermissionsService()` into ViewModel constructors:
  - `AuthenticationViewModel(authRepository)`
  - `ProfileViewModel(profileRepository)`
  - `TeacherClassesViewModel(classRepository)`
  - `ClassDetailsViewModel(classRepository, enrollmentRepository, [attendanceRepository])`
  - `TeacherClassHistoryViewModel(attendanceRepository, quizRepository, enrollmentRepository)`
  - `StudentClassHistoryViewModel(attendanceRepository, quizRepository)`
  - `StartSessionViewModel(attendanceRepository, locationService)`
  - `LiveDashboardViewModel(attendanceRepository, enrollmentRepository, quizRepository)`
  - `StudentClassesViewModel(classRepository, enrollmentRepository, attendanceRepository)`
  - `QrScannerViewModel(classRepository, enrollmentRepository, permissionsService)`
  - `Mode1PunchInViewModel(attendanceRepository, locationService)`
  - `QuizEditorViewModel(quizRepository)`
  - `SubmissionReviewViewModel(quizRepository, attendanceRepository)`
  - `LocationQuizViewModel(quizRepository, attendanceRepository, locationService)`
  - `ErrorEdgeCaseViewModel(locationService, permissionsService)`
- Test wiring: `AppProviders.createForTesting(...)` swaps in `MockClassTrackStore`, `MockDevicePermissionsService()`, `MockLocationService`, and `Mock*Repository` implementations (`MockAttendanceRepository(store)` included) so widget tests run deterministically with zero platform channels.

---

## 5. Navigation, Routing & Data Flow

### Current Routing (`lib/app/router/app_router.dart`)
- `AppRoutes.authentication` (`'/'`) -> `AuthenticationScreen`
  - `UserRole.teacher` -> pushes replacement `AppRoutes.teacherWorkspace` (`'/teacher'`) with `AuthUser` argument -> `TeacherWorkspaceShell`.
  - `UserRole.student` -> pushes replacement `AppRoutes.studentWorkspace` (`'/student'`) with `AuthUser` argument -> `StudentWorkspaceShell`.
- `TeacherWorkspaceShell` (`StatefulWidget`) hosts a 2-tab `Scaffold` (`AppBottomNavBar`: `Classes` / `Profile`) wrapping `TeacherClassesHomeScreen` and `ProfileIdentityScreen` inside an `IndexedStack` plus `PopScope` so tab switching preserves ViewModel & scroll state.
- `StudentWorkspaceShell` (`StatefulWidget`) mirrors this 2-tab `Scaffold` wrapping `StudentClassesHomeScreen` (`08`) and `ProfileIdentityScreen` (`02`) inside an `IndexedStack` + `PopScope`.
- **Teacher Flow:** Selecting a class in `TeacherClassesHomeScreen` pushes `AppRoutes.classDetails` -> `Launch Session` pushes `AppRoutes.startSession`, `Session & Quiz History` pushes `AppRoutes.teacherClassHistory` (`TeacherClassHistoryScreen` `14`, whose session breakdowns link to `AppRoutes.liveDashboard`) -> starting a session navigates directly to `AppRoutes.liveDashboard` (`LiveAttendanceDashboardScreen`, also openable from active `ClassDetailsScreen`) -> `Edit Quiz` pushes `AppRoutes.quizEditor` (`QuizEditorScreen`, with `Preview` -> `AppRoutes.locationQuiz` -> `AppRoutes.quizResult`).
- **Student Flow:** `StudentClassesHomeScreen` (`08`) opens the `Join Class` modal bottom sheet (either manual code entry or `AppRoutes.qrScanner` -> `QrCodeScannerScreen` `09`), launches active sessions via `AppRoutes.mode1PunchIn` (`Mode1LocationPunchInScreen` `10` for Mode 1) or `AppRoutes.locationQuiz` -> `AppRoutes.quizResult` (`11`/`12` for Mode 2), and opens class history via active `History` CTA or clickable idle class cards (`AppRoutes.studentClassHistory` -> `StudentClassHistoryScreen` `15`, whose `Review Answers` links to `AppRoutes.quizResult` `12`).

### Remaining Architecture Notes
- All Stitch Screens **`01`–`15`** (Views, ViewModels, Repositories, DI, & routing) are implemented and unit/widget tested.
- **Centralized Real-Time GPS Monitoring:** `GeolocatorLocationService` (`lib/core/services/location_service.dart`) maintains a single shared native subscription to `Geolocator.getServiceStatusStream()` (safely guarded against `UnsupportedError` on Web/desktop) alongside `AppLifecycleState.resumed` polling via `_LocationLifecycleWatcher` in `lib/app/app.dart`. All location-dependent ViewModels (`StartSessionViewModel`, `Mode1PunchInViewModel`, `LocationQuizViewModel`, and `ErrorEdgeCaseViewModel`) observe `serviceStatusStream` and `onForegroundResume`, immediately clear stale cached coordinates when GPS turns off, block session creation/punch-in/quiz submission with `"Location Services are disabled. Please turn on GPS to continue."`, distinguish service-disabled vs permission errors (`checkAccessWithoutPrompt()`), auto-recover when GPS is restored, and cancel all subscriptions synchronously on `clear()`/`dispose()`. Note: `QrScannerViewModel` uses camera permission only and does not use GPS.
- Only Blaze Cloud Functions (`ISSUE-03`, pending `DEC-01`) and physical Android device runtime verification (`ANDR-01`) remain outside core UI.

---

## 6. Identified Architecture & Design Gaps

1. **Edge Case Recovery Integrated Across `05`, `09`, `10`, `11`, & Standalone `13`**: Features `01`–`15` all have native Views/ViewModels; optional global connectivity listener for home tabs remains a future enhancement if needed.
2. **Production OS Permissions Resolved**: `AppProviders.create()` now injects `NativeDevicePermissionsService()` (`permission_handler: ^12.0.1`), while `AppProviders.createForTesting()` uses `MockDevicePermissionsService()`.
4. **Session Expiry Clock-Skew Risk**: In `FirestoreAttendanceRepository.startSession()` (`lib/features/attendance/repositories/firestore_attendance_repository.dart` lines 36–48), `startTime` uses `FieldValue.serverTimestamp()` while `expiryTime` is calculated from client `DateTime.now().add(duration)`. If a teacher's device clock is skewed, `expiryTime` relative to `request.time` in Firestore Security Rules can misbehave.
5. **Client-Side Distance & Quiz Grading Coupling**: Currently `FirestoreAttendanceRepository.submitAttendanceRecord()` computes distance locally and writes `status: present | rejected`, and `FirestoreQuizRepository.submitQuizAnswers()` reads `correctOptionIndex` on-device to compute `score`. Under a Spark plan (`Billing Enabled: No`), this violates strict anti-tampering (`FR7`/`NFR2`/`P8`) unless backed by Cloud Functions or documented with compensating server checks.
6. **Student Join-Code Enrollment Side-Effect (`classes.enrolledCount`)**: Check how `FirestoreEnrollmentRepository.joinClassByCode()` updates or cannot update parent `classes.enrolledCount` under security rules (see [Firebase-database-and-security.md](./Firebase-database-and-security.md)).

---

## 7. Confirmed Decisions vs. Pending Decisions

### Confirmed Technical Decisions (Protected — see [don't-edit-what.md](./don't-edit-what.md))
| Decision | Classification | Rationale |
|---|---|---|
| MVVM + Constructor DI + Abstract Repositories | **Mandatory (Assignment `NFR1`, `Task No.02`)** | Explicitly required by PDF; enables ViewModel unit testing with fake repos (`P7`). |
| `ChangeNotifier` ViewModels | **Mandatory (Assignment `Task No.02`)** | Directly referenced by assignment questions and examples. |
| `provider: ^6.1.6` for DI / Widget Tree | **Recommendation (Confirmed in repo)** | Already used consistently across `lib/app/`; must not mix with Bloc/Riverpod. |
| NCTU Design System (`AppColors`, `AppTypography`, `AppSpacing`, `Inter`) | **Approved Baseline** | Preserves exact Stitch visual identity (`classtrack_nctu_design_system.md`). |
| Native Flutter Widgets Only (no WebView) | **Mandatory** | Assignment and Stitch migration rules forbid WebViews or HTML screenshots. |

### Pending Decisions (Require Approval / Explicit Selection)
1. **Live Quiz Results Tab Timing (`07` vs `FR8`)**: Stitch `07_live_attendance_dashboard` shows both `Attendance` and `Quiz Results` tabs during `SESSION ACTIVE`, whereas assignment wording around quiz result release needs exact confirmation (`FR8` / live vs post-close visibility).
2. **P6 AI Feature Selection (`ML Kit QR / OCR` vs `Cloud AI Quiz Generator` vs Both)**: `09_qr_code_scanner` already specifies on-device ML Kit QR detection; decide whether `06_quiz_editor` also adds a Cloud AI draft-question helper (requires API proxy if backend key protection `P8` is enforced).
3. **Spark Plan vs Blaze Plan for Cloud Functions (`class-track-13e3a`)**: Decide whether the university project remains on Spark (Firestore rules + compensating validation, documented as a limitation in `P8`/`M3`/`D3`) or upgrades to Blaze for server-side Cloud Functions validation.
4. **`teacher` Role Sign-Up Restriction vs Open Sign-Up**: Decide whether self-service Sign Up continues allowing users to choose `Teacher` (`01_authentication/code.html` has both Student & Teacher cards, while `firestore.rules` locks `role` after creation).

---

## AI Essay Grading Architecture (`backend/ai-grading/` + Flutter Integration)

- **State Management Alignment (Confirmed):** Following explicit human authorization, Flutter integration keeps the existing **`ChangeNotifier` + `Provider` (`provider: ^6.1.6`) + Repository + Constructor DI** architecture (`QuizEditorViewModel`, `LiveDashboardViewModel`, `SubmissionReviewViewModel`, and new `QuizResultViewModel`) rather than introducing Riverpod or mixing state-management libraries.
- **Spark-Compatible Worker Pipeline:**
  `Flutter App (Rubric Approval / Student Essay Submit) -> Cloud Firestore -> Local Node.js Worker (backend/ai-grading/, Firebase Admin SDK) -> LlmProvider Abstraction (GeminiLlmProvider via @google/genai) -> Strict Zod + Rubric ID Validation + YES/PARTIAL/NO Backend Math (100% / 50% / 0%) -> Cloud Firestore (ai_evaluations, ai_grading_jobs) -> Teacher Review & Override (TeacherSubmissionReviewScreen) -> Student Safe Views (QuizResultScreen)`.
- **Security & Operational Boundaries:** AI evaluates **Essay** questions only; LLM API keys live exclusively in `backend/ai-grading/.env` (excluded from Git and Flutter); student answers are delimited inside `<untrusted_student_answer>` tags; workers claim jobs transactionally and never overwrite teacher-approved evaluations. Automatic background grading pauses while the local Node.js worker is offline and resumes safely on restart.

---

## AI Quiz Question Generation Architecture (Strictly Isolated Feature `AIQG-01`)

- **Complete Isolation From Criteria Suggestion:** `lib/features/ai_question_generation/` and `backend/ai-question-generation/` maintain separate models (`GeneratedQuestionDraft`, `QuizGenerationRequestParams`), separate repository interfaces (`QuestionGenerationRepository`, `FirestoreQuestionGenerationRepository`, `MockQuestionGenerationRepository`), separate ViewModel (`QuestionGenerationViewModel`), separate UI (`AiQuestionGeneratorScreen` via `AppRoutes.aiQuestionGenerator`), separate Node.js worker/prompts/Gemini client/key config (`backend/ai-question-generation/`), and a dedicated Firestore collection (`question_generation_requests`). Neither feature imports, shares code with, or depends on `backend/ai-grading/`, `rubric_suggestion_requests`, or `suggestRubricWithAi`.
- **Spark-Safe Pipeline & Mandatory Explicit Approval:** `QuizEditorScreen` launches `AiQuestionGeneratorScreen` on demand via `"Generate with AI"`, validates lecture title and configurable count (`1..20`) on both Flutter and Node.js backend, verifies exact count, uniqueness, options, and answer bounds via Zod + Dart validation, lets teachers edit, delete, or regenerate individual/all drafts, and merges drafts into `QuizEditorViewModel` ONLY upon explicit teacher **Approve & Add** (still not persisted to `quizzes` until explicit **Save Quiz**).
