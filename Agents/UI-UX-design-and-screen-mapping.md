# ClassTrack — UI/UX Design System and 15-Screen Mapping

This document is the UI/UX implementation reference for all frontend agents working on **ClassTrack**.

> **MANDATORY RULE FOR ALL UI/FRONTEND AGENTS:**
> The HTML/CSS files inside `stitch_classtrack_mobile_app_ui_ux_design/` and the shared tokens in `classtrack_nctu_design_system.md` represent the **approved application design**.
> Future agents MUST reproduce these exact designs using **native Flutter widgets** (`Scaffold`, `SafeArea`, `CustomScrollView`/`SingleChildScrollView`, `LayoutBuilder`, Flutter vector painting / Material icons, `qr_flutter`) and reuse `lib/core/theme/` + `lib/core/widgets/`.
> **NEVER** use a `WebView`, embed HTML/screenshots as backgrounds, switch to light/generic Material 3 styling, or invent an alternative visual aesthetic. Read [README.md](./README.md) and [don't-edit-what.md](./don't-edit-what.md) first.

---

## 1. Shared Visual Design System Summary (`classtrack_nctu_design_system.md`)

Verified implemented in `lib/core/theme/` (`app_colors.dart`, `app_typography.dart`, `app_spacing.dart`, `app_theme.dart`) and `pubspec.yaml` (`Inter` fonts):

### Color Palette (`AppColors` — Dark Navy Tonal Stepping, Zero Drop Shadows/Gradients)
| Token | Hex | Intended Usage |
|---|---|---|
| `background` / `onBackground` | `#060D24` / `#FFFFFF` | App canvas background and primary text |
| `surface` / `onSurface` | `#0D1942` / `#FFFFFF` | Grouped cards, panels, input surfaces |
| `surfaceElevated` / `onSurfaceElevated` | `#111F46` / `#FFFFFF` | Elevated sticky headers, dialogs, bottom navigation bar |
| `onSurfaceVariant` | `#94A3B8` | Muted metadata, subtitles, helper captions, inactive nav items |
| `primary` / `onPrimary` | `#F59E0B` / `#060D24` | Amber-Gold primary CTAs, active tabs/selections, key highlights |
| `primaryContainer` / `onPrimaryContainer` | `#2B2111` / `#F59E0B` | Active radio card highlights and warning/amber badges |
| `secondary` / `onSecondary` | `#2563EB` / `#FFFFFF` | Cobalt Blue secondary controls |
| `secondaryContainer` / `onSecondaryContainer` | `#13265A` / `#93C5FD` | Secondary highlights and chips |
| `success` / `successContainer` / `onSuccessContainer` | `#10B981` / `#0B292F` / `#34D399` | `PRESENT`, `GRANTED`, completed indicators, verified status |
| `error` / `errorContainer` / `onErrorContainer` | `#EF4444` / `#2E1528` / `#FCA5A5` | `REJECTED`, validation errors, outside-radius states, expired errors |
| `info` / `infoContainer` / `onInfoContainer` | `#38BDF8` / `#0E2949` / `#7DD3FC` | Telemetry / informational pills |
| `outline` / `outlineVariant` | `#24345D` / `#18254A` | 1px card/input borders and hairline dividers |

### Typography (`AppTypography` — `Inter` Font Family + `FontFeature.tabularFigures()`)
- Font assets bundled locally in `pubspec.yaml` (`Inter` Regular, Medium, SemiBold, Bold).
- Scale: `timerLg` (`32px / w700`, `tnum` tabular figures for countdowns), `headlineLg` (`24px / w700`), `headlineMd` (`20px / w600`), `titleLg` (`18px / w600`), `titleMd` (`16px / w600`), `bodyLg` (`16px / w400`), `bodyMd` (`14px / w400`), `bodySm` (`13px / w400`, muted `#94A3B8`), `labelLg` (`14px / w600`), `labelMd` (`12px / w500`).

