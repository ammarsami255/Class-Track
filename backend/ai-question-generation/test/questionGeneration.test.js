import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import test from 'node:test';

import {
  loadQuestionGenConfig,
  parseQuestionGenApiKeyContent,
} from '../src/config.js';
import {
  QuestionGenProviderError,
  QuizGeneratorGeminiClient,
} from '../src/geminiClient.js';
import {
  QUESTION_GENERATION_COLLECTION,
  QuestionGenerationWorker,
  REQUEST_STATUS,
} from '../src/generatorWorker.js';
import { buildQuestionGenerationPrompts } from '../src/prompts.js';
import {
  findServiceAccountInDir,
  initFirebaseAdmin,
  resolveServiceAccountPath,
} from '../src/index.js';
import {
  QuestionGenerationValidationError,
  validateGeneratedQuestionsPayload,
  validateRequestParameters,
} from '../src/validation.js';
import { IsolatedInMemoryFirestore } from './inMemoryFirestore.js';

function makeConfig(overrides = {}) {
  return {
    minQuestionCount: 1,
    maxQuestionCount: 20,
    maxContextChars: 4000,
    maxOutputTokens: 4096,
    requestTimeoutMs: 10000,
    maxProviderAttempts: 2,
    pollIntervalMs: 1000,
    workerId: 'test_qgen_worker',
    ...overrides,
  };
}

test('config parses Api_KEY file and keeps limits independent', () => {
  assert.equal(parseQuestionGenApiKeyContent('# comment\nmy_test_key'), 'my_test_key');
  assert.equal(
    parseQuestionGenApiKeyContent('GEMINI_API_KEY="quoted_key_123"'),
    'quoted_key_123'
  );
  assert.equal(parseQuestionGenApiKeyContent('your_gemini_api_key_here'), '');

  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'qgen-cfg-'));
  const file = path.join(dir, 'Api_KEY');
  fs.writeFileSync(file, 'file_key_override\n', 'utf8');
  try {
    const cfg = loadQuestionGenConfig(
      { GEMINI_API_KEY: 'env_key', MAX_QUESTION_COUNT: '15' },
      { apiKeyFiles: [file] }
    );
    assert.equal(cfg.geminiApiKey, 'file_key_override');
    assert.equal(cfg.maxQuestionCount, 15);
    assert.equal(cfg.minQuestionCount, 1);
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
});

test('validateRequestParameters rejects empty titles, out-of-range counts, and unsupported types', () => {
  const cfg = makeConfig();
  assert.throws(
    () => validateRequestParameters({ lectureTitle: ' ', questionCount: 3 }, cfg),
    (e) => e instanceof QuestionGenerationValidationError && e.code === 'EMPTY_LECTURE_TITLE'
  );
  assert.throws(
    () => validateRequestParameters({ lectureTitle: 'SQL Joins', questionCount: 0 }, cfg),
    (e) => e instanceof QuestionGenerationValidationError && e.code === 'INVALID_QUESTION_COUNT'
  );
  assert.throws(
    () => validateRequestParameters({ lectureTitle: 'SQL Joins', questionCount: 25 }, cfg),
    (e) => e instanceof QuestionGenerationValidationError && e.code === 'INVALID_QUESTION_COUNT'
  );
  assert.throws(
    () =>
      validateRequestParameters(
        { lectureTitle: 'SQL Joins', questionCount: 3, allowedTypes: ['matching'] },
        cfg
      ),
    (e) =>
      e instanceof QuestionGenerationValidationError &&
      e.code === 'UNSUPPORTED_QUESTION_TYPE'
  );
});

test('validateGeneratedQuestionsPayload validates variable counts (1, 3, 7) and all supported types', () => {
  for (const count of [1, 3, 7]) {
    const payload = {
      questions: Array.from({ length: count }, (_, idx) => {
        const mod = idx % 4;
        if (mod === 0) {
          return {
            type: 'mcq',
            prompt: `Distinct MCQ question ${idx + 1} about indexing in SQL?`,
            options: ['B-Tree', 'Hash', 'Stack', 'Queue'],
            correct_option_index: 0,
            points: 2,
            explanation: 'B-Tree supports range queries cleanly.',
          };
        }
        if (mod === 1) {
          return {
            type: 'true_false',
            prompt: `Statement ${idx + 1}: ACID guarantees atomicity across transactions.`,
            options: ['True', 'False'],
            correct_option_index: 0,
            points: 1,
          };
        }
        if (mod === 2) {
          return {
            type: 'short_answer',
            prompt: `Short answer ${idx + 1}: Which keyword filters grouped rows?`,
            accepted_answers: ['HAVING'],
            points: 1.5,
          };
        }
        return {
          type: 'essay',
          prompt: `Essay ${idx + 1}: Compare horizontal and vertical scaling tradeoffs.`,
          sample_answer: 'Horizontal adds nodes; vertical adds CPU/RAM to one node.',
          points: 5,
        };
      }),
    };

    const validated = validateGeneratedQuestionsPayload(JSON.stringify(payload), {
      requestedCount: count,
    });
    assert.equal(validated.length, count);
  }
});

