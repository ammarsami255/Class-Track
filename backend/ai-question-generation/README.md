# ClassTrack AI Question Generation Service (`backend/ai-question-generation`)

Completely standalone, Spark-compatible **Node.js (JavaScript)** backend service powering **AI-Powered Quiz Question Generation** for teachers inside ClassTrack's Quiz Editor.

> **Strict Feature Isolation:** This service shares zero source files, prompts, AI clients, configuration files, or Firestore collections with Essay Grading / Criteria Suggestion (`backend/ai-grading/`). Removing or stopping this folder has zero impact on manual quiz editing, criteria suggestion, or student quiz workflows.

---

## Architecture

1. Teacher enters **Lecture Title**, optional **Lecture Context**, **Question Types**, and **Exact Question Count (`1–20`)** inside Flutter.
2. Flutter writes a pending request to `question_generation_requests/{requestId}` (teacher-only in `firestore.rules`; students have no access and API keys never enter Flutter).
3. This standalone Node.js service claims the request via Firestore transaction, calls Google Gemini via `@google/genai`, strictly validates schema, types, MCQ option uniqueness, correct-answer index bounds, duplicate detection, and **exact requested question count** via Zod, then writes draft `questions` back onto `question_generation_requests/{requestId}`.
4. Flutter displays the generated drafts in an **editable review screen** where teachers edit, remove, regenerate individually/all, and **must explicitly tap Approve** before drafts enter the local Quiz Editor (`Save Quiz` remains manual).

---

## Setup & Running Locally

1. Install dependencies:
   ```bash
   cd backend/ai-question-generation
   npm install
   ```
2. Copy `.env.example` to `.env` (gitignored), add your Firebase Admin SDK JSON (`*firebase-adminsdk*.json` or `service-account-key.json`), and supply your Gemini API key via `Api_KEY` (from `Api_KEY.example`) or `GEMINI_API_KEY` in `.env`.
3. Run offline tests:
   ```bash
   npm test
   ```
4. Start the service:
   ```bash
   npm start
   ```
