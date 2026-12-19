import { QuestionGenProviderError } from './geminiClient.js';
import { buildQuestionGenerationPrompts } from './prompts.js';
import {
  QuestionGenerationValidationError,
  validateGeneratedQuestionsPayload,
  validateRequestParameters,
} from './validation.js';

export const QUESTION_GENERATION_COLLECTION = 'question_generation_requests';

export const REQUEST_STATUS = Object.freeze({
  PENDING: 'pending',
  PROCESSING: 'processing',
  COMPLETED: 'completed',
  FAILED: 'failed',
});

/**
 * Isolated Firestore queue worker fulfilling `question_generation_requests`.
 * Writes ONLY draft questions onto the request document; never modifies `quizzes`.
 */
export class QuestionGenerationWorker {
  constructor({ db, geminiClient, config, nowFn = () => new Date(), logger = console }) {
    this.db = db;
    this.geminiClient = geminiClient;
    this.config = config;
    this.nowFn = nowFn;
    this.logger = logger;
    this._running = false;
    this._timer = null;
  }

  async runOnce() {
    const snap = await this.db
      .collection(QUESTION_GENERATION_COLLECTION)
      .where('status', '==', REQUEST_STATUS.PENDING)
      .get();

    let processed = 0;
    for (const docSnap of snap.docs) {
      const ref = this.db
        .collection(QUESTION_GENERATION_COLLECTION)
        .doc(docSnap.id);

      const claimed = await this.db.runTransaction(async (tx) => {
        const fresh = await tx.get(ref);
        if (!fresh.exists || fresh.data()?.status !== REQUEST_STATUS.PENDING) {
          return null;
        }
        tx.update(ref, {
          status: REQUEST_STATUS.PROCESSING,
          workerId: this.config.workerId,
          updatedAt: this.nowFn(),
        });
        return fresh.data();
      });

      if (!claimed) continue;

      await this._fulfillRequest(ref, claimed);
      processed++;
    }

    return processed;
  }

  async _fulfillRequest(ref, rawRequest) {
    try {
      const validatedReq = validateRequestParameters(rawRequest, this.config);
      const { systemInstruction, userPrompt } = buildQuestionGenerationPrompts({
        lectureTitle: validatedReq.lectureTitle,
        lectureContext: validatedReq.lectureContext,
        questionCount: validatedReq.questionCount,
        allowedTypes: validatedReq.allowedTypes,
        avoidPrompts: validatedReq.avoidPrompts,
      });

      const maxAttempts = this.config.maxProviderAttempts || 2;
      let validatedQuestions = null;
      let lastError = null;

      for (let attempt = 1; attempt <= maxAttempts; attempt++) {
        try {
          const rawJson = await this.geminiClient.generateQuestionsJson({
            systemInstruction,
            userPrompt,
            maxOutputTokens: this.config.maxOutputTokens,
            timeoutMs: this.config.requestTimeoutMs,
          });

          validatedQuestions = validateGeneratedQuestionsPayload(rawJson, {
            requestedCount: validatedReq.questionCount,
            allowedTypes: validatedReq.allowedTypes,
            avoidPrompts: validatedReq.avoidPrompts,
          });
          break;
        } catch (err) {
          lastError = err;
          const isRetryableValidation =
            err instanceof QuestionGenerationValidationError && err.retryable;
          const isRetryableProvider =
            err instanceof QuestionGenProviderError && err.retryable;
          if (attempt >= maxAttempts || (!isRetryableValidation && !isRetryableProvider)) {
            throw err;
          }
          if (isRetryableProvider) {
            await new Promise((resolve) => setTimeout(resolve, 600));
          }
        }
      }

      if (!validatedQuestions) {
        throw lastError || new Error('Failed to validate generated questions.');
      }

      await ref.update({
        status: REQUEST_STATUS.COMPLETED,
        questions: validatedQuestions,
        model: this.geminiClient.modelName,
        errorCode: null,
        errorMessage: null,
        updatedAt: this.nowFn(),
      });
    } catch (error) {
      await ref.update({
        status: REQUEST_STATUS.FAILED,
        errorCode: error?.code || 'GENERATION_FAILED',
        errorMessage: String(
          error?.message || error || 'Unable to generate questions right now.'
        ),
        updatedAt: this.nowFn(),
      });
    }
  }

  start() {
    if (this._running) return;
    this._running = true;

    const tick = async () => {
      if (!this._running) return;
      try {
        await this.runOnce();
      } catch (error) {
        this.logger.error('[ai-question-generation] Cycle error:', error);
      } finally {
        if (this._running) {
          this._timer = setTimeout(tick, this.config.pollIntervalMs);
        }
      }
    };

    void tick();
  }

  stop() {
    this._running = false;
    if (this._timer) {
      clearTimeout(this._timer);
      this._timer = null;
    }
  }
}
