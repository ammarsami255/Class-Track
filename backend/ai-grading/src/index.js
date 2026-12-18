import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

import admin from 'firebase-admin';

import { loadConfig } from './config.js';
import { createLlmProvider } from './providers/providerFactory.js';
import { EssayGradingWorker } from './worker.js';

const PACKAGE_ROOT = path.resolve(
  path.dirname(fileURLToPath(import.meta.url)),
  '..'
);
const REPO_ROOT = path.resolve(PACKAGE_ROOT, '..', '..');

function findServiceAccountInDir(dirPath) {
  if (!fs.existsSync(dirPath)) return null;
  const matches = fs
    .readdirSync(dirPath, { withFileTypes: true })
    .filter(
      (entry) =>
        entry.isFile() &&
        entry.name.toLowerCase().endsWith('.json') &&
        (entry.name.toLowerCase().includes('firebase-adminsdk') ||
          entry.name.toLowerCase().includes('service-account') ||
          entry.name.toLowerCase().includes('service_account'))
    )
    .map((entry) => path.join(dirPath, entry.name));
  return matches.length === 1 ? matches[0] : null;
}

function resolveServiceAccountPath(config) {
  const configured = config.googleApplicationCredentials;
  const isDefaultConfigured =
    !configured ||
    configured === './service-account-key.json' ||
    configured === 'service-account-key.json';

  if (configured) {
    const candidate = path.resolve(PACKAGE_ROOT, configured);
    if (fs.existsSync(candidate)) {
      return candidate;
    }
    const cwdCandidate = path.resolve(process.cwd(), configured);
    if (fs.existsSync(cwdCandidate)) {
      return cwdCandidate;
    }
    if (!isDefaultConfigured) {
      return null;
    }
  }

  return (
    findServiceAccountInDir(PACKAGE_ROOT) ?? findServiceAccountInDir(REPO_ROOT)
  );
}

function initFirebaseAdmin(config) {
  if (admin.apps.length > 0) {
    return admin.firestore();
  }

  const options = {
    projectId: config.firebaseProjectId,
  };

  const resolvedPath = resolveServiceAccountPath(config);
  if (resolvedPath) {
    const serviceAccount = JSON.parse(fs.readFileSync(resolvedPath, 'utf8'));
    options.credential = admin.credential.cert(serviceAccount);
  } else if (config.googleApplicationCredentials) {
    const expectedPath = path.resolve(
      PACKAGE_ROOT,
      config.googleApplicationCredentials
    );
    throw new Error(
      [
        `Firebase service account JSON not found at "${expectedPath}" (and no *firebase-adminsdk*.json found in backend/ai-grading).`,
        'To get it:',
        `1. Open https://console.firebase.google.com/project/${config.firebaseProjectId}/settings/serviceaccounts/adminsdk`,
        '2. Click "Generate new private key" -> "Generate key".',
        `3. Save the downloaded .json file into "${PACKAGE_ROOT}" (either as "service-account-key.json" or with its default "*firebase-adminsdk*.json" filename).`,
      ].join('\n')
    );
  }

  admin.initializeApp(options);
  return admin.firestore();
}

function main() {
  const config = loadConfig();

  if (!config.geminiApiKey && config.llmProvider === 'google_gemini') {
    console.error(
      '[ai-grading-worker] ERROR: Gemini API key not found. Paste your key into backend/ai-grading/Api_KEY (or set GEMINI_API_KEY in backend/ai-grading/.env).'
    );
    process.exit(1);
  }

  let db;
  try {
    db = initFirebaseAdmin(config);
  } catch (error) {
    console.error(`\n[ai-grading-worker] Startup Error:\n${error.message}\n`);
    process.exit(1);
  }
  const llmProvider = createLlmProvider(config);
  const worker = new EssayGradingWorker({ db, llmProvider, config });
  const keyOrigin =
    config.geminiApiKeySource === 'env'
      ? '.env'
      : path.basename(config.geminiApiKeySource);

  console.log(
    `[ai-grading-worker] Started (project=${config.firebaseProjectId}, provider=${llmProvider.providerName}, model=${llmProvider.modelName}, keySource=${keyOrigin}, poll=${config.pollIntervalMs}ms, workerId=${config.workerId})`
  );
  console.log(
    '[ai-grading-worker] Note: Automatic AI Essay grading runs ONLY while this local worker is online.'
  );

  const shutdown = () => {
    console.log('\n[ai-grading-worker] Shutting down gracefully...');
    worker.stop();
    process.exit(0);
  };

  process.on('SIGINT', shutdown);
  process.on('SIGTERM', shutdown);

  worker.start();
}

main();
