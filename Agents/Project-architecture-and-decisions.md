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
│   ├── app.dart                                   # ClassTrackApp (MultiProvider + MaterialApp + AppTheme.darkTheme + AppRouter)
│   ├── providers/app_providers.dart               # AppProviders.create() (Firebase) & AppProviders.createForTesting() (Mocks)
│   └── router/app_router.dart                     # AppRoutes, AppRouter.onGenerateRoute, TeacherWorkspaceShell, StudentWorkspaceShell
├── core/
│   ├── constants/app_constants.dart               # Brand & academic constants (ClassTrack, NCTU, 2026/27, v2.4)
│   ├── services/
│   │   ├── device_permissions_service.dart        # DevicePermissionsService + MockDevicePermissionsService
│   │   └── mock_classtrack_store.dart             # In-memory store backing Mock* repositories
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
    ├── class_details/                             # COMPLETE UI + MVVM + Mock & Firestore enrollment repositories (Launch CTA -> Screen 05)
    ├── attendance/                                # MODELS + REPOSITORIES + Feature 05 StartSession & Feature 07 LiveDashboard VMs/Views (10 Mode 1 pending)
    ├── student_classes/                           # COMPLETE Feature 08 Student Classes Home UI + MVVM (launches Mode 2 11->12; 09/10 pending)
    └── quiz/                                      # MODELS + REPOSITORIES + Dynamic Feature 06 QuizEditor, 11 LocationQuiz, 12 QuizResult (wired from 08)