### Spacing, Layout Grid, Radii & Motion (`AppSpacing`, `AppRadii`, `AppDurations`, `AppCurves`)
- **Viewport target:** Mobile-first `390×844` baseline; tested against `360×800`, `375×812`, `390×844`, `430×932`.
- **Spacing (`8px` grid):** `xs = 4`, `sm = 8`, `md = 16`, `lg = 24`, `xl = 32`, `xxl = 48`; `pageX = 16`.
- **Radii:** `sm = 8`, `md = 12`, `lg = 16`, `xl = 20`, `full = 9999`.
- **Motion (`P5` Alignment):** `stateChange = 120ms` (`Curves.easeOut`), `surfaceEnter = 220ms` (`Cubic(0.2, 0, 0, 1)`), `surfaceExit = 150ms` (`Cubic(0.3, 0, 1, 1)`). Design system rule: **avoid ambient/continuous pulsing loops**; animate meaningful state changes cleanly.

### Shared Reusable Flutter Widgets Already Available (`lib/core/widgets/`)
- `AppBottomNavBar` (`app_bottom_nav_bar.dart`): 2-tab footer (`Classes`, `Profile`).
- `AppPrimaryButton` & `AppSecondaryButton` (`app_buttons.dart`): Amber-Gold primary & outlined dark-surface secondary buttons (`48px` / `44px` min height).
- `AppGroupedCard` (`app_grouped_card.dart`), `AppStatusBadge` (`app_status_badge.dart`), `AppTextField` (`app_text_field.dart`), `NctuLogoMark` (`nctu_logo_mark.dart`), `AppErrorBanner` / `AppLoadingView` / `AppErrorStateView` (`state_feedback_views.dart`), `HistoryFilterTabs` (`lib/features/class_history/views/widgets/history_filter_tabs.dart`).

### Design Documentation Note (Verified Gap)
`classtrack_nctu_design_system.md` references separate `components/*.html` files, which **do not exist** in `stitch_classtrack_mobile_app_ui_ux_design/`. Instead, shared UI components are implemented inline across the 13 `*/code.html` files with `data-component-id` attributes.

---

## 2. Complete Mapping of All 15 Stitch Design Folders

