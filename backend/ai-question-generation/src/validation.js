import { z } from 'zod';

export const SUPPORTED_QUESTION_TYPES = Object.freeze([
  'mcq',
  'true_false',
  'short_answer',
  'essay',
]);

export const QUESTION_GENERATION_JSON_SCHEMA = {
  type: 'object',
  additionalProperties: false,
  required: ['questions'],
  properties: {
    questions: {
      type: 'array',
      minItems: 1,
      items: {
        type: 'object',
        additionalProperties: false,
        required: ['type', 'prompt'],
        properties: {
          type: {
            type: 'string',
            enum: ['mcq', 'true_false', 'short_answer', 'essay'],
          },
          title: { type: 'string' },
          prompt: { type: 'string' },
          options: {
            type: 'array',
            items: { type: 'string' },
          },
          correct_option_index: { type: 'integer' },
          accepted_answers: {
            type: 'array',
            items: { type: 'string' },
          },
          sample_answer: { type: 'string' },
          points: { type: 'number' },
          explanation: { type: 'string' },
        },
      },
    },
  },
};

const RawQuestionSchema = z
  .object({
    type: z.enum(['mcq', 'true_false', 'short_answer', 'essay']),
    title: z.string().optional().default(''),
    prompt: z.string(),
    options: z.array(z.string()).optional().default([]),
    correct_option_index: z.number().int().optional(),
    accepted_answers: z.array(z.string()).optional().default([]),
    sample_answer: z.string().optional().default(''),
    points: z.number().positive().max(20).optional(),
    explanation: z.string().optional().default(''),
  })
  .strict();

const RawPayloadSchema = z
  .object({
    questions: z.array(RawQuestionSchema),
  })
  .strict();

export class QuestionGenerationValidationError extends Error {
  constructor(code, message, { retryable = true, details = null } = {}) {
    super(message);
    this.name = 'QuestionGenerationValidationError';
    this.code = code;
    this.retryable = retryable;
    this.details = details;
  }
}

export function normalizePromptFingerprint(prompt) {
  return String(prompt || '')
    .toLowerCase()
    .replace(/[^a-z0-9\s]/g, ' ')
    .replace(/\s+/g, ' ')
    .trim();
}

export function validateRequestParameters(rawRequest, config) {
  const lectureTitle = String(rawRequest?.lectureTitle || '').trim();
  if (lectureTitle.length < 2) {
    throw new QuestionGenerationValidationError(
      'EMPTY_LECTURE_TITLE',
      'Lecture title is required (at least 2 characters).',
      { retryable: false }
    );
  }

  const questionCount = Number(rawRequest?.questionCount);
  if (
    !Number.isInteger(questionCount) ||
    questionCount < config.minQuestionCount ||
    questionCount > config.maxQuestionCount
  ) {
    throw new QuestionGenerationValidationError(
      'INVALID_QUESTION_COUNT',
      `Question count must be an integer between ${config.minQuestionCount} and ${config.maxQuestionCount}.`,
      { retryable: false }
    );
  }

  const rawAllowed = Array.isArray(rawRequest?.allowedTypes)
    ? rawRequest.allowedTypes
    : SUPPORTED_QUESTION_TYPES;
  const allowedTypes = [
    ...new Set(
      rawAllowed
        .map((t) => String(t || '').trim())
        .filter((t) => SUPPORTED_QUESTION_TYPES.includes(t))
    ),
  ];
  if (allowedTypes.length === 0) {
    throw new QuestionGenerationValidationError(
      'UNSUPPORTED_QUESTION_TYPE',
      'At least one supported question type (mcq, true_false, short_answer, essay) must be enabled.',
      { retryable: false }
    );
  }

  const lectureContext = String(rawRequest?.lectureContext || '')
    .trim()
    .slice(0, config.maxContextChars);
  const avoidPrompts = Array.isArray(rawRequest?.avoidPrompts)
    ? rawRequest.avoidPrompts
        .map((p) => String(p || '').trim())
        .filter((p) => p.length > 0)
    : [];

  return {
    lectureTitle: lectureTitle.slice(0, 300),
    lectureContext,
    questionCount,
    allowedTypes,
    avoidPrompts,
  };
}

