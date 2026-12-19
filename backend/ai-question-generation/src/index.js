import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

import admin from 'firebase-admin';

import { loadQuestionGenConfig } from './config.js';
import { QuizGeneratorGeminiClient } from './geminiClient.js';
import { QuestionGenerationWorker } from './generatorWorker.js';

function isServiceAccountJson(filePath) {
  try {
    const raw = fs.readFileSync(filePath, 'utf8');
    const parsed = JSON.parse(raw);
    return (
      parsed &&
      parsed.type === 'service_account' &&
      typeof parsed.private_key === 'string' &&
      parsed.private_key.length > 0 &&
      typeof parsed.client_email === 'string' &&
      parsed.client_email.length > 0
    );
  } catch {
    return false;
  }
}

export function findServiceAccountInDir(dirPath) {
  if (!fs.existsSync(dirPath)) return null;
  const entries = fs.readdirSync(dirPath, { withFileTypes: true });
  const namedMatches = entries
    .filter(
      (entry) =>
        entry.isFile() &&
        entry.name.toLowerCase().endsWith('.json') &&
        (entry.name.toLowerCase().includes('firebase-adminsdk') ||
          entry.name.toLowerCase().includes('service-account') ||
          entry.name.toLowerCase().includes('service_account'))
    )
    .map((entry) => path.join(dirPath, entry.name));
  if (namedMatches.length === 1) {
    return namedMatches[0];
  }

  const contentMatches = entries
    .filter(
      (entry) =>
        entry.isFile() &&
        entry.name.toLowerCase().endsWith('.json') &&
        entry.name !== 'package.json' &&
        entry.name !== 'package-lock.json'
    )
    .map((entry) => path.join(dirPath, entry.name))
    .filter(isServiceAccountJson);
  return contentMatches.length === 1 ? contentMatches[0] : null;
}

export function resolveServiceAccountPath(config) {
  const configured = config.googleApplicationCredentials;
  const isDefault =
    !configured ||
    configured === './service-account-key.json' ||
    configured === 'service-account-key.json';

  if (configured) {
    const inRoot = path.resolve(config.serviceRoot, configured);
    if (fs.existsSync(inRoot)) return inRoot;
    const inCwd = path.resolve(process.cwd(), configured);
    if (fs.existsSync(inCwd)) return inCwd;
    if (!isDefault) return null;
  }

  return findServiceAccountInDir(config.serviceRoot);
}

export function initFirebaseAdmin(config) {
  if (admin.apps.length > 0) {
    return admin.firestore();
  }

  const options = { projectId: config.firebaseProjectId };
  const resolvedPath = resolveServiceAccountPath(config);
  if (resolvedPath) {
    const serviceAccount = JSON.parse(fs.readFileSync(resolvedPath, 'utf8'));
    options.credential = admin.credential.cert(serviceAccount);
  } else if (!process.env.FIRESTORE_EMULATOR_HOST) {
    const expectedPath = path.resolve(
      config.serviceRoot,
      config.googleApplicationCredentials || 'service-account-key.json'
    );
    throw new Error(
      [
        `Firebase service account JSON not found at "${expectedPath}".`,
        `Download your Firebase Admin SDK key from:`,
        `https://console.firebase.google.com/project/${config.firebaseProjectId}/settings/serviceaccounts/adminsdk`,
        `and save it into "${config.serviceRoot}" as "service-account-key.json" (or copy your *-firebase-adminsdk-*.json there).`,
      ].join('\n')
    );
  }

  admin.initializeApp(options);
  return admin.firestore();
}

function main() {
  const config = loadQuestionGenConfig();
  if (!config.geminiApiKey) {
    console.error(
      '[ai-question-generation] ERROR: Gemini API key not found. Paste your key into backend/ai-question-generation/Api_KEY (or GEMINI_API_KEY in .env).'
    );
    process.exit(1);
  }

  let db;
  try {
    db = initFirebaseAdmin(config);
  } catch (error) {
    console.error(
      `\n[ai-question-generation] Startup Error:\n${error.message}\n`
    );
    process.exit(1);
  }

  const geminiClient = new QuizGeneratorGeminiClient({
    apiKey: config.geminiApiKey,
    model: config.geminiModel,
  });

  const worker = new QuestionGenerationWorker({
    db,
    geminiClient,
    config,
  });

  const keyOrigin =
    config.geminiApiKeySource === 'env'
      ? '.env'
      : path.basename(config.geminiApiKeySource);

  console.log(
    `[ai-question-generation] Started (project=${config.firebaseProjectId}, model=${geminiClient.modelName}, keySource=${keyOrigin}, range=${config.minQuestionCount}..${config.maxQuestionCount}, workerId=${config.workerId})`
  );

  const shutdown = () => {
    console.log('\n[ai-question-generation] Shutting down gracefully...');
    worker.stop();
    process.exit(0);
  };

  process.on('SIGINT', shutdown);
  process.on('SIGTERM', shutdown);
  worker.start();
}

const isEntryPoint =
  process.argv[1] &&
  path.resolve(process.argv[1]) === fileURLToPath(import.meta.url);
if (isEntryPoint) {
  main();
}
