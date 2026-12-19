# ClassTrack — Firebase Database, Rules, and Security Reference

This document centralizes all verified Firebase configuration, authentication flows, Firestore collections, queries, realtime listeners, composite indexes, Security Rules behavior, Storage decisions, and `P8` security risks for project **`class-track-13e3a`**.

> **Verification Discipline:** All collections, documents, queries, and rules listed under *Verified* sections were directly observed on live project `class-track-13e3a` and in local repository files (`firestore.rules`, `firestore.indexes.json`, `lib/features/*/repositories/`). Proposed future additions are explicitly marked **`PROPOSED`**. Never invent collections, rules, or deployed Cloud Functions. Read [don't-edit-what.md](./don't-edit-what.md) before modifying database contracts.

---

## 1. Firebase Project Information (Verified)

- **Project ID:** `class-track-13e3a` (`Class-Track`, Project Number `110113215030`)
- **Console URL:** https://console.firebase.google.com/project/class-track-13e3a/overview
- **Billing Tier:** Spark (`Billing Enabled: No`)
- **Firestore Database:** `(default)` in location `nam5`
- **Registered Apps (Verified via `firebase apps:list`):**
  - Android: `1:110113215030:android:1e180a403e03eb67ab3e97`
  - iOS: `1:110113215030:ios:61cdda1ce1120bdcab3e97`
  - Web: `1:110113215030:web:bca4053da8cd2c94ab3e97`
  - Windows: `1:110113215030:web:867d6bcad9198a8bab3e97`
- **Local Configuration Files:** `.firebaserc`, `firebase.json` (includes `hosting` serving `build/web`), `lib/firebase_options.dart`, `firestore.rules`, `firestore.indexes.json`, `lib/core/utils/firestore_helpers.dart`.
- **Firebase Hosting:** **Live** (`https://class-track-13e3a.web.app` serving `flutter build web --release --no-pub`, Deploy Job `1797447982841`).
- **Firebase Cloud Functions:** **Not deployed** (no `functions/` directory; Spark plan `Billing Enabled: No` blocks Cloud Functions deployment).
- **Firebase Storage:** **Not configured / Not used** (no user avatar uploads or file storage exist in `Assig-pdf/` or Stitch designs; do **not** add Storage dependencies or uploads unless a new requirement demands it).
- **GCP API Key Restrictions:** `Not verified – requires further investigation` (must be checked in Google Cloud Console for Android package/SHA-1 & iOS bundle restriction).

---

## 2. Authentication Flow & User Roles (Verified)

Implemented via `FirebaseAuthRepository` + `FirestoreUserRepository` (`lib/features/authentication/repositories/firebase_auth_repository.dart`, `lib/features/profile_identity/repositories/firestore_user_repository.dart`):

1. **Sign-Up:** Firebase Authentication creates the auth user (`email`/`password`), then `FirestoreUserRepository.createUserProfile()` writes `users/{uid}` with fields:
   - `uid`, `fullName`, `email` (lowercased), `role` (`'teacher'` or `'student'`), `academicId`, `createdAt` (`FieldValue.serverTimestamp()`), `updatedAt` (`FieldValue.serverTimestamp()`).
2. **Sign-In:** Firebase Auth authenticates credentials, then loads `users/{uid}` from Firestore to resolve authoritative `role` and `academicId`.
3. **Role Immutability:** `FirestoreUserRepository.updateUserProfile()` updates only `fullName`, `academicId`, and `updatedAt`, intentionally omitting `role`, `uid`, and `createdAt` to comply with immutable-role Security Rules.
4. **Auth Gap / Risk Noted:** On initial `create` of `users/{uid}`, an authenticating user can currently self-select `'teacher'` or `'student'` (matching `01_authentication/code.html` role selector cards), after which `role` is immutable. Whether Teacher account creation requires invite/verification is a pending policy decision (see [Known-issues-and-risks.md](./Known-issues-and-risks.md)).

---

## 3. Verified Existing Firestore Collections & Schema

