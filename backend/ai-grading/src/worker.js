import {
  buildEssayEvaluationPrompts,
  buildRubricSuggestionPrompts,
  PROMPT_VERSION,
} from './prompts.js';
import {
  ResponseValidationError,
  validateEssayEvaluationPayload,
  validateRubricSuggestionPayload,
} from './schemas.js';
import {
  buildEmptyAnswerEvaluation,
  calculateRubricEvaluation,
  normalizeSuggestedCriteria,
} from './scoring.js';
import { LlmProviderError } from './providers/llmProvider.js';

export const COLLECTIONS = Object.freeze({
  QUIZZES: 'quizzes',
  QUESTIONS: 'questions',
  QUIZ_SUBMISSIONS: 'quiz_submissions',
  ESSAY_RUBRICS: 'essay_rubrics',
  RUBRIC_SUGGESTION_REQUESTS: 'rubric_suggestion_requests',
  AI_GRADING_JOBS: 'ai_grading_jobs',
  AI_EVALUATIONS: 'ai_evaluations',
});

export const JOB_STATUS = Object.freeze({
  PENDING: 'pending',
  PROCESSING: 'processing',
  AWAITING_TEACHER_APPROVAL: 'awaiting_teacher_approval',
  APPROVED: 'approved',
  REJECTED: 'rejected',
  FAILED: 'failed',
  REQUIRES_REVIEW: 'requires_review',
});

function toMillis(tsOrDate) {
  if (!tsOrDate) return 0;
  if (typeof tsOrDate.toMillis === 'function') return tsOrDate.toMillis();
  if (tsOrDate instanceof Date) return tsOrDate.getTime();
  const parsed = Date.parse(String(tsOrDate));
  return Number.isFinite(parsed) ? parsed : 0;
}

/**
 * Local Spark-compatible Firestore worker handling:
 * 1) Detecting pending student Essay answers -> creating idempotent jobs
 * 2) Stale processing job recovery
 * 3) Transactional job claiming & bounded retry/review transitions
 * 4) LLM criterion evaluation (YES/PARTIAL/NO) + strict Zod/JS scoring
 * 5) Optional teacher AI Rubric criteria suggestions (never auto-published)
 */
export class EssayGradingWorker {
  constructor({ db, llmProvider, config, nowFn = () => new Date(), logger = console }) {
    this.db = db;
    this.llmProvider = llmProvider;
    this.config = config;
    this.nowFn = nowFn;
    this.logger = logger;
    this._running = false;
    this._timer = null;
  }

  /**
   * Executes a single bounded poll cycle across stale recovery, submission
   * ingestion, pending job evaluation, and rubric suggestion requests.
   */
  async runOnce() {
    const summary = {
      recoveredStaleJobs: 0,
      enqueuedJobs: 0,
      processedJobs: 0,
      processedRubricRequests: 0,
    };

    summary.recoveredStaleJobs = await this.recoverStaleProcessingJobs();
    summary.enqueuedJobs = await this.ingestPendingEssaySubmissions();
    summary.processedJobs = await this.processPendingJobs();
    summary.processedRubricRequests = await this.processPendingRubricSuggestions();

    return summary;
  }

