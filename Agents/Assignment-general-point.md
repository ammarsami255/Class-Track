# Assignment General Overview (`Assignment-general-point.md`)

> **Note:** This document summarizes `Assign-pdf/Mobile Programming II Assignment 2 2026.pdf` (6 pages) to help agents quickly understand the whole assignment. It does **not** replace the original PDF, which remains the ultimate authority.

---

## 1. Course & Assessment Metadata

- **Course / Unit:** `ICT - D - 412` — Mobile Programming II (Page 1)
- **Qualification:** Bachelor of Technology in Information Technology (S/W Development Track, Year 4) (Page 1)
- **Institution:** New Cairo Technological University (NCTU) — Faculty of Industry and Energy Technology
- **Assignment:** Assignment 2 (`Hand out date: 8-12-2026`, `Hand in date: 20-12-2026`) (Page 1)
- **Assessor / Internal Verifier / Coordinator:** Dr. Amany Arafa (Assessor), Dr Ayat (IV), Dr Usama Tharwat (Program Coordinator) (Page 1)
- **Learning Outcomes Assessed:**
  - **LO3:** Animations (`P5`), AI Capability (`P6`), Animation & AI Performance Analysis (`M3`), On-Device vs. Cloud AI Evaluation (`D3`).
  - **LO4:** Unit & Widget Testing (`P7`), Mobile Security Risks & Protections (`P8`), Coverage & Attack-Surface Analysis (`M4`), Critical Quality & Security Evaluation (`D4`).
- **Team vs. Individual Submission Rule (Page 2):** ClassTrack is developed in teams of 4–6 students, **but the technical report (`Task No.01`, `R1`–`R10`) and handwritten exam (`Task No.02`, `Q1`–`Q16`) must be written and submitted individually**, stating the student's own contribution and including screenshots from their running app showing their own name or student ID (e.g., on the Profile screen).

---

## 2. Problem Statement & Application Idea

Universities using paper-based attendance sheets suffer from proxy sign-ins where a student signs in for an absent friend outside the classroom (Page 2).  
**ClassTrack – Smart Mobile Attendance and Quiz System** is a single Flutter mobile application serving both **Teachers** and **Students**, backed by Firebase (`Authentication`, `Cloud Firestore`, and where applicable `Storage`), enforcing a **2-minute (`120s`) time-boxed classroom attendance session** validated by GPS proximity (`allowedRadius`) and backend security rules (Pages 2–3).

---

## 3. Target Users & Core Workflows

### Teacher Role
1. Signs up or signs in via Firebase Authentication (`FR1`).
2. Creates a class and receives a class join code (`FR2`).
3. Views class details and enrolled students (`FR2`, Stitch `04_class_details`).
4. Starts a **2-minute attendance session** from inside the classroom (`FR3`):
   - Selects **Mode 1 (Location Punch-In)** or **Mode 2 (Location-Restricted Quiz)**.
   - Configures allowed GPS radius (e.g., `25m`, Stitch `05` shows `15m`, `25m`, `50m`, `100m`).
   - Records teacher GPS coordinates, `startTime`, and `expiryTime = startTime + 2 minutes`.
   - For Mode 2, creates a **5-question multiple-choice quiz** (`FR5`, Stitch `06_quiz_editor`).
5. Monitors the live attendance list via a Firestore real-time stream (`FR8`, Stitch `07_live_attendance_dashboard`) and reviews quiz results after session closes.

### Student Role
1. Signs up or signs in via Firebase Authentication (`FR1`).
2. Joins a class using the teacher's join code (manually or via QR code scan — Stitch `08` & `09`) (`FR2`).
3. Views enrolled classes and active attendance sessions (Stitch `08`).
4. Participates in the active 2-minute session:
   - **Mode 1 – Location Punch-In (`FR4`):** Grants location permission, gets current GPS location, views distance to teacher, taps `PUNCH IN`, and receives clear feedback (`accepted`, `outside the area`, `session expired`, or `already recorded`).
   - **Mode 2 – Location-Restricted Quiz (`FR5`):** Meets the GPS radius requirement, sees the live countdown timer, answers all 5 required MCQs, submits before expiry, and views their score out of 5 and attendance status (Stitch `11`, `12`).

---

## 4. Attendance Modes Summary