| # | Stitch Folder (`stitch_classtrack_mobile_app_ui_ux_design/...`) | Role(s) | Related Assignment Reqs | Current / Target Flutter Feature | Current Migration Status |
|---|---|---|---|---|---|
| 01 | `01_authentication/code.html` | Teacher & Student | `FR1`, `FR9`, `P5`, `P8` | `lib/features/authentication/` (`AuthenticationScreen`) | **Implemented** (`AnimatedContainer` tabs & role selector; routes Student -> `08`) |
| 02 | `02_profile_identity/code.html` | Teacher & Student | `FR1`, `NFR3`, Report Student Name/ID visibility (`p. 2`) | `lib/features/profile_identity/` (`ProfileIdentityScreen`, `NativeDevicePermissionsService`) | **Implemented** (Live OS `permission_handler` wired in `AppProviders.create()`) |
| 03 | `03_teacher_classes_home/code.html` | Teacher | `FR2`, `NFR4` | `lib/features/teacher_classes/` (`TeacherClassesHomeScreen`, `CreateClassDialog`) | **Implemented** |
| 04 | `04_class_details/code.html` (`04_class_details.html`) | Teacher | `FR2`, `FR3`, `FR8` | `lib/features/class_details/` (`ClassDetailsScreen`, `ProjectorQrDialog`) | **Implemented** (`Launch Session` -> `05`; `Session & Quiz History` -> `14`; active session `Open Live Attendance Dashboard` -> `07`) |
| 05 | `05_start_attendance_session/code.html` | Teacher | `FR3`, `FR6`, `P5` (`AnimatedSwitcher` + `AnimatedContainer`) | `lib/features/attendance/` (`StartSessionScreen`, `StartSessionViewModel`, `LocationService`) | **Implemented** (Navigates directly to `07_live_attendance_dashboard`) |
| 06 | `06_quiz_editor/code.html` | Teacher | `FR5`, `P6` (if Cloud AI chosen) | `lib/features/quiz/` (`QuizEditorScreen`, `QuizEditorViewModel`, `QuizSettingsSheet`) | **Implemented** (`1..50` Qs, 6 types, Settings, & Preview) |
| 07 | `07_live_attendance_dashboard/code.html` | Teacher | `FR7`, `FR8`, `NFR4` | `lib/features/attendance/` (`LiveAttendanceDashboardScreen`, `LiveDashboardViewModel`) | **Implemented** (Real-time streams + `FR8` close unlock) |
| 08 | `08_student_classes_home/code.html` (`08_student_classes_home.html`) | Student | `FR2`, `FR4`, `FR5` | `lib/features/student_classes/` (`StudentClassesHomeScreen`, `StudentClassesViewModel`, `StudentEnrolledClassItem`) | **Implemented** (`StudentWorkspaceShell`, active `Open Session` + `History` -> `10`/`11`/`15`, clickable idle cards -> `15`, `Join Class` modal) |
| 09 | `09_qr_code_scanner/code.html` | Student | `FR2`, `P6` (ML Kit QR), `NFR3` | `lib/features/qr_scanner/` (`QrCodeScannerScreen`, `QrScannerViewModel`, `mobile_scanner`) | **Implemented** (ML Kit barcode scanner, torch toggle, `CODE DETECTED`, camera denial recovery) |
| 10 | `10_mode_1_location_punch_in/code.html` | Student | `FR4`, `FR6`, `P5` (`AnimationController` ring + `AnimatedContainer`), `NFR3` | `lib/features/attendance/` (`Mode1LocationPunchInScreen`, `Mode1PunchInViewModel`) | **Implemented** (Explicit `AnimationController` countdown ring + all 5 states + GPS telemetry) |
| 11 | `11_mode_2_location_quiz/code.html` | Student | `FR5`, `FR6`, `NFR2` | `lib/features/quiz/` (`LocationQuizScreen`, `LocationQuizViewModel`) | **Implemented** (Adaptive 6-type quiz, duplicate `FR6` guard, `watchSession` expiry, inline GPS & Screen 13 recovery; from `08` or `06` Preview) |
| 12 | `12_quiz_result/code.html` | Student | `FR5`, `FR8` | `lib/features/quiz/` (`QuizResultScreen`) | **Implemented** (Marks, %, pending-review badge, answer/explanation cards, empty breakdown fallback) |
| 13 | `13_error_edge_cases/code.html` | Teacher & Student | `NFR3`, `FR4`, `FR6`, `Task No.02` (`Q10`) | `lib/features/error_edge_cases/` (`ErrorEdgeCaseView`, `ErrorEdgeCaseScreen`, `ErrorEdgeCaseViewModel`) | **Implemented** (All 6 recovery states: `GPS Off`, `GPS Denied`, `GPS Permanent`, `Camera Denied`, `No Internet`, `Expired` + Screen 11 & `AppRoutes.errorEdgeCase` wiring) |
| 14 | `14_teacher_class_history/code.html` | Teacher | `FR2`, `FR7`, `FR8` | `lib/features/class_history/` (`TeacherClassHistoryScreen`, `TeacherClassHistoryViewModel`) | **Implemented** (Summary strip, `All/Quizzes/Punch-In` filter, expandable breakdowns, links to `07`) |
| 15 | `15_student_class_history/code.html` | Student | `FR2`, `FR5`, `FR6` | `lib/features/class_history/` (`StudentClassHistoryScreen`, `StudentClassHistoryViewModel`) | **Implemented** (Personal attendance & quiz avg, filter tabs, `PRESENT`/`REJECTED`/`ABSENT` cards, `Review Answers` -> `12`) |

---

## 3. Detailed Specification per Stitch Folder