Centralized collection names live in `FirestoreCollections` (`lib/core/utils/firestore_helpers.dart`):

### 1. `users/{uid}` *(Verified: 5 documents live)*
- Observed fields: `uid` (String), `fullName` (String), `email` (String), `role` (`"teacher"` | `"student"`), `academicId` (String), `createdAt` (Timestamp), `updatedAt` (Timestamp).
- Sample users observed: `Dr. Karim El-Sayed` (`teacher`, `FAC-1042`), `Tariq Mansour` (`student`, `20231408`), `Nourhan Adel` (`student`, `20231192`), `Ammar Sami` (`teacher`, `123456`), `ammar sami` (`student`, `123456`).

### 2. `classes/{classId}` *(Verified: 4 documents live)*
- Observed fields: `classId` (String), `courseCode` (String, uppercased e.g. `CS402`), `name` (String), `description` (String), `section` (String), `teacherId` (String), `teacherName` (String), `teacherAcademicId` (String), `joinCode` (String e.g. `CT-8492`), `enrolledCount` (int), `isActive` (bool), `activeSessionId` (String?), `activeSessionExpiry` (Timestamp?), `createdAt` (Timestamp).

### 3. `join_codes/{joinCode}` *(Verified: 4 documents live)*
- Document ID equals normalized `joinCode` (`CT-8492`, `CT-5120`, `CT-3914`, `CT-7255`).
- Observed fields: `joinCode`, `classId`, `courseCode`, `name`, `section`, `teacherId`, `teacherName`, `teacherAcademicId`, `isActive`.
- Created atomically in a `WriteBatch` alongside `classes/{classId}` in `FirestoreClassRepository.createClass()` (`lib/features/teacher_classes/repositories/firestore_class_repository.dart`). Allows direct `.doc(normalizedCode).get()` lookup without exposing private student rosters.

### 4. `enrollments/{classId}_{studentId}` *(Verified: 2 documents live)*
- Deterministic composite ID prevents duplicate enrollment (`${classId}_${student.uid}`).
- Observed fields: `enrollmentId`, `classId`, `studentId`, `studentName`, `studentAcademicId`, `teacherId`, `joinCode`, `attendancePercent`, `status` (`"active"`), `enrolledAt` (Timestamp).
- Joined atomically in `FirestoreEnrollmentRepository.joinClassByCode()` alongside `FieldValue.increment(1)` on `classes/{classId}.enrolledCount`.

### 5. `attendance_sessions/{sessionId}` *(Verified: 1 document live)*
- Observed fields: `sessionId`, `classId`, `teacherId`, `mode` (`"location_punch_in"` | `"location_restricted_quiz"`), `teacherLocation` (`{latitude: double, longitude: double}`), `allowedRadius` (double meters), `startTime` (Timestamp), `expiryTime` (Timestamp), `status` (`"active"` | `"closed"`), `quizId` (optional String).
- Created/closed in batch with updating `classes/{classId}.activeSessionId` and `activeSessionExpiry`.

### 6. `attendance_records/{sessionId}_{studentId}` *(Verified: 1 document live)*
- Deterministic composite ID enforces one record per student per session (`${sessionId}_${student.uid}`).
- Observed fields: `recordId`, `sessionId`, `classId`, `teacherId`, `studentId`, `studentName`, `studentAcademicId`, `timestamp` (Timestamp), `studentLocation` (`{latitude: double, longitude: double}`), `distance` (double meters), `status` (`"present"` | `"rejected"` | `"absent"`), optional `quizScore` (int), optional `quizTotal` (int).