test('validateGeneratedQuestionsPayload rejects malformed JSON, count mismatch, duplicate options, bad answer index, duplicates, and unsupported types', () => {
  assert.throws(
    () =>
      validateGeneratedQuestionsPayload('{not valid json', { requestedCount: 1 }),
    (e) => e.code === 'MALFORMED_RESPONSE'
  );

  assert.throws(
    () =>
      validateGeneratedQuestionsPayload(
        JSON.stringify({
          questions: [
            {
              type: 'true_false',
              prompt: 'Only one question returned when two were asked.',
              correct_option_index: 0,
            },
          ],
        }),
        { requestedCount: 2 }
      ),
    (e) => e.code === 'COUNT_MISMATCH'
  );

  assert.throws(
    () =>
      validateGeneratedQuestionsPayload(
        JSON.stringify({
          questions: [
            {
              type: 'mcq',
              prompt: 'Which protocol is stateless?',
              options: ['HTTP', 'http', 'FTP', 'SSH'],
              correct_option_index: 0,
            },
          ],
        }),
        { requestedCount: 1 }
      ),
    (e) => e.code === 'DUPLICATE_MCQ_OPTIONS'
  );

  assert.throws(
    () =>
      validateGeneratedQuestionsPayload(
        JSON.stringify({
          questions: [
            {
              type: 'mcq',
              prompt: 'Which protocol uses port 443?',
              options: ['HTTP', 'HTTPS', 'FTP', 'DNS'],
              correct_option_index: 7,
            },
          ],
        }),
        { requestedCount: 1 }
      ),
    (e) => e.code === 'INVALID_CORRECT_ANSWER'
  );

  assert.throws(
    () =>
      validateGeneratedQuestionsPayload(
        JSON.stringify({
          questions: [
            {
              type: 'true_false',
              prompt: 'REST APIs use JSON over HTTP.',
              correct_option_index: 0,
            },
            {
              type: 'true_false',
              prompt: 'REST APIs use JSON over HTTP!',
              correct_option_index: 0,
            },
          ],
        }),
        { requestedCount: 2 }
      ),
    (e) => e.code === 'DUPLICATE_QUESTION'
  );

  assert.throws(
    () =>
      validateGeneratedQuestionsPayload(
        JSON.stringify({
          questions: [
            {
              type: 'essay',
              prompt: 'Explain CAP theorem.',
            },
          ],
        }),
        { requestedCount: 1, allowedTypes: ['mcq'] }
      ),
    (e) => e.code === 'UNSUPPORTED_QUESTION_TYPE'
  );
});

test('QuizGeneratorGeminiClient handles timeouts, 429 rate limits, and 503 fallback cleanly', async () => {
  const rateLimitClient = new QuizGeneratorGeminiClient({
    apiKey: 'fake',
    client: {
      models: {
        generateContent: async () => {
          const e = new Error('429 quota exceeded');
          e.status = 429;
          throw e;
        },
      },
    },
  });
  await assert.rejects(
    () =>
      rateLimitClient.generateQuestionsJson({
        systemInstruction: 'sys',
        userPrompt: 'usr',
      }),
    (e) => e instanceof QuestionGenProviderError && e.code === 'RATE_LIMIT' && e.retryable
  );

  const tried = [];
  const fallbackClient = new QuizGeneratorGeminiClient({
    apiKey: 'fake',
    model: 'gemini-3.5-flash-lite',
    fallbackModels: ['gemini-3.1-flash-lite'],
    client: {
      models: {
        generateContent: async ({ model }) => {
          tried.push(model);
          if (model === 'gemini-3.5-flash-lite') {
            const e = new Error('503 temporary high demand');
            e.status = 503;
            throw e;
          }
          return { text: '{"questions":[]}' };
        },
      },
    },
  });
  const res = await fallbackClient.generateQuestionsJson({
    systemInstruction: 'sys',
    userPrompt: 'usr',
    timeoutMs: 10000,
  });
  assert.equal(res, '{"questions":[]}');
  assert.deepEqual(tried, ['gemini-3.5-flash-lite', 'gemini-3.1-flash-lite']);
});