### `01_authentication` (`01_authentication/code.html`)
- **Purpose & Role:** Sign In / Sign Up & Role selection (`Student` / `Teacher`).
- **UI Elements & Assets:** Inline SVG NCTU crest (`NctuLogoMark`), Sign In / Sign Up segmented toggle, Student / Teacher role selection cards, conditional `Full Name` & `Student ID` / `Staff ID` inputs on Sign Up, `Email` + `Password` (with visibility toggle) + `Forgot password?` action, footer (`Academic Term 2026/27`, `v2.4`).
- **Dependencies:** `AuthenticationViewModel` -> routes Teacher to `TeacherWorkspaceShell` (`03`) and Student to `StudentWorkspaceShell` (`08`).

### `02_profile_identity` (`02_profile_identity/code.html`)
- **Purpose & Role:** Shared user identity, NCTU Academic ID card (satisfies screenshot proof requirement), OS Permissions status (`Location Services`, `Camera Access` with `GRANTED`/`DENIED` badge), `Sign Out` button, 2-tab bottom nav (`Classes`, `Profile`).
- **Implementation Note:** Production `AppProviders.create()` injects `NativeDevicePermissionsService` (`permission_handler: ^13.0.2`), while `createForTesting()` uses `MockDevicePermissionsService`.

### `03_teacher_classes_home` (`03_teacher_classes_home/code.html`)
- **Purpose & Role:** Teacher dashboard displaying teacher identity header (`Dr. Karim El-Sayed · Teacher · FAC-1042`), `My Classes`, `+ Create Class` button, class cards (e.g., `CS402` with live `01:18` countdown badge & `34 students`, `IT310`, `SE204`), `create-class-modal` (`Course Code`, `Course Name`, `Section`), and 2-tab bottom nav.
- **Note:** Flutter implementation (`TeacherClassesHomeScreen`, `CreateClassDialog`) uses live Firestore data (`ClassRepository`) rather than hardcoded counts.

### `04_class_details` (`04_class_details/code.html` & `04_class_details.html`)
- **Purpose & Role:** Teacher class management screen showing `< Classes` back header, course banner (`CS402 · Mobile Programming II`), QR frame (`qr_flutter`), `Join Code: CT-8492` with `Copy`/`Copied` feedback, `Share` and `Projector` buttons, `Session & Quiz History` navigation card (`Icons.history`, live summary subtitle from `AttendanceRepository`, `Icons.chevron_right`) -> `14_teacher_class_history`, `Enrolled Students` roster, and sticky `Launch Session` CTA -> `05_start_attendance_session` (plus `Open Live Attendance Dashboard` -> `07` while active).

### `05_start_attendance_session` (`05_start_attendance_session/code.html`)
- **Purpose & Role:** Teacher configures and launches a **120-second (`02:00`)** attendance session.
- **UI Elements & Interactions:**
  - Back navigation to `CS402` (`04`).
  - Two radio selection cards: **Mode 1 (Location Punch-In)** vs **Mode 2 (Location-Restricted Quiz)**.
  - Conditional/visible `Edit Quiz` row (`Lecture 7 Quick Check · 5 of 5 questions ready`) linking to `06_quiz_editor`.
  - Four radius option pills: `15m`, `25m`, `50m`, `100m`.
  - GPS telemetry summary card: `Teacher GPS Accuracy ±4m · Ready` (replace mock with live `geolocator` position & accuracy) + duration display `120 seconds (02:00)`.
  - Sticky `Start Session` CTA -> calls `AttendanceRepository.startSession(...)` -> navigates to `07_live_attendance_dashboard`.
- **Edge Dependency:** Must handle GPS disabled or permission denied via `13_error_edge_cases` states before starting session.

