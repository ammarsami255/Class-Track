import 'dotenv/config';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const SERVICE_ROOT = path.resolve(
  path.dirname(fileURLToPath(import.meta.url)),
  '..'
);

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
 * Parses an isolated `Api_KEY` file inside `backend/ai-question-generation/`.
 */
export function parseQuestionGenApiKeyContent(rawContent) {
  if (typeof rawContent !== 'string') return '';
  for (const rawLine of rawContent.split(/\r?\n/)) {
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

function readIsolatedApiKey(files) {
  for (const filePath of files) {
    if (!filePath || !fs.existsSync(filePath)) continue;
    const key = parseQuestionGenApiKeyContent(fs.readFileSync(filePath, 'utf8'));
    if (key) {
      return { key, sourcePath: filePath };
    }
  }
  return { key: '', sourcePath: '' };
}

/**
 * Loads isolated runtime configuration strictly from `backend/ai-question-generation/`.
 */
export function loadQuestionGenConfig(
  env = process.env,
  {
    apiKeyFiles = [
      path.join(SERVICE_ROOT, 'Api_KEY'),
      path.join(SERVICE_ROOT, 'Api_KEY.txt'),
    ],
  } = {}
) {
  const fromFile = readIsolatedApiKey(apiKeyFiles);
  const envKey = String(env.GEMINI_API_KEY || '').trim();
  const resolvedEnvKey = PLACEHOLDER_KEYS.has(envKey.toLowerCase())
    ? ''
    : envKey;

  const minQuestionCount = parseBoundedInt(env.MIN_QUESTION_COUNT, 1, 1, 20);
  const maxQuestionCount = parseBoundedInt(
    env.MAX_QUESTION_COUNT,
    20,
    minQuestionCount,
    50
  );

  return Object.freeze({
    serviceRoot: SERVICE_ROOT,
    firebaseProjectId: env.FIREBASE_PROJECT_ID?.trim() || 'class-track-13e3a',
    googleApplicationCredentials:
      env.GOOGLE_APPLICATION_CREDENTIALS?.trim() || '',
    geminiApiKey: fromFile.key || resolvedEnvKey,
    geminiApiKeySource: fromFile.key ? fromFile.sourcePath : 'env',
    geminiModel: env.GEMINI_MODEL?.trim() || 'gemini-3.5-flash-lite',
    minQuestionCount,
    maxQuestionCount,
    pollIntervalMs: parseBoundedInt(env.POLL_INTERVAL_MS, 3000, 1000, 60000),
    requestTimeoutMs: parseBoundedInt(env.REQUEST_TIMEOUT_MS, 25000, 3000, 120000),
    maxProviderAttempts: parseBoundedInt(env.MAX_PROVIDER_ATTEMPTS, 3, 1, 5),
    maxContextChars: parseBoundedInt(env.MAX_CONTEXT_CHARS, 4000, 200, 12000),
    maxOutputTokens: parseBoundedInt(env.MAX_OUTPUT_TOKENS, 4096, 512, 8192),
    workerId:
      env.WORKER_ID?.trim() ||
      `qgen_${process.pid}_${Math.random().toString(36).slice(2, 8)}`,
  });
}