  start() {
    if (this._running) return;
    this._running = true;

    const tick = async () => {
      if (!this._running) return;
      try {
        await this.runOnce();
      } catch (error) {
        this.logger.error('[ai-grading-worker] Cycle error:', error);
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

  /**
   * Safely recovers jobs stuck in `processing` beyond STALE_LOCK_MS
   * (e.g., after a local worker process crash or power loss).
   */
  async recoverStaleProcessingJobs() {
    const snap = await this.db
      .collection(COLLECTIONS.AI_GRADING_JOBS)
      .where('status', '==', JOB_STATUS.PROCESSING)
      .get();

    const now = this.nowFn();
    const nowMs = now.getTime();
    let recovered = 0;

    for (const docSnap of snap.docs) {
      const data = docSnap.data();
      const claimedAtMs = toMillis(data.claimedAt || data.updatedAt);
      if (!claimedAtMs || nowMs - claimedAtMs <= this.config.staleLockMs) {
        continue;
      }

      const jobRef = this.db.collection(COLLECTIONS.AI_GRADING_JOBS).doc(docSnap.id);
      const didRecover = await this.db.runTransaction(async (tx) => {
        const fresh = await tx.get(jobRef);
        if (!fresh.exists) return false;
        const freshData = fresh.data();
        if (freshData.status !== JOB_STATUS.PROCESSING) return false;
        const freshClaimMs = toMillis(freshData.claimedAt || freshData.updatedAt);
        if (!freshClaimMs || nowMs - freshClaimMs <= this.config.staleLockMs) {
          return false;
        }

        const attempts = Number(freshData.attempts || 0);
        const maxAttempts = Number(
          freshData.maxAttempts || this.config.maxJobAttempts
        );

        if (attempts >= maxAttempts) {
          tx.update(jobRef, {
            status: JOB_STATUS.REQUIRES_REVIEW,
            claimedBy: null,
            claimedAt: null,
            errorCode: 'STALE_LOCK_EXHAUSTED',
            errorMessage:
              'Job timed out repeatedly while processing and requires manual teacher review.',
            updatedAt: now,
          });
        } else {
          tx.update(jobRef, {
            status: JOB_STATUS.PENDING,
            claimedBy: null,
            claimedAt: null,
            errorCode: 'STALE_LOCK_RECOVERED',
            errorMessage: 'Recovered interrupted processing job after worker restart.',
            updatedAt: now,
          });
        }
        return true;
      });

      if (didRecover) recovered++;
    }

    return recovered;
  }

  /**
   * Scans submissions awaiting manual review and creates idempotent jobs for
   * Essay answers without granting students write access to job docs.
   */
  async ingestPendingEssaySubmissions() {
    const submissionsSnap = await this.db
      .collection(COLLECTIONS.QUIZ_SUBMISSIONS)
      .where('hasPendingManualReview', '==', true)
      .get();

    let enqueued = 0;

    for (const subDoc of submissionsSnap.docs) {
      const submission = subDoc.data();
      const submissionId = submission.submissionId || subDoc.id;
      const quizId = submission.quizId;
      const questionAnswers = Array.isArray(submission.questionAnswers)
        ? submission.questionAnswers
        : [];

      if (!quizId || questionAnswers.length === 0) continue;

      for (const qa of questionAnswers) {
        if (!qa || qa.type !== 'essay' || qa.requiresManualReview !== true) {
          continue;
        }
        const questionId = qa.questionId;
        if (!questionId) continue;

        const jobId = `${submissionId}_${questionId}`;
        const jobRef = this.db.collection(COLLECTIONS.AI_GRADING_JOBS).doc(jobId);
        const evalRef = this.db.collection(COLLECTIONS.AI_EVALUATIONS).doc(jobId);
        const questionRef = this.db
          .collection(COLLECTIONS.QUIZZES)
          .doc(quizId)
          .collection(COLLECTIONS.QUESTIONS)
          .doc(questionId);

        const created = await this.db.runTransaction(async (tx) => {
          const existingEval = await tx.get(evalRef);
          if (
            existingEval.exists &&
            existingEval.data()?.teacherApprovalStatus === 'approved'
          ) {
            // Never enqueue/overwrite once teacher approved this essay.
            return false;
          }

          const existingJob = await tx.get(jobRef);
          if (existingJob.exists) {
            return false;
          }

          const questionSnap = await tx.get(questionRef);
          if (!questionSnap.exists) return false;
          const question = questionSnap.data();
          if (question.type !== 'essay') return false;

          const rubricId = question.rubricId || null;
          const rubricVersion =
            typeof question.rubricVersion === 'number'
              ? question.rubricVersion
              : null;
          const now = this.nowFn();

          if (!rubricId) {
            tx.set(jobRef, {
              jobId,
              submissionId,
              quizId,
              sessionId: submission.sessionId || '',
              classId: submission.classId || '',
              teacherId: submission.teacherId || '',
              studentId: submission.studentId || '',
              questionId,
              rubricId: '',
              rubricVersion: 0,
              status: JOB_STATUS.REQUIRES_REVIEW,
              attempts: 0,
              maxAttempts: this.config.maxJobAttempts,
              claimedBy: null,
              claimedAt: null,
              errorCode: 'NO_APPROVED_RUBRIC',
              errorMessage:
                'Essay question has no teacher-approved AI rubric; grade manually.',
              createdAt: now,
              updatedAt: now,
            });
            return true;
          }

          tx.set(jobRef, {
            jobId,
            submissionId,
            quizId,
            sessionId: submission.sessionId || '',
            classId: submission.classId || '',
            teacherId: submission.teacherId || '',
            studentId: submission.studentId || '',
            questionId,
            rubricId,
            rubricVersion: rubricVersion ?? 1,
            status: JOB_STATUS.PENDING,
            attempts: 0,
            maxAttempts: this.config.maxJobAttempts,
            claimedBy: null,
            claimedAt: null,
            errorCode: null,
            errorMessage: null,
            nextAttemptAt: null,
            createdAt: now,
            updatedAt: now,
          });
          return true;
        });

        if (created) enqueued++;
      }
    }

    return enqueued;
  }

  /**
   * Claims and executes every eligible pending essay grading job.
   */
  async processPendingJobs() {
    const snap = await this.db
      .collection(COLLECTIONS.AI_GRADING_JOBS)
      .where('status', '==', JOB_STATUS.PENDING)
      .get();

    let processed = 0;

    for (const jobDoc of snap.docs) {
      const data = jobDoc.data();
      const now = this.nowFn();
      const nextAttemptMs = toMillis(data.nextAttemptAt);
      if (nextAttemptMs && nextAttemptMs > now.getTime()) {
        continue;
      }

      const jobId = jobDoc.id;
      const didProcess = await this.processSingleJob(jobId);
      if (didProcess) processed++;
    }

    return processed;
  }

  /**
   * Transactionally claims and evaluates a single job ID. Exposed directly for
   * deterministic multi-worker contention & idempotency tests.
   */
  async processSingleJob(jobId) {
    const jobRef = this.db.collection(COLLECTIONS.AI_GRADING_JOBS).doc(jobId);
    const evalRef = this.db.collection(COLLECTIONS.AI_EVALUATIONS).doc(jobId);

    const claimResult = await this.db.runTransaction(async (tx) => {
      const jobSnap = await tx.get(jobRef);
      if (!jobSnap.exists) return { claimed: false, job: null };

      const job = jobSnap.data();
      if (job.status !== JOB_STATUS.PENDING) {
        return { claimed: false, job: null };
      }

      const existingEvalSnap = await tx.get(evalRef);
      if (
        existingEvalSnap.exists &&
        existingEvalSnap.data()?.teacherApprovalStatus === 'approved'
      ) {
        tx.update(jobRef, {
          status: JOB_STATUS.APPROVED,
          claimedBy: null,
          claimedAt: null,
          updatedAt: this.nowFn(),
        });
        return { claimed: false, job: null };
      }

      const now = this.nowFn();
      const attempts = Number(job.attempts || 0);
      const maxAttempts = Number(job.maxAttempts || this.config.maxJobAttempts);

      if (attempts >= maxAttempts) {
        tx.update(jobRef, {
          status: JOB_STATUS.FAILED,
          claimedBy: null,
          claimedAt: null,
          errorCode: 'MAX_ATTEMPTS_EXCEEDED',
          errorMessage: 'Maximum retry attempts exceeded.',
          updatedAt: now,
        });
        return { claimed: false, job: null };
      }

      const nextAttempts = attempts + 1;
      tx.update(jobRef, {
        status: JOB_STATUS.PROCESSING,
        claimedBy: this.config.workerId,
        claimedAt: now,
        attempts: nextAttempts,
        updatedAt: now,
      });

      return {
        claimed: true,
        job: { ...job, attempts: nextAttempts, maxAttempts },
      };
    });

    if (!claimResult.claimed || !claimResult.job) {
      return false;
    }

    const job = claimResult.job;

    try {
      const questionSnap = await this.db
        .collection(COLLECTIONS.QUIZZES)
        .doc(job.quizId)
        .collection(COLLECTIONS.QUESTIONS)
        .doc(job.questionId)
        .get();

      if (!questionSnap.exists) {
        throw new ResponseValidationError(
          'QUESTION_NOT_FOUND',
          `Question ${job.questionId} in quiz ${job.quizId} does not exist.`
        );
      }

      const question = questionSnap.data();
      if (question.type !== 'essay') {
        throw new ResponseValidationError(
          'NOT_ESSAY_QUESTION',
          `AI Worker scope strictly forbids grading non-essay type "${question.type}".`
        );
      }

      const authoritativeRubricId = job.rubricId || question.rubricId;
      if (!authoritativeRubricId) {
        throw new ResponseValidationError(
          'NO_APPROVED_RUBRIC',
          'Question does not reference a teacher-approved rubric.'
        );
      }

      const rubricSnap = await this.db
        .collection(COLLECTIONS.ESSAY_RUBRICS)
        .doc(authoritativeRubricId)
        .get();

      if (!rubricSnap.exists) {
        throw new ResponseValidationError(
          'RUBRIC_NOT_FOUND',
          `Approved rubric ${authoritativeRubricId} not found.`
        );
      }

      const rubric = rubricSnap.data();
      if (rubric.status !== 'approved' || rubric.questionId !== job.questionId) {
        throw new ResponseValidationError(
          'RUBRIC_NOT_APPROVED',
          `Rubric ${authoritativeRubricId} is not approved for question ${job.questionId}.`
        );
      }

      const submissionSnap = await this.db
        .collection(COLLECTIONS.QUIZ_SUBMISSIONS)
        .doc(job.submissionId)
        .get();
      if (!submissionSnap.exists) {
        throw new ResponseValidationError(
          'SUBMISSION_NOT_FOUND',
          `Submission ${job.submissionId} does not exist.`
        );
      }

      const submission = submissionSnap.data();
      if (
        submission.studentId &&
        job.studentId &&
        submission.studentId !== job.studentId
      ) {
        throw new ResponseValidationError(
          'OWNERSHIP_MISMATCH',
          'Submission studentId does not match job studentId.'
        );
      }

      const answerItem = (submission.questionAnswers || []).find(
        (qa) => qa && qa.questionId === job.questionId
      );
      if (!answerItem) {
        throw new ResponseValidationError(
          'ANSWER_NOT_FOUND',
          `No answer entry for question ${job.questionId} in submission ${job.submissionId}.`
        );
      }
      if (
        answerItem.requiresManualReview === false &&
        answerItem.approvedBy
      ) {
        // Already finalized manually/previously; protect teacher grade.
        await jobRef.update({
          status: JOB_STATUS.APPROVED,
          claimedBy: null,
          claimedAt: null,
          updatedAt: this.nowFn(),
        });
        return true;
      }

      const studentAnswerText = String(answerItem.textAnswer || '').trim();
      const approvedCriteria = Array.isArray(rubric.criteria)
        ? rubric.criteria
        : [];
      const maximumMarks = Number(rubric.maximumMarks || question.points || 1);

      let evaluatedResult;
      let providerName = this.llmProvider.providerName;
      let modelName = this.llmProvider.modelName;

      if (!studentAnswerText) {
        evaluatedResult = buildEmptyAnswerEvaluation({
          approvedCriteria,
          maximumMarks,
        });
        providerName = 'backend_deterministic';
        modelName = 'empty_answer_guard';
      } else {
        const rawTitle = String(question.title || '').trim();
        const rawPrompt = String(question.prompt || '').trim();
        const combinedPrompt =
          rawTitle && rawPrompt && rawTitle !== rawPrompt
            ? `${rawTitle}\n${rawPrompt}`
            : rawPrompt || rawTitle;
        const { systemInstruction, userPrompt } = buildEssayEvaluationPrompts({
          questionPrompt: combinedPrompt,
          modelAnswer: rubric.modelAnswer || question.sampleAnswer || '',
          approvedCriteria,
          studentAnswer: studentAnswerText,
          maxAnswerChars: this.config.maxAnswerChars,
        });

        const rawModelOutput = await this.llmProvider.evaluateEssay({
          systemInstruction,
          userPrompt,
          maxOutputTokens: this.config.maxOutputTokens,
          timeoutMs: this.config.jobTimeoutMs,
        });
        modelName = this.llmProvider.modelName;

        const validatedPayload = validateEssayEvaluationPayload(
          rawModelOutput,
          approvedCriteria
        );

        evaluatedResult = calculateRubricEvaluation({
          approvedCriteria,
          validatedEvaluations: validatedPayload,
          maximumMarks,
        });
      }

      const now = this.nowFn();
      await this.db.runTransaction(async (tx) => {
        const currentEval = await tx.get(evalRef);
        if (
          currentEval.exists &&
          currentEval.data()?.teacherApprovalStatus === 'approved'
        ) {
          tx.update(jobRef, {
            status: JOB_STATUS.APPROVED,
            claimedBy: null,
            claimedAt: null,
            updatedAt: now,
          });
          return;
        }

        const currentJobSnap = await tx.get(jobRef);
        if (
          !currentJobSnap.exists ||
          currentJobSnap.data().status !== JOB_STATUS.PROCESSING ||
          currentJobSnap.data().claimedBy !== this.config.workerId
        ) {
          return;
        }

        tx.set(evalRef, {
          evaluationId: jobId,
          submissionId: job.submissionId,
          quizId: job.quizId,
          sessionId: job.sessionId || submission.sessionId || '',
          classId: job.classId || submission.classId || '',
          teacherId: job.teacherId || rubric.teacherId || '',
          studentId: job.studentId || submission.studentId || '',
          questionId: job.questionId,
          rubricId: authoritativeRubricId,
          rubricVersion: Number(rubric.version || job.rubricVersion || 1),
          maximumMarks,
          evaluations: evaluatedResult.evaluations,
          proposedTotalMarks: evaluatedResult.proposedTotalMarks,
          generalFeedback: evaluatedResult.generalFeedback,
          provider: providerName,
          model: modelName,
          promptVersion: this.config.promptVersion || PROMPT_VERSION,
          evaluatedAt: now,
          teacherApprovalStatus: JOB_STATUS.AWAITING_TEACHER_APPROVAL,
          approvedBy: null,
          approvedAt: null,
          finalMarks: null,
          teacherFeedbackNote: null,
        });

        tx.update(jobRef, {
          status: JOB_STATUS.AWAITING_TEACHER_APPROVAL,
          claimedBy: null,
          claimedAt: null,
          errorCode: null,
          errorMessage: null,
          nextAttemptAt: null,
          updatedAt: now,
        });
      });

      return true;
    } catch (error) {
      await this._handleJobFailure(jobRef, job, error);
      return true;
    }
  }

  async _handleJobFailure(jobRef, job, error) {
    const now = this.nowFn();
    const isRetryableProviderError =
      error instanceof LlmProviderError && error.retryable === true;
    const isValidationError = error instanceof ResponseValidationError;

    const code = error?.code || 'GRADING_ERROR';
    const message = String(error?.message || error || 'Unknown grading failure');
    const attempts = Number(job.attempts || 1);
    const maxAttempts = Number(job.maxAttempts || this.config.maxJobAttempts);

    if (isRetryableProviderError && attempts < maxAttempts) {
      const backoffMs = Math.min(60000, Math.pow(2, attempts) * 2000);
      await jobRef.update({
        status: JOB_STATUS.PENDING,
        claimedBy: null,
        claimedAt: null,
        errorCode: code,
        errorMessage: message,
        nextAttemptAt: new Date(now.getTime() + backoffMs),
        updatedAt: now,
      });
      return;
    }

    const terminalStatus = isValidationError
      ? JOB_STATUS.REQUIRES_REVIEW
      : JOB_STATUS.FAILED;

    await jobRef.update({
      status: terminalStatus,
      claimedBy: null,
      claimedAt: null,
      errorCode: code,
      errorMessage: message,
      updatedAt: now,
    });
  }

  /**
   * Processes optional teacher AI Rubric criterion suggestions without ever
   * auto-approving or publishing criteria on the teacher's behalf.
   */
  async processPendingRubricSuggestions() {
    const snap = await this.db
      .collection(COLLECTIONS.RUBRIC_SUGGESTION_REQUESTS)
      .where('status', '==', JOB_STATUS.PENDING)
      .get();

    let count = 0;
    for (const reqDoc of snap.docs) {
      const reqRef = this.db
        .collection(COLLECTIONS.RUBRIC_SUGGESTION_REQUESTS)
        .doc(reqDoc.id);

      const claimed = await this.db.runTransaction(async (tx) => {
        const fresh = await tx.get(reqRef);
        if (!fresh.exists || fresh.data().status !== JOB_STATUS.PENDING) {
          return null;
        }
        tx.update(reqRef, {
          status: JOB_STATUS.PROCESSING,
          updatedAt: this.nowFn(),
        });
        return fresh.data();
      });

      if (!claimed) continue;

      try {
        const maximumMarks = Number(claimed.maximumMarks || 10);
        const { systemInstruction, userPrompt } = buildRubricSuggestionPrompts({
          questionPrompt: claimed.questionPrompt || '',
          modelAnswer: claimed.modelAnswer || '',
          maximumMarks,
        });

        let rawJson = null;
        let lastSuggestionError = null;
        for (let attempt = 1; attempt <= 2; attempt++) {
          try {
            rawJson = await this.llmProvider.suggestRubric({
              systemInstruction,
              userPrompt,
              maxOutputTokens: this.config.maxOutputTokens,
              timeoutMs: this.config.jobTimeoutMs,
            });
            break;
          } catch (attemptError) {
            lastSuggestionError = attemptError;
            const retryable =
              attemptError instanceof LlmProviderError &&
              attemptError.retryable === true;
            if (!retryable || attempt >= 2) {
              throw attemptError;
            }
            await new Promise((resolve) => setTimeout(resolve, 1000));
          }
        }
        if (!rawJson) {
          throw lastSuggestionError || new Error('Empty rubric response.');
        }

        const validated = validateRubricSuggestionPayload(rawJson);
        const normalizedCriteria = normalizeSuggestedCriteria(
          validated.criteria,
          maximumMarks
        );

        await reqRef.update({
          status: 'completed',
          suggestedCriteria: normalizedCriteria,
          provider: this.llmProvider.providerName,
          model: this.llmProvider.modelName,
          errorMessage: null,
          updatedAt: this.nowFn(),
        });
      } catch (error) {
        await reqRef.update({
          status: JOB_STATUS.FAILED,
          errorMessage: String(
            error?.message || error || 'Unable to generate rubric suggestions.'
          ),
          updatedAt: this.nowFn(),
        });
      }

      count++;
    }

    return count;
  }
}