### `06_quiz_editor` (`06_quiz_editor/code.html`)
- **Purpose & Role:** Teacher builds/edits dynamic Mode 2 quizzes (defaulting to 3 questions cleanly, expandable `1..50`) with independent per-question types and settings.
- **UI Elements & Interactions:**
  - Back to `Session Setup` (`05`), `Preview` chip (launches live student preview via `AppRoutes.locationQuiz` -> `AppRoutes.quizResult`), `Settings` chip (`QuizSettingsSheet` configuring title, description, question count, auto-summed total marks, custom duration, passing %, and randomization), and completion counter badge (`X/Y complete`).
  - Horizontal `Q1..QN` stepper pills with green completion dot indicators + `Add` pill, plus per-question management bar (reorder left/right, duplicate, delete).
  - 6-type selector (`MCQ` w/ `2..10` dynamic options + single/multi-correct toggle, `True / False`, `Short Answer`, `Essay`, `Fill in Blanks` w/ `___` blank detection, `Matching` pairs), per-question marks (`points`), optional title, attachment URL, and explanation/feedback.
  - **`Generate with AI` Entry (`AppRoutes.aiQuestionGenerator`):** Launches the isolated `AiQuestionGeneratorScreen` where teachers provide a Lecture Title, optional Context/Objectives, configurable question count (`1..20`), and format filters (`MCQ`, `True / False`, `Short Answer`, `Essay`), review/edit/remove/regenerate drafts individually or as a batch, and explicitly click **Approve & Add** before drafts enter `QuizEditorViewModel` for final **Save Quiz** persistence.
  - Sticky `Save Quiz` CTA (`QuizRepository.createQuizWithQuestions()`).
- **Design Inconsistency / Decision Note:** Preserves existing NCTU flat solid button/card system with zero API keys stored on the client (`backend/ai-question-generation/` Spark-safe queue), while remaining completely isolated from `06` Essay Rubric Criteria Suggestion (`backend/ai-grading/`).

### `07_live_attendance_dashboard` (`07_live_attendance_dashboard/code.html`)
- **Purpose & Role:** Real-time teacher monitor during & after session (`LiveAttendanceDashboardScreen` & `LiveDashboardViewModel` observing `watchSession`, `watchSessionAttendanceRecords`, `watchClassEnrollments`, and `watchSessionQuizSubmissions`).
- **UI Elements & Interactions:**
  - Sticky elevated header (`AppColors.surfaceElevated`): course back link (`< CS402`), teacher identity (`Dr. Karim El-Sayed · FAC-1042`), `SESSION ACTIVE`/`SESSION CLOSED`/`SESSION EXPIRED`, `MODE 1|2 · Xm radius`, 32px tabular countdown (`MM:SS`), inline `End Session` control while active, and live summary counters (`PRESENT / REJECTED / ABSENT`, where `ABSENT` is computed dynamically from enrolled roster minus checked-in students).
  - Segmented tabs: `Attendance` and `Quiz Results`.
  - `Attendance` list: student rows styled with `PRESENT`, `REJECTED` (`Outside Xm`), and `ABSENT`.
  - `Quiz Results` panel: honors `FR8` by locking full score breakdown until session closes/expires (with `End Session & View Results` CTA and live submission count), then displaying Class Average card, 4-row Score Distribution (`5/5`, `4/5`, `3/5`, `<=2/5` for 5-pt quizzes or percentage tiers for dynamic-mark quizzes), pending manual essay note if applicable, and per-student scores.

### `08_student_classes_home` (`08_student_classes_home/code.html` & `08_student_classes_home.html`)
- **Purpose & Role:** Main workspace `Classes` tab for Students.
- **UI Elements & Interactions:**
  - Identity header (`Tariq Mansour · Student · 20231408` — dynamic logged-in student, never hardcoded), title `Enrolled Classes`, `+ Join Class` trigger.
  - Active session highlight card (`CS402`, `SESSION ACTIVE · 01:38`, mode & radius subtitle e.g. `Mode 1 · 25m`, dual horizontal CTAs: primary `Open Session` -> routes to `10` or `11` depending on session `mode`, plus secondary `History` -> routes to `15_student_class_history`).
  - Idle enrolled class cards (`IT310`, `SE204`) wrapped in `InkWell` -> routes to `15_student_class_history`, displaying trailing `Icons.chevron_right` and `{percent}% attendance · History`.
  - Modal bottom sheet (`join-sheet`): two options — `Scan Class QR Code` (opens `09_qr_code_scanner`) and `Enter Join Code Manually` (`CT-XXXX` calling `EnrollmentRepository.joinClassByCode()`).
  - 2-tab bottom nav (`Classes`, `Profile`).