### 7. `quizzes/{quizId}` + Subcollection `questions/{questionId}` *(Verified schema; supports dynamic `1..100` questions & legacy `5`-question docs)*
- `quizzes/{quizId}` fields: `quizId`, `sessionId`, `classId`, `teacherId`, `title`, `description`, `questionCount` (`int`, `1..100` in updated `firestore.rules`), `totalMarks` (double), `timeLimitSeconds` (int, default `120`), `passingScorePercent` (double, default `60.0`), `randomizeQuestions` (bool), `randomizeOptions` (bool), `createdAt` (Timestamp).
- `quizzes/{quizId}/questions/{questionId}` fields (`q_0..`): `questionId`, `order` (int), `title` (String), `prompt` (String), `type` (`"mcq"` | `"true_false"` | `"short_answer"` | `"essay"` | `"fill_in_the_blank"` | `"matching"`), `options` (`List<String>`), `allowMultipleAnswers` (bool), `correctOptionIndex` (int, legacy compat), `correctOptionIndices` (`List<int>`), `acceptedAnswers` (`List<String>`), `caseSensitive` (bool), `sampleAnswer` (optional String), `matchingPairs` (`List<{leftItem, rightItem}>`), `points` (double), `attachmentUrl` (optional String), `explanation` (optional String). *(Omitting `type` defaults safely to `'mcq'` for backward compatibility.)*

### 8. `quiz_submissions/{sessionId}_{studentId}` *(Verified schema; accepts dynamic multi-type & legacy `5`-int payloads)*
- Deterministic composite ID enforces single quiz attempt per student per session (`${quiz.sessionId}_${student.uid}`).
- Observed/supported fields: `submissionId`, `quizId`, `sessionId`, `classId`, `teacherId`, `studentId`, `studentName`, `studentAcademicId`, `answers` (`List<int>` kept for legacy `FR5`/legacy doc compat), `questionAnswers` (`List<QuizQuestionAnswer>` maps keyed by `questionId` + `type` + `selectedOptionIndices` / `textAnswer` / `blankAnswers` / `matchingSelections` / `earnedMarks` / `requiresManualReview`), `score` (int), `totalQuestions` (int), `earnedMarks` (double), `totalMarks` (double), `autoGradedMaxMarks` (double), `hasPendingManualReview` (bool), `passingScorePercent` (double), `passed` (bool), `submittedAt` (Timestamp).

---

## 4. Collection Relationships

```text
users/{uid} (teacher | student)
  ├──[teacherId]──▶ classes/{classId} ──(1:1 batch)──▶ join_codes/{joinCode}
  │                     │
  │                     ├──▶ enrollments/{classId}_{studentId}
  │                     │
  │                     └──▶ attendance_sessions/{sessionId}
  │                                ├──▶ attendance_records/{sessionId}_{studentId}
  │                                └──▶ quizzes/{quizId} ──▶ questions/{q_0..q_4}
  │                                            └──▶ quiz_submissions/{sessionId}_{studentId}
```

---

## 5. Verified Queries, Realtime Streams & Composite Indexes

