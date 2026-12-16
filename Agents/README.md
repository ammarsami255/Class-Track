# ClassTrack — Agent Knowledge Base Entry Point

> **MANDATORY:** Every AI agent working on ClassTrack MUST read this file and follow the reading order below before inspecting or editing any code, design, or documentation file.

---

## 1. Project Overview

**Project Name:** ClassTrack – Smart Mobile Attendance and Quiz System  
**Platform:** Native Flutter mobile application (Primary target: Android; iOS-compatible layouts)  
**Academic Context:** New Cairo Technological University (NCTU) — `ICT - D - 412` Mobile Programming II, Bachelor of Technology in Information Technology (S/W Development Track, Year 4), Assignment 2 (`Hand out: 8-12-2026`, `Hand in: 20-12-2026`).  
**Core Problem:** Replace paper-based attendance (which allows proxy sign-ins) with a verified 2-minute classroom attendance system supporting **Mode 1 (Location Punch-In)** and **Mode 2 (Location-Restricted 5-Question Quiz)** across **Teacher** and **Student** roles.

---

## 2. Project Directories & Main Sources of Truth

| Source | Path / Resource | Authority |
|---|---|---|
| **Assignment PDF (Ultimate Academic Authority)** | `Assign-pdf/Mobile Programming II Assignment 2 2026.pdf` (6 pages) | Defines mandatory functional/non-functional requirements (`FR1`–`FR9`, `NFR1`–`NFR4`), LO3/LO4 criteria (`P5`–`P8`, `M3`–`M4`, `D3`–`D4`), report outputs (`R1`–`R10`), and handwritten `Task No.02` (`Q1`–`Q16`). |
| **Approved UI/UX Designs (Mandatory Visual Spec)** | `stitch_classtrack_mobile_app_ui_ux_design/` (`01`–`13` + `classtrack_nctu_design_system.md`) · [Stitch Project](https://stitch.google.com/projects/6390836056123637531) | Defines the exact screens, visual hierarchy, copy, colors, typography, spacing, radii, and interactions to implement in native Flutter widgets. |
| **Flutter Application Codebase** | `lib/` and `test/` (Package: `classtrack`, Org: `edu.nctu`) | Reflects what is currently implemented, tested, and wired. |
| **Firebase Backend Project** | Project ID: `class-track-13e3a` · [Console](https://console.firebase.google.com/project/class-track-13e3a/overview) · `firebase.json`, `firestore.rules`, `firestore.indexes.json` | Existing live Firebase project (Spark plan, `Billing Enabled: No`). Never create a new Firebase project. |
| **Multi-Agent Knowledge Base** | `Agents/` (this directory) | Shared coordination, task status, architecture decisions, and change control. |

---

## 3. Links to All Documentation Files

1. [`README.md`](./README.md) — Entry point, sources of truth, reading order, and rules.
2. [`don't-edit-what.md`](./don't-edit-what.md) — Change control, edit restrictions, protected decisions, completed work registry, and change log.
3. [`Assignment-general-point.md`](./Assignment-general-point.md) — Comprehensive overview of the assignment scenario, workflows, and deliverables.
4. [`assignment-critical-point-and-important-points.md`](./assignment-critical-point-and-important-points.md) — Detailed requirement matrix (`FR1`–`FR9`, `NFR1`–`NFR4`, `P5`–`P8`, `M3`–`M4`, `D3`–`D4`, `R1`–`R10`, `Task No.02`) with page references.
5. [`What-we-did-and-what-we-supposed-to-do.md`](./What-we-did-and-what-we-supposed-to-do.md) — Ground-truth audit of implemented vs. missing work with file-path evidence.
6. [`Project-architecture-and-decisions.md`](./Project-architecture-and-decisions.md) — MVVM, Repository Pattern, Constructor DI, Provider/ChangeNotifier, routing, and design decisions.
7. [`Firebase-database-and-security.md`](./Firebase-database-and-security.md) — Verified `class-track-13e3a` collections, Security Rules, composite indexes, streams, and security risks.
8. [`UI-UX-design-and-screen-mapping.md`](./UI-UX-design-and-screen-mapping.md) — Complete Stitch design system summary and mapping of all 13 design folders (`01`–`13`).
9. [`Agent-coordination-and-handoff.md`](./Agent-coordination-and-handoff.md) — Feature ownership, conflict prevention, and mandatory handoff protocol.
10. [`Tasks-and-progress.md`](./Tasks-and-progress.md) — Central task board tracking status, dependencies, and verification evidence.
11. [`Known-issues-and-risks.md`](./Known-issues-and-risks.md) — Active bugs, missing native permissions, Spark-plan limitations, test gaps, and decisions needing approval.

---

## 4. Mandatory Reading Order

Every agent MUST read files in this exact sequence before starting work:

1. `Agents/README.md`
2. `Agents/don't-edit-what.md`
3. `Agents/Assignment-general-point.md`
4. `Agents/assignment-critical-point-and-important-points.md`
5. Relevant feature section(s) in `Agents/What-we-did-and-what-we-supposed-to-do.md`
6. `Agents/Project-architecture-and-decisions.md`
7. `Agents/Firebase-database-and-security.md` (when working with backend, auth, Firestore, security, or real-time streams)
8. `Agents/UI-UX-design-and-screen-mapping.md` (when working with UI, animations, or screens)
9. `Agents/Agent-coordination-and-handoff.md`
10. `Agents/Tasks-and-progress.md` (and check `Agents/Known-issues-and-risks.md` for blockers/risks)

Before editing any file, always check the latest task status in [`Tasks-and-progress.md`](./Tasks-and-progress.md) and the **Completed Work Registry** in [`don't-edit-what.md`](./don't-edit-what.md).

---

## 5. Critical Rules for All Agents

1. **Preserve Stitch UI/UX Fidelity:** Future UI agents MUST open the corresponding `stitch_classtrack_mobile_app_ui_ux_design/<folder>/code.html` and `classtrack_nctu_design_system.md` and reproduce those exact designs using native Flutter widgets. Do NOT redesign screens from scratch, do NOT invent an alternative theme, and do NOT use WebViews.
2. **Respect the Assignment PDFs:** Never silently alter mandatory assignment requirements (`FR1`–`FR9`, `NFR1`–`NFR4`, `P5`–`P8`, `M3`–`M4`, `D3`–`D4`, `R1`–`R10`). If an implementation detail is not specified by the PDFs, explicitly treat and document it as a `Recommendation – not an explicit assignment requirement`.
3. **Strict MVVM + Repository + Constructor DI:** Keep UI widgets (`views/`) completely free of FirebaseAuth, Cloud Firestore, or GPS/Geolocator calls (`FR9`). ViewModels (`ChangeNotifier`) must receive repositories via constructor injection.
4. **Use Existing Firebase Project `class-track-13e3a`:** Never create a new Firebase project, and never overwrite or delete existing production data without explicit approval.
5. **Verify Before Claiming Completion:** No task or requirement may be marked `COMPLETED` without executed verification evidence (actual `flutter analyze`, `flutter test`, live Firebase verification, or runtime UI verification).
6. **Documentation Is Part of Every Task:** No agent may consider a task completed until its implementation, verification, and documentation updates (`Tasks-and-progress.md`, `What-we-did-and-what-we-supposed-to-do.md`, `Known-issues-and-risks.md`, and `don't-edit-what.md`) are complete.

---

## 6. How Agents Update Documentation & Coordinate

- Check file ownership and active tasks in [`Agent-coordination-and-handoff.md`](./Agent-coordination-and-handoff.md) and [`Tasks-and-progress.md`](./Tasks-and-progress.md) before modifying shared files.
- Follow all editing rules, protected-decision checks, status definitions, and change-log logging in [`don't-edit-what.md`](./don't-edit-what.md).
- When a task finishes, add a row to the **Change Log** in `Agents/don't-edit-what.md` citing the change type (`ADD`, `UPDATE`, `REMOVE`, `REPLACE`, `COMPLETE`, `CHECK`, `BLOCKED`, `DEFERRED`), real file paths, and observed verification evidence.
