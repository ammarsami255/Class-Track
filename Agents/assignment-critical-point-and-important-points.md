# Assignment Critical & Important Points (`assignment-critical-point-and-important-points.md`)

> **Authority:** Extracted directly from `Assign-pdf/Mobile Programming II Assignment 2 2026.pdf` (Pages 1–6). Every requirement preserves its original ID and page reference.

---

## 1. Requirement Classification Legend

1. **Mandatory Assignment Requirement:** Explicitly required by `FR1`–`FR9`, `NFR1`–`NFR4`, `P5`–`P8`, `M3`–`M4`, `D3`–`D4`, `R1`–`R10`, or `Task No.02`.
2. **Recommendation (`Recommendation – not an explicit assignment requirement`):** Best-practice or implementation choice consistent with the assignment where the PDF leaves specifics open.
3. **Technical Decision Not Specified:** Choice left to the team (e.g., Provider vs. raw `ChangeNotifier`, exact radius preset list, choice of ML Kit feature vs. Cloud AI).
4. **Needs Verification:** Ambiguity between the PDF and Stitch designs or infrastructure constraints.

---

## 2. Mandatory Functional Requirements (`FR1`–`FR9`)

| ID | Requirement Summary | Source | Critical Details & Grading Impact |
|---|---|---|---|
| **FR1** | Sign up and sign in with Firebase Authentication; store role (`teacher` or `student`) in `users` collection and open the correct role home screen. | PDF p. 2 | Users must not be able to escalate their own role. Screenshots must show real student name or ID (e.g., on Profile screen, p. 2). |
| **FR2** | Teacher creates a class and gets a join code; student joins the class using the join code (`classes` and `enrollments` collections). | PDF p. 2 | Both `classes` and `enrollments` are explicitly named. Student enrollment must validate the join code. |
| **FR3** | Teacher starts a session (Mode 1 or Mode 2), sets radius, and app saves teacher's GPS location, `startTime`, and `expiryTime = startTime + 2 minutes` (`attendance_sessions`). | PDF p. 3 | Session window MUST be 2 minutes (`120` seconds). `expiryTime` is calculated from `startTime`. |
| **FR4** | **Mode 1 (Location Punch-In):** Student asks for location permission, gets current position, sees distance to teacher, and taps `PUNCH IN`. Clear message shown for: accepted, outside the area, session expired, or already recorded. | PDF p. 3 | All 4 outcomes must be explicitly handled and visible in UI (plus GPS off/denied cases per NFR3). |
| **FR5** | **Mode 2 (Location-Restricted Quiz):** Five multiple-choice questions are created in app and stored in Firestore. Countdown timer shown; all 5 answers required; score out of 5 calculated and saved. | PDF p. 3 | Quiz MUST contain **5** multiple-choice questions; submission blocked until all 5 are answered (also verified in `P7` widget test example, p. 4). |
| **FR6** | Each attempt is saved once in `attendance_records` with time, location, distance, status (`present` / `rejected` / `absent`), and `quizScore` (Mode 2). | PDF p. 3 | Must enforce **one record per student per session**. |
| **FR7** | **Backend validation:** Firestore Security Rules (or a Cloud Function) allow a record only if: (1) session is active (and unexpired, p. 2), (2) student is enrolled, (3) student has no record yet, and (4) student writes only his/her own record. | PDF pp. 2–3 | Client-only validation fails `FR7` and `P8`. Scenario (p. 2) also notes backend check of time, enrolment, distance, and one record per student. |
| **FR8** | Teacher dashboard shows the attendance list in real time (`stream`) and quiz results after the session closes. | PDF p. 3 | Must use a real-time Firestore stream (`snapshots()`), not one-shot `get()` (reinforced in Task 02 Q9, p. 5). |
| **FR9** | Code follows **MVVM with the Repository pattern**: no Firestore or location code inside widgets; ViewModels receive repositories through constructors. | PDF p. 3 | Violating `FR9` (e.g., calling `FirebaseFirestore` or `Geolocator` inside `Widget.build()`) directly contradicts Task 02 Q5 and FR9. |

---

## 3. Mandatory Non-Functional Requirements (`NFR1`–`NFR4`)

| ID | Requirement Summary | Source | Practical Implications |
|---|---|---|---|
| **NFR1** | **Performance:** Animations run smoothly (target 60 fps) and UI never freezes while waiting for network or AI feature. | PDF p. 3 | Async calls in ViewModels/repositories must not block the UI thread; measured in `R4` (M3) via Flutter DevTools / Performance Overlay. |
| **NFR2** | **Security:** No secret key in source code or bundled `.env` file; HTTPS only; only needed permissions (location while in use; camera only if used). | PDF p. 3 | Critical for `P8` and Task 02 Q15. Keep any Cloud AI key on a secure backend, not in Flutter code or `.env` assets. |
| **NFR3** | **Reliability:** Errors (no internet, location off, permission denied, session expired) handled with clear message, never a crash. | PDF p. 3 | Maps directly to Stitch `13_error_edge_cases` and Task 02 Q10. |
| **NFR4** | **Usability:** Clear status colours and messages; countdown is always visible during a session. | PDF p. 3 | Countdown must remain sticky/visible during Mode 1 and Mode 2 sessions. |