### Active Queries & Realtime Streams in Repository Layer
| Repository | Method | Type | Firestore Query |
|---|---|---|---|
| `FirestoreUserRepository` | `watchUserProfile(uid)` | Stream | `_users.doc(uid).snapshots()` |
| `FirestoreClassRepository` | `watchTeacherClasses(teacherId)` | Stream | `_classes.where('teacherId', ==).orderBy('createdAt', descending: true)` |
| `FirestoreClassRepository` | `watchClassById(classId)` | Stream | `_classes.doc(classId).snapshots()` |
| `FirestoreClassRepository` | `findClassByJoinCode(code)` | Get | `_joinCodes.doc(normalizedCode).get()` |
| `FirestoreEnrollmentRepository` | `watchClassEnrollments(classId, teacherId)` | Stream | `_enrollments.where('classId', ==).where('teacherId', ==).where('status', == 'active').orderBy('enrolledAt', descending: true)` |
| `FirestoreEnrollmentRepository` | `fetchStudentEnrolledClassIds(studentId)` | Get | `_enrollments.where('studentId', ==).where('status', == 'active').orderBy('enrolledAt', descending: true)` |
| `FirestoreEnrollmentRepository` | `watchStudentEnrollments(studentId)` | Stream | `_enrollments.where('studentId', ==).where('status', == 'active').orderBy('enrolledAt', descending: true)` |
| `FirestoreAttendanceRepository` | `watchSession(sessionId)` | Stream | `_sessions.doc(sessionId).snapshots()` |
| `FirestoreAttendanceRepository` | `fetchClassSessions(classId, teacherId)` | Get | `_sessions.where('classId', ==).where('teacherId', ==).orderBy('startTime', descending: true)` |
| `FirestoreAttendanceRepository` | `watchSessionAttendanceRecords(sessionId, teacherId)` | Stream | `_records.where('sessionId', ==).where('teacherId', ==).orderBy('timestamp', descending: true)` |
| `FirestoreAttendanceRepository` | `fetchSessionAttendanceRecords(sessionId, teacherId)` | Get | `_records.where('sessionId', ==).where('teacherId', ==).orderBy('timestamp', descending: true)` |
| `FirestoreAttendanceRepository` | `fetchStudentClassAttendanceRecords(classId, studentId)` | Get | `_records.where('classId', ==).where('studentId', ==).orderBy('timestamp', descending: true)` |
| `FirestoreQuizRepository` | `fetchQuizQuestions(quizId)` | Get | `_quizzes.doc(quizId).collection('questions').orderBy('order').get()` |
| `FirestoreQuizRepository` | `watchSessionQuizSubmissions(sessionId, teacherId)` | Stream | `_submissions.where('sessionId', ==).where('teacherId', ==).orderBy('submittedAt', descending: true)` |
| `FirestoreQuizRepository` | `fetchSessionQuizSubmissions(sessionId, teacherId)` | Get | `_submissions.where('sessionId', ==).where('teacherId', ==).orderBy('submittedAt', descending: true)` |
| `FirestoreQuizRepository` | `fetchStudentClassSubmissions(classId, studentId)` | Get | `_submissions.where('classId', ==).where('studentId', ==).orderBy('submittedAt', descending: true)` |

### Composite Indexes (`firestore.indexes.json` — Verified 8 Indexes Deployed)
All 8 composite indexes declared in `firestore.indexes.json` were verified deployed on `class-track-13e3a` via `firebase firestore:indexes --project class-track-13e3a` (supporting the `classes`, `enrollments`, `attendance_sessions`, `attendance_records`, and `quiz_submissions` ordered queries above — including all Screen 14 Teacher History and Screen 15 Student History queries with zero new indexes required).

### Student Query Alignment & Class History Access (Verified Implemented)
- `EnrollmentRepository.watchStudentEnrollments(studentId)` (`FirestoreEnrollmentRepository` / `MockEnrollmentRepository`) uses the existing `(studentId, status, enrolledAt)` composite index, and `StudentClassesViewModel` pairs it with `watchClassById` and `watchSession` streams so live sessions appear immediately.
- **Screen 15 (`StudentClassHistory`) Session List Access:** Students must list `attendance_sessions` scoped to their enrolled `classId` (`where('classId', isEqualTo: classId).where('teacherId', isEqualTo: teacherId).orderBy('startTime', descending: true)`). Accordingly, `attendance_sessions` `allow list` in `firestore.rules` permits either `resource.data.teacherId == request.auth.uid` OR `isActiveEnrolledStudent(resource.data.classId)` (matching the existing `allow get` rule on `attendance_sessions` and evaluated statically when filtered by `classId`).

---

## 6. Security Rules Behavior & Backend Validation Analysis