### `09_qr_code_scanner` (`09_qr_code_scanner/code.html`)
- **Purpose & Role:** Student scans teacher's `CT-XXXX` QR code (`04` Projector/Detail view) to join a class.
- **UI Elements & Interactions:**
  - `Scan Class QR` header + flashlight toggle button (`flash_off` / `flash_on`).
  - Dark camera viewfinder overlay with scanning reticle frame + `"On-device detection via Google ML Kit"` label (`P6`).
  - Bottom detection confirmation card (`CODE DETECTED`, course title, `Join Code: CT-8492 · Section A`, `Join Class` primary CTA).
- **Dependencies:** Requires `CAMERA` runtime permission (falling back to `13_error_edge_cases` Camera Denied state) and ML Kit barcode scanning plugin.

### `10_mode_1_location_punch_in` (`10_mode_1_location_punch_in/code.html`)
- **Purpose & Role:** Student completes Mode 1 GPS check-in within the 120-second session window.
- **UI Elements & Animations (`P5` Target):**
  - Header: `< Classes`, student identity (`Tariq Mansour · 20231408`), course code + `ACTIVE` pill.
  - Centered **`176×176` circular SVG countdown ring** (`01:38`, `98 seconds remaining`) -> implement with explicit `AnimationController` + `Tween` + `vsync` + `dispose()` (`P5` explicit animation requirement!).
  - Telemetry info rows: `Location: 18m away`, `Allowed Radius: 25m`, `GPS Accuracy: ±5m`.
  - Interactive state transitions (`AnimatedSwitcher` recommended for 2nd `P5` implicit animation):
    1. `default`: `PUNCH IN` Amber CTA.
    2. `accepted`: `ACCEPTED · PRESENT` success card/state.
    3. `rejected`: `OUTSIDE ALLOWED AREA` (`48m away`) error state.
    4. `expired`: `SESSION EXPIRED` (`00:00`) error state.
    5. `recorded`: `ALREADY RECORDED` locked state preventing duplicate submission (`FR6`).

### `11_mode_2_location_quiz` (`11_mode_2_location_quiz/code.html`)
- **Purpose & Role:** Adaptive Student quiz runner (`LocationQuizScreen` & `LocationQuizViewModel`) for Mode 2 location-restricted quizzes within the configured session duration (also powers Quiz Editor `Preview`).
- **UI Elements & Interactions:**
  - Sticky elevated header: `$courseCode · $quizTitle`, live countdown (`MM:SS`), distance status pill (`18m / 25m · Inside area` or `Preview Mode · Scoring active`), dynamic progress counter (`$answered of $total answered`).
  - Adaptive scrollable question cards rendering MCQ (single-radio or multi-select checkboxes, optional option randomization), True/False cards, Short Answer field, multi-line Essay area, Fill-in-the-Blanks inputs, and Matching pair dropdowns, plus optional image attachment preview.
  - Sticky footer CTA (`Submit Quiz & Attendance` or `Submit Preview`), **disabled until all questions are answered and session is unexpired**, validating GPS location/expiry on live submit and transitioning to `12_quiz_result`.
- **Dependencies:** Launched live from `StudentClassesHomeScreen` (`08`) when an active Mode 2 session is present, or from Quiz Editor (`06`) `Preview`.

