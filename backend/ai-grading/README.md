# ClassTrack AI Essay Grading Worker (`backend/ai-grading`)

Spark-compatible local **Node.js (JavaScript)** background worker that evaluates **Essay** quiz submissions using teacher-approved multi-criterion Rubrics (`YES` / `PARTIAL` / `NO`), validates all model output with **Zod**, computes marks strictly on the backend, and persists proposed evaluations in Cloud Firestore for instructor review and approval.

---

## Architecture Overview

```text
Flutter App (Teacher approves Rubric / Student submits Essay)
   │
   ▼
Cloud Firestore (class-track-13e3a, Spark Plan — zero Cloud Functions)
   │  ▲
   │  │  polls pending submissions, rubric suggestion requests & jobs;
   │  │  claims via Firestore transaction; writes proposed ai_evaluations
   ▼  │
Local Node.js Worker (backend/ai-grading, Firebase Admin SDK)
   │
   ▼
LLMProvider Abstraction -> GeminiLlmProvider (@google/genai)
```

> **Important Operational Note:** Automatic AI essay evaluation and AI rubric criterion suggestions run **only while this local Node.js worker is running** on the developer/instructor workstation. If the worker stops, pending jobs remain safely stored in Firestore and resume automatically (with stale `processing` lock recovery) when the worker restarts.

---

## Grading Policy (`YES / PARTIAL / NO`)

- **`YES`** = **100%** of the criterion's maximum marks
- **`PARTIAL`** = **50%** of the criterion's maximum marks
- **`NO`** = **0%** marks

Marks calculation happens strictly inside Node.js (`src/scoring.js`), never inside Flutter or trusted from the LLM response. Teachers always review, optionally override any criterion (`YES` / `PARTIAL` / `NO`), and explicitly approve or reject before students see finalized grades/feedback.

---

## Setup Instructions

### 1. Prerequisites
- **Node.js `>= 20`** (`node -v`)
- **Firebase Project (`class-track-13e3a`)** Service Account private key JSON (do **not** commit to Git; `*service*account*.json` is excluded in `.gitignore`)
- **Google Gemini API Key** (free tier available from Google AI Studio: https://aistudio.google.com/apikey)

### 2. Install Dependencies
```bash
cd backend/ai-grading
npm install
```

### 3. Configure Local Environment & `Api_KEY`
For easy API key switching without editing `.env`, copy `Api_KEY.example` to `backend/ai-grading/Api_KEY` (gitignored) and paste your key on a single line (both raw keys and `GEMINI_API_KEY=...` lines work; lines starting with `#` are ignored). When present, `Api_KEY` takes precedence over `GEMINI_API_KEY` in `.env`.

Copy `.env.example` to `.env`:
```bash
cp .env.example .env
```
Edit `backend/ai-grading/.env`:
- Place your downloaded Firebase Admin SDK JSON (`class-track-13e3a-firebase-adminsdk-*.json` or `service-account-key.json`) inside `backend/ai-grading/`.
- Put your free-tier key inside `backend/ai-grading/Api_KEY` (or set `GEMINI_API_KEY` in `.env`).
- Optionally adjust `GEMINI_MODEL` (default `gemini-3.5-flash-lite`), `POLL_INTERVAL_MS`, `MAX_JOB_ATTEMPTS`, or `MAX_ANSWER_CHARS`.

---

## Running & Testing

### Run the Offline Automated Test Suite (Mocked LLM & Transactional Firestore)
```bash
cd backend/ai-grading
npm test
```
Tests cover grading math, empty/irrelevant answers, prompt injection neutralization, Zod schema rejection (malformed JSON, missing/duplicate/unknown criterion IDs, invalid statuses, score injection), timeouts, HTTP 429 rate-limit backoff retries, two-worker race protection, stale lock recovery on restart, teacher approval immutability, and rubric suggestion generation.

### Run the Local Worker Against Live `class-track-13e3a`
```bash
cd backend/ai-grading
npm start
```

---

## Firestore Schema Summary

- `essay_rubrics/{quizId}_{questionId}_v{version}` — immutable teacher-approved criteria & optional `modelAnswer` (`teacher`-only readable/writable).
- `rubric_suggestion_requests/{requestId}` — Spark-safe bridge for `"Suggest Criteria with AI"` in Quiz Editor (`teacher` create; Node.js Admin SDK fulfills).
- `ai_grading_jobs/{submissionId}_{questionId}` — transactional worker job queue (`pending`, `processing`, `awaiting_teacher_approval`, `approved`, `rejected`, `failed`, `requires_review`). Students have read-only status access to their own job and zero write access.
- `ai_evaluations/{submissionId}_{questionId}` — criterion-by-criterion AI proposal (`YES`/`PARTIAL`/`NO`, explanation, evidence, missing concepts, `proposedTotalMarks`), plus teacher approval fields (`teacherApprovalStatus`, `finalMarks`, `approvedBy`, `approvedAt`). Students can read an evaluation **only after** `teacherApprovalStatus == 'approved'`.

---

## Provider Abstraction & Free-Tier Quotas

All LLM calls route through `LlmProvider` (`src/providers/llmProvider.js`) + `providerFactory.js`. Switching from Gemini (`GeminiLlmProvider`) to another model/provider only requires adding another `LlmProvider` implementation. Note that Gemini's free tier applies per-minute request/token quotas; `429` rate limits trigger bounded exponential backoff retries up to `MAX_JOB_ATTEMPTS`.

---

## Security & Limitations

- **Prompt Injection Defense:** Student prose is sanitized (stripping control chars and escaping delimiter tags) and isolated inside `<untrusted_student_answer>` fences with explicit ignore-instructions directives, strict Zod `.strict()` schema parsing, zero LLM tool access, and zero client API keys in Flutter.
- **Worker Availability Limitation:** Because Firebase Spark (`Billing Enabled: No`) forbids Cloud Functions, grading pauses while `npm start` is offline and resumes when started again.