### Verified Behavior in Deployed `firestore.rules` (Deploy Job `1797506726177`)
The deployed `firestore.rules` protects all 8 top-level collections plus the `questions` subcollection and enforces:
- Dynamic quiz creation (`questionCount >= 1 && <= 100`) and dual-format `quiz_submissions` (`questionAnswers` + `earnedMarks`/`totalMarks` OR legacy `answers: [int]`) while keeping legacy 5-question docs intact.
- **Null-Safe Deterministic `get` Checks (`endsWithOwnUidSuffix`):** `allow get` on `enrollments/{classId}_{uid}`, `attendance_records/{sessionId}_{uid}`, and `quiz_submissions/{sessionId}_{uid}` permits existence pre-checks when `resource == null` only if the doc ID ends with `'_' + request.auth.uid`; `classes`, `attendance_sessions`, and `quizzes` `allow get` rules guard `resource != null`.
- **User profiles (`users/{uid}`):** Authenticated owner reads own profile; `role` is immutable once created.
- **Classes (`classes/{classId}`) & `join_codes`:** Only the owning teacher manages class records; students can look up valid `join_codes/{code}`.
- **Enrollments (`enrollments/{classId}_{studentId}`):** Students create only their own deterministic enrollment doc (`studentId == request.auth.uid`); teachers read rosters only for their own classes.
- **Sessions & Attendance (`attendance_sessions`, `attendance_records`):**
  - Only the owning teacher starts/closes sessions.
  - Only enrolled students can submit attendance (`enrollments/{classId}_{uid}` existence checked in rules).
  - Deterministic composite ID `${sessionId}_${studentId}` + create-only rules block duplicate submissions (`FR6`).
  - Rules verify session status is `'active'`, `request.time <= session.expiryTime`, and `status == 'present'` requires `distance <= allowedRadius`.
  - Complete session `attendance_records` and `quiz_submissions` reads/streams are scoped to the owning `teacherId`; students only read their own record/submission.
  - **Teacher Essay / Submission Review (`quiz_submissions/{submissionId}` `allow update`):** Only the class teacher (`isTeacher() && resource.data.teacherId == request.auth.uid && isClassTeacher(resource.data.classId)`) may update only `['questionAnswers', 'score', 'earnedMarks', 'autoGradedMaxMarks', 'hasPendingManualReview', 'passed']` with validated numeric score/marks bounds; students cannot modify submissions after submitting.

### Critical Security Limitations & Mitigations (`P8` & `NFR2`)

| Risk Area | Current Status / Gap | Assignment Impact (`P8` / `NFR2` / `FR7`) | Mitigation Options |
|---|---|---|---|
| **1. Client-Supplied GPS Coordinates & Mock GPS** | Client reads device GPS via `GeolocatorLocationService` (`position.isMocked` rejected in Screens `05`, `10`, & `11`), and sends `{latitude, longitude}` + computed `distance` to Firestore. | Direct assignment risk: client could still craft synthetic coordinates (`distance <= allowedRadius`) without Cloud Functions. | Keep client `Position.isMocked` guard (`05`/`10`/`11`); validate server-side distance inside Cloud Function if upgraded to Blaze; document Spark-plan rules limitation explicitly in report (`R7`/`R8`). |
| **2. Quiz Answer Key Readability (`correctOptionIndex`)** | `quizzes/{quizId}/questions/{qId}` stores `correctOptionIndex` directly inside docs students read in `fetchQuizQuestions()`, and client computes `score`. | A malicious student inspecting Firestore responses could extract answers before submitting (`P8` / `FR7` backend validation). | **`PROPOSED` (Requires Blaze/Cloud Functions OR Split Collection):** Move `correctOptionIndex` into a teacher-only subcollection/field + grade via Cloud Function `submitQuizAndAttendance` (**recommended for full security**). If Spark plan stays mandatory, document clearly that client grading is a Spark-plan constraint requiring Blaze Cloud Functions in production. |
| **3. Session Expiry Client Clock Drift** | `FirestoreAttendanceRepository.startSession()` sets `startTime: FieldValue.serverTimestamp()` while `expiryTime` uses client `DateTime.now().add(duration)`. | Skewed teacher device clock can prematurely expire or over-extend a 120s session relative to Firestore `request.time`. | Use trusted server time (Cloud Function `startAttendanceSession`) or read back server `startTime` / compensate clock offset via server time check. |
| **4. Self-Selected Role on Signup** | Signup allows creating `users/{uid}` with `'teacher'` or `'student'` (immutable afterward). | A student could register a second account with `'teacher'` role. | **`PROPOSED`:** Restrict teacher signup via institutional domain allowlist/verification code or Custom Auth Claims / admin provisioning. |
| **5. Insecure Local Storage** | No `flutter_secure_storage` package configured if local tokens/sensitive state are cached outside Firebase Auth SDK. | Assignment `P8` specifically tests awareness of insecure storage (`SharedPreferences` vs secure keystore). | Keep auth tokens inside Firebase Auth SDK; use `flutter_secure_storage` for any sensitive cached values. |
| **6. Exposed API Keys & Network Security** | `lib/firebase_options.dart` contains public Firebase Web/Mobile config keys (normal for Firebase, but **GCP API key HTTP/Android/iOS restrictions not yet verified**). HTTPS is used for Firebase; Android cleartext/certificate posture unverified. | `P8` / `Task No.02` (`Q15`): exposed keys & insecure network traffic. | Verify GCP Console API key restrictions (Android SHA-1 + package, iOS bundle, HTTP referrers); ensure `usesCleartextTraffic` remains disabled in Android release config; never place Cloud AI secret keys inside Flutter Dart code (always proxy via backend). |