---

## 4. Assessment Criteria Requirements (`LO3` & `LO4`, Pages 1–4)

> **CRITICAL GRADING RULE (PDF Page 5):** Merit and Distinction outputs (`R4`, `R5`, `R8`, `R9`) are assessed **ONLY if the Pass outputs (`R2`, `R3`, `R6`, `R7`) of the same learning outcome are complete**. Every claim in `R4` and `R8` must be backed by actual measured results or tool outputs (screenshots/tables).

### LO3 — Animations & AI Capability
- **P5 (Animation — Mandatory, PDF pp. 1, 3):**
  - At least **2 implicit animations** (examples given: `AnimatedContainer` turning `PUNCH IN` button green/red; `AnimatedOpacity` or `AnimatedSwitcher` for `"Session Active"` banner).
  - At least **1 explicit animation** using `AnimationController` with a `Tween` (examples given: circular countdown ring `120 s` → `0 s`, or short shake on rejected punch-in). Controller MUST pass `vsync` (`SingleTickerProviderStateMixin` / `TickerProviderStateMixin`) and MUST be disposed in `dispose()`.
- **P6 (AI Capability — Mandatory, choose 1 option, PDF pp. 1, 3):**
  - **Option A — On-device (ML Kit):**
    - Teacher scans a printed quiz sheet with text recognition (OCR) to fill the quiz editor, **OR**
    - Student scans the class join QR code with barcode scanning (matches Stitch `09_qr_code_scanner`).
  - **Option B — Cloud AI API:**
    - Teacher enters a lecture title and receives 5 draft quiz questions from an LLM; API key MUST stay on a secure backend (Cloud Function or Firebase AI Logic); teacher reviews/edits questions before saving.
- **M3 (Performance Analysis, PDF pp. 1, 4):**
  - Measure frame rate / jank during animations (Flutter DevTools or Performance Overlay).
  - Measure AI latency over **10 runs** (average, minimum, maximum).
  - Document offline behavior and explain animation + AI impact on UX.
- **D3 (AI Evaluation, PDF pp. 1, 4):**
  - Compare on-device vs. cloud AI for ClassTrack across **accuracy, privacy, cost, offline use, and user experience**, then justify one recommendation.

### LO4 — Testing & Security
- **P7 (Testing — Mandatory, PDF pp. 2, 4):**
  - At least **8 unit tests** covering: radius check (including exact boundary `distance == radius`), session expiry, one-record-per-student rule, quiz score, and at least one ViewModel tested with a fake repository (hand-written fake or Mockito).
  - At least **4 widget tests** covering screens (e.g., `PUNCH IN` displays `"Outside allowed area"` when fake repository rejects; quiz submit button disabled/blocked until all 5 questions are answered).
- **P8 (Security — Mandatory, PDF pp. 2, 4):**
  - Identify at least **5 security risks** in ClassTrack — MUST include: (1) insecure storage, (2) exposed API keys, (3) insecure network traffic, (4) client-only validation, and (5) fake (mock) GPS location.
  - Apply a suitable protection for each (e.g., Security Rules, Maps/Firebase API key restrictions, `flutter_secure_storage`, HTTPS, least-privilege permissions, mock-location check).
- **M4 (Coverage & Attack-Surface Analysis, PDF pp. 2, 4):**
  - Run `flutter test --coverage` and report coverage `%` per main file + untested paths.
  - Analyze full attack surface (inputs, network calls, stored data, permissions) and weaknesses found.
- **D4 (Critical Evaluation, PDF pp. 2, 4):**
  - Evaluate overall quality and security and produce a prioritized improvement plan (`priority`, `problem`, `impact`, `effort`, `proposed action`, `justification`).

---

## 5. Required Technical Report Outputs (`R1`–`R10`, Page 4)

