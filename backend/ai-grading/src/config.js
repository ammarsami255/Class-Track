import 'dotenv/config';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const PACKAGE_ROOT = path.resolve(
  path.dirname(fileURLToPath(import.meta.url)),
  '..'
);
const REPO_ROOT = path.resolve(PACKAGE_ROOT, '..', '..');

const PLACEHOLDER_KEYS = new Set([
  'your_gemini_api_key_here',
  'replace_with_your_gemini_api_key',
]);

function parseBoundedInt(rawValue, fallback, min, max) {
  if (rawValue === undefined || rawValue === null || rawValue === '') {
    return fallback;
  }
  const parsed = Number.parseInt(String(rawValue), 10);
  if (!Number.isFinite(parsed)) {
    return fallback;
  }
  return Math.min(Math.max(parsed, min), max);
}

/**
 * Parses an `Api_KEY` file (raw key line OR `GEMINI_API_KEY=...` line).
 * Comments starting with `#` and blank lines are ignored.
 */
export function parseApiKeyFileContent(rawContent) {
  if (typeof rawContent !== 'string') return '';
  const lines = rawContent.split(/\r?\n/);
  for (const rawLine of lines) {
    const trimmed = rawLine.trim();
    if (!trimmed || trimmed.startsWith('#')) {
      continue;
    }
    let candidate = trimmed;
    const eqIdx = candidate.indexOf('=');
    if (eqIdx > 0) {
      const lhs = candidate.slice(0, eqIdx).trim().toUpperCase();
      if (lhs === 'GEMINI_API_KEY' || lhs === 'API_KEY') {
        candidate = candidate.slice(eqIdx + 1).trim();
      }
    }
    candidate = candidate.replace(/^['"]|['"]$/g, '').trim();
    if (!candidate || PLACEHOLDER_KEYS.has(candidate.toLowerCase())) {
      return '';
    }
    return candidate;
  }
  return '';
}

function readApiKeyFromDisk(apiKeyFiles) {
  for (const filePath of apiKeyFiles) {
    if (!filePath || !fs.existsSync(filePath)) {
      continue;
    }
    const content = fs.readFileSync(filePath, 'utf8');
    const parsed = parseApiKeyFileContent(content);
    if (parsed) {
      return { key: parsed, sourcePath: filePath };
    }
  }
  return { key: '', sourcePath: '' };
}

/**
 * Loads validated runtime configuration for the local AI grading worker.
 * Priority for Gemini API key: `Api_KEY` file -> `GEMINI_API_KEY` env var.
 */
export function loadConfig(
  env = process.env,
  {
    apiKeyFiles = [
      path.join(PACKAGE_ROOT, 'Api_KEY'),
      path.join(PACKAGE_ROOT, 'Api_KEY.txt'),
      path.join(REPO_ROOT, 'Api_KEY'),
      path.join(REPO_ROOT, 'Api_KEY.txt'),
    ],
  } = {}
) {
  const fromFile = readApiKeyFromDisk(apiKeyFiles);
  const envKey = (env.GEMINI_API_KEY || '').trim();
  const resolvedEnvKey = PLACEHOLDER_KEYS.has(envKey.toLowerCase())
    ? ''
    : envKey;
  const geminiApiKey = fromFile.key || resolvedEnvKey;

  return Object.freeze({
    firebaseProjectId: env.FIREBASE_PROJECT_ID?.trim() || 'class-track-13e3a',
    googleApplicationCredentials:
      env.GOOGLE_APPLICATION_CREDENTIALS?.trim() || '',
    llmProvider: env.LLM_PROVIDER?.trim() || 'google_gemini',
    geminiApiKey,
    geminiApiKeySource: fromFile.key ? fromFile.sourcePath : 'env',
    geminiModel: env.GEMINI_MODEL?.trim() || 'gemini-3.5-flash-lite',
    pollIntervalMs: parseBoundedInt(env.POLL_INTERVAL_MS, 4000, 1000, 60000),
    jobTimeoutMs: parseBoundedInt(env.JOB_TIMEOUT_MS, 25000, 3000, 120000),
    staleLockMs: parseBoundedInt(env.STALE_LOCK_MS, 120000, 15000, 600000),
    maxJobAttempts: parseBoundedInt(env.MAX_JOB_ATTEMPTS, 3, 1, 5),
    maxAnswerChars: parseBoundedInt(env.MAX_ANSWER_CHARS, 6000, 200, 20000),
    maxOutputTokens: parseBoundedInt(env.MAX_OUTPUT_TOKENS, 1500, 256, 4096),
    promptVersion: env.PROMPT_VERSION?.trim() || 'essay-grader-v1',
    workerId:
      env.WORKER_ID?.trim() ||
      `worker_${process.pid}_${Math.random().toString(36).slice(2, 8)}`,
  });
}