```

---

## 2. Mandatory Architecture Layers & Responsibilities

The university assignment mandates **MVVM**, the **Repository Pattern**, **Constructor Dependency Injection**, and **strict separation between UI widgets and business/data/location logic** (`FR9`, `p. 3`; `Task No.02`, `p. 5`).

| Layer | Responsibility | Strict Prohibitions | Verified Examples in Codebase |
|---|---|---|---|
| **Model** | Pure-Dart domain models, enums, serialization/deserialization (`fromMap`/`toMap`), and pure domain helpers | No `BuildContext`, no Flutter Material imports, no direct Firebase or GPS plugin calls | `AuthUser`, `ClassSummary`, `ClassDetail`, `EnrolledStudent`, `GeoPointData` (pure-Dart Haversine `distanceMetersTo`), `AttendanceSession`, `AttendanceRecord`, `Quiz`, `QuizQuestion`, `QuizSubmission` |
| **View** | Declarative native Flutter widgets, form controllers/focus management, `Provider`/`Consumer`/`watch` state observation, sending user events to ViewModels | Never call `FirebaseAuth`, `FirebaseFirestore`, `Geolocator`, or `PermissionHandler` directly from widgets | `AuthenticationScreen`, `ProfileIdentityScreen`, `TeacherClassesHomeScreen`, `CreateClassDialog`, `ClassDetailsScreen`, `ProjectorQrDialog`, `StartSessionScreen`, `LiveAttendanceDashboardScreen`, `QuizEditorScreen`, `QuizSettingsSheet`, `LocationQuizScreen`, `QuizResultScreen` |
| **ViewModel** | Extends `ChangeNotifier`; holds screen loading/error/success/data state; orchestrates repositories & services via constructor DI; calls `notifyListeners()` safely | Never imports `package:flutter/material.dart` widgets or pushes Navigator routes directly (screens react to state or callbacks) | `AuthenticationViewModel`, `ProfileViewModel`, `TeacherClassesViewModel`, `ClassDetailsViewModel`, `StartSessionViewModel`, `LiveDashboardViewModel`, `QuizEditorViewModel`, `LocationQuizViewModel` |
| **Repository** | `abstract interface class` contract decoupling domain logic from `FirebaseAuth`, `FirebaseFirestore`, or `MockClassTrackStore`; maps external docs/exceptions to clean domain models | Zero UI dependencies; easily swapped with fakes in `AppProviders.createForTesting()` and `test/viewmodels_test.dart` | `AuthRepository`, `UserRepository`, `ProfileRepository`, `ClassRepository`, `EnrollmentRepository`, `AttendanceRepository`, `QuizRepository` |
| **Service** | Wraps platform/hardware capabilities (GPS location, OS permissions, QR ML Kit camera, secure storage, in-memory store) behind mockable interfaces | Never embedded in Views | `LocationService` (`GeolocatorLocationService` / `MockLocationService`), `DevicePermissionsService` (still mocked via `MockDevicePermissionsService`) |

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
   - Methods: `watchClassEnrollments()`, `fetchClassEnrollments()`, `fetchStudentEnrolledClassIds()`, `fetchStudentEnrollments()`, `watchStudentEnrollments()`, `joinClassByCode()`.
6. **`AttendanceRepository`** (`lib/features/attendance/repositories/attendance_repository.dart`) -> `FirestoreAttendanceRepository` / `MockAttendanceRepository`
   - Methods: `startSession()`, `closeSession()`, `getSession()`, `watchSession()`, `watchSessionAttendanceRecords()`, `getStudentSessionRecord()`, `submitAttendanceRecord()`.
7. **`QuizRepository`** (`lib/features/quiz/repositories/quiz_repository.dart`) -> `FirestoreQuizRepository` / `MockQuizRepository`
   - Methods: `createQuizWithQuestions()` (supports dynamic `1..100` questions & cleans up stale question docs on count shrink), `getQuiz()`, `fetchQuizQuestions()`, `submitQuizAnswers()`, `getStudentSubmission()`, `watchSessionQuizSubmissions()`.

---

## 4. State Management & Dependency Injection

### State Management
- **Assignment requirement:** Use MVVM with `ChangeNotifier` and `notifyListeners()` (as shown in Assignment PDF `Task No.02`, e.g., `SessionViewModel(this._repo)`).
- **Project choice (`Recommendation – not an explicit assignment requirement`):** `provider: ^6.1.6` is already installed and integrated via `MultiProvider`, `Provider<Repo>.value`, and `ChangeNotifierProvider<ViewModel>`. Future agents **must keep `ChangeNotifier` + `Provider`** and must **not** introduce Bloc, Riverpod, GetX, or MobX alongside it.

### Constructor Dependency Injection (`lib/app/providers/app_providers.dart`)
- Production wiring: `AppProviders.create(...)` injects `FirebaseAuth.instance`, `FirebaseFirestore.instance`, `Firestore*`/`Firebase*` repositories, `GeolocatorLocationService()`, and `MockDevicePermissionsService()` (until replaced by a native service) into ViewModel constructors:
  - `AuthenticationViewModel(authRepository)`
  - `ProfileViewModel(profileRepository)`
  - `TeacherClassesViewModel(classRepository)`
  - `StudentClassesViewModel(enrollmentRepository, classRepository, attendanceRepository)`
  - `ClassDetailsViewModel(classRepository, enrollmentRepository)`
  - `StartSessionViewModel(attendanceRepository, locationService)`
  - `LiveDashboardViewModel(attendanceRepository, enrollmentRepository, quizRepository)`
  - `QuizEditorViewModel(quizRepository)`
  - `LocationQuizViewModel(quizRepository, attendanceRepository, locationService)`
- Test wiring: `AppProviders.createForTesting(...)` swaps in `MockClassTrackStore`, `MockLocationService`, and `Mock*Repository` implementations so widget tests run deterministically with zero platform channels.

---

## 5. Navigation, Routing & Data Flow

### Current Routing (`lib/app/router/app_router.dart`)
- `AppRoutes.authentication` (`'/'`) -> `AuthenticationScreen`
  - `UserRole.teacher` -> pushes replacement `AppRoutes.teacherWorkspace` (`'/teacher'`) with `AuthUser` argument -> `TeacherWorkspaceShell`.
  - `UserRole.student` -> pushes replacement `AppRoutes.studentWorkspace` (`'/student'`) with `AuthUser` argument -> `StudentWorkspaceShell`.
- `TeacherWorkspaceShell` and `StudentWorkspaceShell` share `_RoleWorkspaceShell` (`StatefulWidget`), hosting a 2-tab `Scaffold` (`AppBottomNavBar`: `Classes` / `Profile`) wrapping `TeacherClassesHomeScreen` or `StudentClassesHomeScreen` and `ProfileIdentityScreen` inside an `IndexedStack` plus `PopScope` so tab switching does not lose ViewModel or scroll state.
- Selecting `Open Attendance Session` in `StudentClassesHomeScreen` launches `AppRoutes.locationQuiz` (`'/location-quiz'`) for Mode 2 (`AttendanceSessionMode.locationRestrictedQuiz`), while Mode 1 (`10`) and QR Scanner (`09`) surface calm placeholder feedback until implemented.
- Selecting a class in `TeacherClassesHomeScreen` pushes `AppRoutes.classDetails` (`'/class-details'`) with `selectedClass.id`.
- Tapping `Launch Session` in `ClassDetailsScreen` pushes `AppRoutes.startSession` (`'/start-session'`) with `StartSessionArgs`, starting a session navigates directly to `AppRoutes.liveDashboard` (`'/live-dashboard'`) -> `LiveAttendanceDashboardScreen` (also reachable from active `ClassDetailsScreen` via `Open Live Attendance Dashboard`), and tapping `Edit Quiz` in Mode 2 pushes `AppRoutes.quizEditor` (`'/quiz-editor'`) with `QuizEditorArgs`, returning `QuizEditorResult` cleanly on save. Inside `QuizEditorScreen`, `Preview` pushes `AppRoutes.locationQuiz` (`'/location-quiz'`) in local preview mode, which transitions on submit to `AppRoutes.quizResult` (`'/quiz-result'`).

### Recommended Feature Module Expansion (`Recommendation – not an explicit assignment requirement`)
Extend existing directories rather than rewriting Features `01`–`06`:
- Complete `lib/features/attendance/` with ViewModels & Views for `07_live_attendance_dashboard` and `10_mode_1_location_punch_in` (alongside existing `05`).
- Complete `lib/features/quiz/` with ViewModels & Views for `11_mode_2_location_quiz` and `12_quiz_result` (alongside existing `06`).
- Add `lib/features/student_classes/` (`08_student_classes_home`) and `lib/features/qr_scanner/` (`09_qr_code_scanner`), plus shared OS error-recovery handling in `lib/core/` + dedicated route/dialog screens for `13_error_edge_cases`.
- Reuse `LocationService` (`lib/core/services/location_service.dart`, backed by `GeolocatorLocationService`) across Mode 1 (`10`) and Mode 2 (`11`).

---

## 6. Identified Architecture & Design Gaps

1. **Missing Presentation Layer for Remaining Screens (`09`, `10`, `13`)**: Models and repositories exist, and Screens `05`, `06`, `07`, `08`, `11`, & `12` are built (with `08` launching Mode 2 `11` -> `12` and `11` & `12` also launchable via Quiz Editor `Preview`), while QR Scanner (`09`), Mode 1 Punch-In (`10`), and dedicated full-screen Edge Cases (`13`) await ViewModels and Views.
2. **Pending QR Scanner (`09`) & Mode 1 Punch-In (`10`) Entry Targets**: `StudentWorkspaceShell` (`08`) now replaces the temporary `/profile` student redirect; tapping `Scan Class QR Code` or a Mode 1 session currently displays a placeholder snackbar until Features `09` and `10` are built.
3. **Mocked OS Permissions in Production DI**: `AppProviders.create()` defaults `DevicePermissionsService` to `MockDevicePermissionsService()` (`lib/app/providers/app_providers.dart` line 51). Production must use a real `permission_handler` / `geolocator` implementation.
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