The individual technical report MUST contain `R1` through `R10` **in exact order**, each under its own heading:
- `R1`: Requirements & design table (`FR1`–`FR9`, `NFR1`–`NFR4`), MVVM + Repository class diagram, Firestore collections used.
- `R2`: Animation code (2+ implicit, 1+ explicit) + explanation + start/end screenshots or GIF (`P5`).
- `R3`: AI feature package/service + calling code + input/output UI screenshots (`P6`).
- `R4`: Performance table (FPS/jank during animations, 10-run AI latency min/avg/max, offline behavior) (`M3`).
- `R5`: On-device vs. Cloud AI comparison & justified recommendation (`D3`).
- `R6`: Test table (8+ unit, 4+ widget), fake repository code, and screenshot of passing `flutter test` output (`P7`).
- `R7`: Security table (5+ risks with location, threat, protection) + evidence (`firestore.rules`, API key settings) (`P8`).
- `R8`: `flutter test --coverage` output + untested paths + attack-surface analysis (`M4`).
- `R9`: Critical quality/security evaluation + prioritized improvement plan (`D4`).
- `R10`: Appendix (Git repository link, demo video link covering Mode 1, Mode 2, animations, AI feature, and personal contribution statement).

---

## 6. Handwritten Task No.02 Rules (Pages 5–6)

- All **16 questions (`Q1`–`Q16`)** MUST be **handwritten on paper**, max **12 lines per answer** (including diagrams/code), clearly numbered, scanned/photographed, and attached to the report. Typed or printed answers are explicitly rejected (Page 5).
- Key technical details surfaced in `Q1`–`Q16` that align with implementation:
  - **Q1–Q3:** `SharedPreferences` vs. local file (`path_provider` + `dart:io`) vs. `SQLite` vs. cloud Firebase.
  - **Q4–Q7:** MVVM layers for Punch-In (`View` → `ViewModel` → `Repository` → `Model`), `ChangeNotifier` + `notifyListeners()`, constructor DI (`SessionViewModel(this._repo)`).
  - **Q8–Q11:** Auth vs. AuthZ; Firestore stream (`snapshots()`) + `StreamBuilder` for live dashboard; Geolocator permission sequence (`isLocationServiceEnabled` → `checkPermission` → `requestPermission` → handle `denied` / `deniedForever`); GPS accuracy boundary example (`distance = 47m`, `radius = 50m`, `accuracy = ±30m` — true position could be up to `77m` away, requiring backend/accuracy policy).
  - **Q12–Q16:** `isWithinRadius(double distance, double radius)` unit test group (including `distance == radius`), widget test (`pumpWidget`, `find`, `tap`, `pump`, `expect`), `AnimationController` pitfalls (forgetting `dispose()`, missing `vsync`), API key / `SharedPreferences` / HTTP security risks, QR ML Kit vs. Cloud AI comparison.

---

## 7. Distinction: Mandatory vs. Recommended vs. Unspecified vs. Unclear

| Item | Classification | Notes |
|---|---|---|
| Firebase Auth, Cloud Firestore, MVVM, Repository Pattern, Constructor DI, `ChangeNotifier`, 2-min sessions, 5-question quiz, 2 implicit + 1 explicit animation, 1 AI feature, 8+ unit + 4+ widget tests, 5+ security risks, `R1`–`R10`, handwritten `Q1`–`Q16` | **Mandatory Assignment Requirement** | Explicitly specified in PDF pp. 1–6. |
| `provider` package for DI/exposing `ChangeNotifier` | **Recommendation – not an explicit assignment requirement** | PDF uses `ChangeNotifier` in examples (p. 5) without mandating `provider` by name; existing codebase already uses `provider: ^6.1.6`. |
| Choosing ML Kit Barcode Scanning (`09_qr_code_scanner`) vs. ML Kit OCR vs. Cloud AI Quiz Generator (`P6`) | **Technical Decision (Pick 1 of 2 in PDF p. 3)** | Stitch `09_qr_code_scanner/code.html` explicitly designs ML Kit QR scanning; `06_quiz_editor` has no AI prompt/OCR button yet. |
| Whether `Quiz Results` tab is hidden during an active session or shown live | **Unclear — Needs Verification** | `FR8` (p. 3) says "quiz results after the session closes", whereas Stitch `07_live_attendance_dashboard` shows both `Attendance` and `Quiz Results` tabs during `SESSION ACTIVE · 01:18`. |
| Handling GPS accuracy (`47m ± 30m` vs `50m` radius from Task 02 Q11) | **Unclear — Needs Verification** | Policy decision required: strict check (`distance <= radius` vs. `distance + accuracy <= radius` vs. flagging low-accuracy readings). |
| Using Firebase Storage | **Technical Decision — Currently Not Required** | PDF scenario mentions Storage (p. 2), but no functional requirement (`FR1`–`FR9`) or Stitch screen (`01`–`13`) uploads images/files, and `class-track-13e3a` is on Spark plan without Storage initialized. |
| Handling Firebase Auth client API keys (`NFR2` / `P8`) | **Needs Careful Documentation** | Firebase client config keys in `lib/firebase_options.dart` are public app identifiers (not secret LLM keys), whereas `NFR2`/`P8` require restricting API keys in Google Cloud Console and keeping any LLM/Maps secret keys off the client. |