function parseJsonSafely(rawOutput) {
  if (typeof rawOutput !== 'string') {
    throw new QuestionGenerationValidationError(
      'MALFORMED_RESPONSE',
      'AI response must be a JSON string.'
    );
  }
  const trimmed = rawOutput.trim();
  const cleaned = trimmed
    .replace(/^```json\s*/i, '')
    .replace(/^```\s*/i, '')
    .replace(/\s*```$/i, '')
    .trim();

  try {
    const parsed = JSON.parse(cleaned);
    if (!parsed || typeof parsed !== 'object' || Array.isArray(parsed)) {
      throw new QuestionGenerationValidationError(
        'MALFORMED_RESPONSE',
        'AI response JSON must be an object containing a questions array.'
      );
    }
    return parsed;
  } catch (error) {
    if (error instanceof QuestionGenerationValidationError) {
      throw error;
    }
    throw new QuestionGenerationValidationError(
      'MALFORMED_RESPONSE',
      `Malformed JSON returned by AI service: ${error.message}`
    );
  }
}

export function validateGeneratedQuestionsPayload(
  rawOutput,
  {
    requestedCount,
    allowedTypes = SUPPORTED_QUESTION_TYPES,
    avoidPrompts = [],
  }
) {
  const parsed = parseJsonSafely(rawOutput);
  const zodResult = RawPayloadSchema.safeParse(parsed);
  if (!zodResult.success) {
    throw new QuestionGenerationValidationError(
      'SCHEMA_VALIDATION_FAILED',
      'AI response failed structural validation.',
      { details: zodResult.error.flatten() }
    );
  }

  const items = zodResult.data.questions;
  if (items.length !== requestedCount) {
    throw new QuestionGenerationValidationError(
      'COUNT_MISMATCH',
      `Expected exactly ${requestedCount} question(s), but AI returned ${items.length}.`
    );
  }

  const allowedSet = new Set(allowedTypes);
  const seenFingerprints = new Set();
  const avoidFingerprints = new Set(
    avoidPrompts.map(normalizePromptFingerprint).filter(Boolean)
  );

  const normalized = [];

  for (let i = 0; i < items.length; i++) {
    const item = items[i];
    if (!allowedSet.has(item.type)) {
      throw new QuestionGenerationValidationError(
        'UNSUPPORTED_QUESTION_TYPE',
        `Question ${i + 1} used unrequested or unsupported type "${item.type}".`
      );
    }

    const prompt = item.prompt.trim();
    if (prompt.length < 5) {
      throw new QuestionGenerationValidationError(
        'INVALID_PROMPT',
        `Question ${i + 1} prompt is too short or empty.`
      );
    }

    const fingerprint = normalizePromptFingerprint(prompt);
    if (!fingerprint || seenFingerprints.has(fingerprint)) {
      throw new QuestionGenerationValidationError(
        'DUPLICATE_QUESTION',
        `Question ${i + 1} duplicates another generated question.`
      );
    }
    if (avoidFingerprints.has(fingerprint)) {
      throw new QuestionGenerationValidationError(
        'DUPLICATE_QUESTION',
        `Generated question ${i + 1} repeats an existing question.`
      );
    }
    seenFingerprints.add(fingerprint);

    const title = item.title.trim();
    const explanation = item.explanation.trim();
    const points =
      typeof item.points === 'number' && Number.isFinite(item.points)
        ? Math.min(20, Math.max(0.5, Math.round(item.points * 2) / 2))
        : 1.0;

    if (item.type === 'mcq') {
      const options = item.options
        .map((opt) => opt.trim())
        .filter((opt) => opt.length > 0);
      if (options.length < 2 || options.length > 10) {
        throw new QuestionGenerationValidationError(
          'INVALID_MCQ_OPTIONS',
          `MCQ Q${i + 1} must contain between 2 and 10 non-empty options.`
        );
      }
      if (item.options.some((rawOpt) => rawOpt.trim().length === 0)) {
        throw new QuestionGenerationValidationError(
          'INVALID_MCQ_OPTIONS',
          `MCQ Q${i + 1} contains blank option text.`
        );
      }
      const uniqueLower = new Set(options.map((opt) => opt.toLowerCase()));
      if (uniqueLower.size !== options.length) {
        throw new QuestionGenerationValidationError(
          'DUPLICATE_MCQ_OPTIONS',
          `MCQ Q${i + 1} contains duplicate answer options.`
        );
      }
      const idx = item.correct_option_index;
      if (!Number.isInteger(idx) || idx < 0 || idx >= options.length) {
        throw new QuestionGenerationValidationError(
          'INVALID_CORRECT_ANSWER',
          `MCQ Q${i + 1} has an out-of-range correct answer index (${idx}).`
        );
      }

      normalized.push({
        questionType: 'mcq',
        title,
        prompt,
        options,
        correctOptionIndex: idx,
        acceptedAnswers: [],
        sampleAnswer: '',
        points,
        explanation,
      });
    } else if (item.type === 'true_false') {
      const idx = item.correct_option_index;
      if (idx !== 0 && idx !== 1) {
        throw new QuestionGenerationValidationError(
          'INVALID_CORRECT_ANSWER',
          `True/False Q${i + 1} must specify correct_option_index as 0 (True) or 1 (False).`
        );
      }
      normalized.push({
        questionType: 'true_false',
        title,
        prompt,
        options: ['True', 'False'],
        correctOptionIndex: idx,
        acceptedAnswers: [],
        sampleAnswer: '',
        points,
        explanation,
      });
    } else if (item.type === 'short_answer') {
      const dedupedAccepted = [];
      const seenAns = new Set();
      for (const rawAns of item.accepted_answers) {
        const cleanAns = rawAns.trim();
        if (cleanAns && !seenAns.has(cleanAns.toLowerCase())) {
          seenAns.add(cleanAns.toLowerCase());
          dedupedAccepted.push(cleanAns);
        }
      }
      if (dedupedAccepted.length === 0) {
        throw new QuestionGenerationValidationError(
          'MISSING_SHORT_ANSWER',
          `Short Answer Q${i + 1} must include at least one accepted answer.`
        );
      }
      normalized.push({
        questionType: 'short_answer',
        title,
        prompt,
        options: [],
        correctOptionIndex: 0,
        acceptedAnswers: dedupedAccepted,
        sampleAnswer: '',
        points,
        explanation,
      });
    } else if (item.type === 'essay') {
      normalized.push({
        questionType: 'essay',
        title,
        prompt,
        options: [],
        correctOptionIndex: 0,
        acceptedAnswers: [],
        sampleAnswer: item.sample_answer.trim(),
        points,
        explanation,
      });
    }
  }

  return normalized;
}