### `12_quiz_result` (`12_quiz_result/code.html`)
- **Purpose & Role:** Displays immediate Mode 2 dynamic score, mark breakdown, manual essay review status, and attendance verification outcome (`QuizResultScreen`).
- **UI Elements & Interactions:**
  - `Quiz Result` header, large tabular score (`X / Y pts`, percentage%), status badge (`PRESENT · VERIFIED`, `PRESENT · PENDING REVIEW`, `RECORDED · BELOW PASS`, or `PREVIEW`), metadata rows (`Location`, `Submitted` `HH:mm:ss`).
  - Question-by-question review cards (`check_circle` / `cancel` / `hourglass_top` for essays) comparing student answer vs expected answer plus optional instructor explanation feedback.
  - Return footer CTA (`Back to Quiz Editor` in preview mode, `Return to Classes` in live mode).

### `13_error_edge_cases` (`13_error_edge_cases/code.html`)
- **Purpose & Role:** Standardized native mobile recovery states across all 6 failure scenarios (`NFR3`, `FR4`, `FR6`, `Task No.02 Q10`), implemented via `SystemErrorCase`, `ErrorEdgeCaseViewModel`, reusable `ErrorEdgeCaseView`, and standalone `ErrorEdgeCaseScreen` (`AppRoutes.errorEdgeCase`) plus Screen 11 integration.
- **6 Implemented States & Primary Recovery Actions:**
  1. **GPS Off (`Location Services Disabled`)** -> `Enable Location` (`LocationService.openLocationSettings()`).
  2. **GPS Denied (`Location Permission Denied`)** -> `Enable Location` (`DevicePermissionsService.requestPermission(location)`).
  3. **GPS Permanent (`Location Permission Required`)** -> `Open App Settings` (`LocationService.openAppSettings()`).
  4. **Camera Denied (`Camera Permission Denied`)** -> `Open App Settings` (`LocationService.openAppSettings()`).
  5. **No Internet (`No Internet Connection`)** -> `Retry` (triggers retry callback).
  6. **Expired (`Session Expired`)** -> `Return to Classes` (`Navigator.pop()`).

### `14_teacher_class_history` (`14_teacher_class_history/code.html`)
- **Purpose & Role:** Teacher past-sessions & quiz summary history for a class (`TeacherClassHistoryScreen`, `TeacherClassHistoryViewModel`), opened from `ClassDetailsScreen` (`04`).
- **UI Elements & Interactions:**
  - Contextual header: `< {courseCode}` back link, `{teacherName} · {academicId}`, `Session History`, and `{courseCode} · {courseName} · {section}` subtitle.
  - 3-column summary metric strip (`Sessions`, `Attendance`, `Quiz Avg`) computed strictly from actual repository sessions, attendance records, and quiz submissions.
  - `HistoryFilterTabs` (`All (N)`, `Quizzes (N)`, `Punch-In (N)`).
  - Chronological expandable session cards (`MODE 2 · QUIZ` / `MODE 1` badge, `Present · Rejected · Absent` counts, right quiz average or attendance %, expandable student breakdown rows, and `View full session breakdown ->` navigating to `07_live_attendance_dashboard`).

### `15_student_class_history` (`15_student_class_history/code.html`)
- **Purpose & Role:** Student personal attendance & quiz history for a specific class (`StudentClassHistoryScreen`, `StudentClassHistoryViewModel`), opened from active (`History` button) or idle cards on `StudentClassesHomeScreen` (`08`).
- **UI Elements & Interactions:**
  - Contextual header: `< Classes` back link, `{studentName} · {academicId}`, `Class History`, and `{courseCode} · {courseName} · {section}` subtitle.
  - 2-column personal summary tiles (`Attendance`: `attended / countable · %`, `Quiz Average`: `avg / total · %` or `—`).
  - `HistoryFilterTabs` (`All (N)`, `Quizzes (N)`, `Punch-In (N)`).
  - Chronological session cards showing `PRESENT`, `REJECTED`, `ABSENT`, or live `ACTIVE` badge; Mode 2 cards with a submission display `Quiz Score: X / Y (pct%)` + `Review Answers` -> opens `12_quiz_result` (`QuizResultScreen`), while Mode 1 / unsubmitted rows display mode & radius metadata.