| Aspect | Mode 1 – Location Punch-In | Mode 2 – Location-Restricted Quiz |
|---|---|---|
| **Trigger** | Teacher starts Mode 1 session (`FR3`) | Teacher creates 5-question quiz & starts Mode 2 session (`FR3`, `FR5`) |
| **Window** | 2 minutes (`expiryTime = startTime + 2 minutes`) | 2 minutes (`expiryTime = startTime + 2 minutes`) |
| **Student Input** | GPS location + `PUNCH IN` tap (`FR4`) | GPS location + answers to all 5 MCQs (`FR5`) |
| **Outcome Stored** | `attendance_records` (`present`/`rejected`/`absent`, time, location, distance) (`FR6`) | `attendance_records` (same + `quizScore`) + quiz answers/score/timestamp (`FR5`, `FR6`) |
| **Visual Reference** | `10_mode_1_location_punch_in` | `06_quiz_editor`, `11_mode_2_location_quiz`, `12_quiz_result` |

---

## 5. Architecture & Backend Overview

- **MVVM + Repository Pattern (`FR9`, Page 3):**
  - **View:** Flutter widgets; zero direct Firestore or GPS/location SDK calls.
  - **ViewModel:** `ChangeNotifier` subclasses receiving repositories via **constructor dependency injection** (`SessionViewModel(this._repo)` shown in Task 02 Q6–Q7, Page 5).
  - **Repository:** Abstracts Firebase Auth, Cloud Firestore, location services, and AI features so fake repositories can be injected during unit and widget testing (`P7`).
  - **Model:** Domain entities and serialization.
- **Backend & Security (`FR7`, `P8`, Pages 2–4):**
  - Client-only GPS or timer checks are insecure because phones can mock GPS or tamper with client state.
  - Backend validation via Firestore Security Rules (and Cloud Functions where needed) must verify session active status, expiry time, student enrollment, single-record-per-session limit, and user-owned writes.

---

## 6. Practical Requirements (`Task No.01`, Pages 2–4)

1. Complete all functional (`FR1`–`FR9`) and non-functional (`NFR1`–`NFR4`) features.
2. Implement **Animations (`P5`)**: at least 2 implicit animations + at least 1 explicit `AnimationController` + `Tween` animation with `vsync` and `dispose()`.
3. Implement **1 AI Capability (`P6`)**: either On-device ML Kit (OCR printed quiz sheet OR QR code barcode scanning) OR Cloud AI API (5 draft quiz questions from lecture title via secure backend).
4. Implement **Automated Tests (`P7`)**: at least 8 unit tests + at least 4 widget tests using fake repositories.
5. Implement **Security Hardening (`P8`)**: address at least 5 mobile security risks.
6. Write Technical Report containing outputs **`R1` through `R10`** in exact order (Page 4), including performance/AI latency benchmarks (`M3` / `R4`), AI trade-off evaluation (`D3` / `R5`), coverage/attack-surface analysis (`M4` / `R8`), critical evaluation & improvement plan (`D4` / `R9`), Git repo link, and demo video link (`R10`).

---

## 7. Theoretical Requirements (`Task No.02`, Pages 5–6)

- **16 exam-style questions (`Q1`–`Q16`)** covering Lectures 1–4:
  - Lecture 1 (`Q1`–`Q3`): Data Persistence (`SharedPreferences`, file storage via `path_provider` + `dart:io`, `SQLite`, sync vs. cloud).
  - Lecture 2 (`Q4`–`Q7`): Design Patterns (`MVVM` layers, moving logic out of `build()`, `ChangeNotifier` + `notifyListeners()`, constructor DI, MVC vs. MVVM View updates).
  - Lecture 3 (`Q8`–`Q11`): Firebase, Sensors, Location & Maps (Auth vs. AuthZ, security rules, `get()` vs. `snapshots()`/`StreamBuilder`, Geolocator permission flow & `deniedForever`, GPS accuracy `±30m` edge case).
  - Lecture 4 (`Q12`–`Q16`): Testing, Animation, Security & AI (unit test group for `isWithinRadius`, widget test flow, implicit vs. explicit animation pitfalls, 4 security risk scenarios, ML Kit vs. Cloud AI + secure request path).
- **Strict Format Rule (Page 5):** Must be **handwritten on paper** (typed/printed NOT accepted), **maximum 12 lines per answer**, numbered, scanned/photographed, and attached to the report.