test('QuestionGenerationWorker fulfills pending draft requests without touching quizzes, and handles single-question regeneration', async () => {
  const db = new IsolatedInMemoryFirestore();
  let calls = 0;

  const mockGeminiClient = {
    modelName: 'mock-gemini',
    async generateQuestionsJson({ userPrompt }) {
      calls++;
      if (calls === 1) {
        // First response has wrong count -> worker retries cleanly once!
        return JSON.stringify({
          questions: [
            {
              type: 'mcq',
              prompt: 'Only 1 question returned accidentally?',
              options: ['A', 'B', 'C', 'D'],
              correct_option_index: 0,
            },
          ],
        });
      }
      assert.match(userPrompt, /MVVM Architecture/);
      return JSON.stringify({
        questions: [
          {
            type: 'mcq',
            prompt: 'Which layer notifies Flutter UI widgets via ChangeNotifier?',
            options: ['ViewModel', 'Repository', 'Firestore', 'Theme'],
            correct_option_index: 0,
            points: 2,
          },
          {
            type: 'true_false',
            prompt: 'Repositories isolate data source logic away from Flutter UI widgets.',
            options: ['True', 'False'],
            correct_option_index: 0,
            points: 1,
          },
          {
            type: 'short_answer',
            prompt: 'Name the DI package used to expose ChangeNotifierViewModels.',
            accepted_answers: ['Provider', 'provider'],
            points: 1,
          },
        ],
      });
    },
  };

  await db
    .collection(QUESTION_GENERATION_COLLECTION)
    .doc('req_batch_1')
    .set({
      requestId: 'req_batch_1',
      teacherId: 'teacher_1',
      classId: 'class_cs402',
      lectureTitle: 'MVVM Architecture in Flutter',
      lectureContext: 'Focus on ChangeNotifier, Provider, and Repositories.',
      questionCount: 3,
      allowedTypes: ['mcq', 'true_false', 'short_answer'],
      status: REQUEST_STATUS.PENDING,
    });

  const worker = new QuestionGenerationWorker({
    db,
    geminiClient: mockGeminiClient,
    config: makeConfig({ maxProviderAttempts: 2 }),
  });

  const processed = await worker.runOnce();
  assert.equal(processed, 1);

  const doneDoc = (
    await db.collection(QUESTION_GENERATION_COLLECTION).doc('req_batch_1').get()
  ).data();
  assert.equal(doneDoc.status, REQUEST_STATUS.COMPLETED);
  assert.equal(doneDoc.questions.length, 3);
  // Ensure quizzes collection remained untouched
  const quizzesSnap = await db.collection('quizzes').get();
  assert.equal(quizzesSnap.empty, true);

  // Prompts include avoidPrompts during single-question regeneration
  const prompts = buildQuestionGenerationPrompts({
    lectureTitle: 'MVVM',
    questionCount: 1,
    allowedTypes: ['mcq'],
    avoidPrompts: ['Which layer notifies Flutter UI widgets via ChangeNotifier?'],
  });
  assert.match(prompts.userPrompt, /DO NOT REPEAT OR PARAPHRASE/);
});

test('initFirebaseAdmin fails fast when service account JSON is missing and auto-detects valid key JSON in serviceRoot', () => {
  const emptyDir = fs.mkdtempSync(path.join(os.tmpdir(), 'qgen-cred-empty-'));
  const detectedDir = fs.mkdtempSync(path.join(os.tmpdir(), 'qgen-cred-ok-'));
  try {
    assert.throws(
      () =>
        initFirebaseAdmin({
          firebaseProjectId: 'class-track-13e3a',
          googleApplicationCredentials: '',
          serviceRoot: emptyDir,
        }),
      /Firebase service account JSON not found/
    );

    const customJsonPath = path.join(detectedDir, 'class-track-key.json');
    fs.writeFileSync(
      customJsonPath,
      JSON.stringify({
        type: 'service_account',
        private_key: 'dummy-private-key-for-unit-test',
        client_email: 'firebase-adminsdk@class-track-13e3a.iam.gserviceaccount.com',
      }),
      'utf8'
    );

    assert.equal(findServiceAccountInDir(detectedDir), customJsonPath);
    assert.equal(
      resolveServiceAccountPath({
        serviceRoot: detectedDir,
        googleApplicationCredentials: '',
      }),
      customJsonPath
    );
  } finally {
    fs.rmSync(emptyDir, { recursive: true, force: true });
    fs.rmSync(detectedDir, { recursive: true, force: true });
  }
});