---

## 7. AI Essay Grading Collections, Spark Worker & Security Rules (`AIGR-01`)

### Additional Firestore Collections (`firestore.rules` Deployed on `class-track-13e3a`)

| Collection | Document ID Format | Client Access Summary | Backend / Worker Role |
|---|---|---|---|
| `essay_rubrics` | `{questionId}_v{version}` | **Teacher only** (`read`, immutable `create`, status-only `archive` update); students `false`. | Holds versioned teacher-approved Essay criteria & optional `modelAnswer` kept fixed while grading that rubric version. |
| `rubric_suggestion_requests` | Random auto-ID | **Teacher only** (`read` own requests, `create` `pending`); `update`/`delete` `false`. | Spark-safe request queue polled by `backend/ai-grading/` to return `suggestedCriteria` without auto-publishing to `essay_rubrics`. |
| `ai_grading_jobs` | `{submissionId}_{questionId}` | **Student**: read-only own job (`get`/`list` status only). **Teacher**: `read`, `create`, and retry/reset updates. | Claims `pending` Essay jobs atomically via Firestore transaction, tracks bounded retries (`attempts`/`maxAttempts`), and recovers stale `processing` locks. |
| `ai_evaluations` | `{submissionId}_{questionId}` | **Client `create`/`delete`: `false`**. **Teacher**: read & approve/modify/reject (`teacherApprovalStatus`, `evaluations`, `finalMarks`, `approvedBy`, `approvedAt`, `teacherFeedbackNote`). **Student**: read **only when `teacherApprovalStatus == 'approved'`**. | Written exclusively by local Node.js Worker (Firebase Admin SDK) after Zod + criterion-ID validation and backend `YES (100%)` / `PARTIAL (50%)` / `NO (0%)` scoring. |

Existing `quiz_submissions/{sessionId}_{studentId}` documents optionally store `approvedCriteriaFeedback`, `teacherFeedback`, and `approvedBy` inside approved Essay `questionAnswers` items while preserving 100% compatibility with MCQ, True/False, Short Answer, Fill-in-Blanks, Matching, and manual `Right` / `False` Essay grading.

---

## 8. Isolated AI Quiz Question Generation Collection & Rules (`AIQG-01`)

| Collection | Document ID Format | Client Access Summary | Backend / Worker Role |
|---|---|---|---|
| `question_generation_requests` | Random auto-ID | **Teacher only** (`get`/`list` own `teacherId` requests; `create` validated `pending` request with `lectureTitle` 2–300 chars, `questionCount` integer `1..20`, `allowedTypes` 1–4 items, and no pre-populated `questions`); `update`/`delete`: `false`. **Students**: zero access (`false`). | Completely isolated Spark-safe local Node.js worker (`backend/ai-question-generation/`) claims `pending` requests transactionally via Firebase Admin SDK, calls `@google/genai` with its own isolated API key/config, enforces exact `questionCount` & schema validation, and writes `questions` back onto the request doc only (never writing directly to `quizzes`). |


