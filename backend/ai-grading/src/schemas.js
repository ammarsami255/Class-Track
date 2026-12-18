import { z } from 'zod';

export const ALLOWED_CRITERION_RESULTS = ['YES', 'PARTIAL', 'NO'];

export const CriterionResultSchema = z.enum(['YES', 'PARTIAL', 'NO']);

/**
 * Strict schema for an individual criterion assessment returned by the LLM.
 * Rejects any extra fields (such as LLM-invented marks, scores, or grades).
 */
export const LlmCriterionEvaluationSchema = z
  .object({
    criterion_id: z.string().trim().min(1, 'criterion_id is required'),
    result: CriterionResultSchema,
    explanation: z.string().trim().min(1, 'explanation is required').max(1000),
    evidence: z.string().trim().max(1000),
    missing_concepts: z.array(z.string().trim().min(1).max(240)).max(20),
  })
  .strict();

/**
 * Strict schema for the complete structured essay evaluation JSON.
 */
export const LlmEssayEvaluationResponseSchema = z
  .object({
    evaluations: z.array(LlmCriterionEvaluationSchema).min(1),
    general_feedback: z
      .string()
      .trim()
      .min(1, 'general_feedback is required')
      .max(1500),
  })
  .strict();

export const LlmSuggestedCriterionSchema = z
  .object({
    title: z.string().trim().min(2).max(120),
    description: z.string().trim().min(4).max(500),
    max_marks: z.number().finite().positive().max(100),
  })
  .strict();

export const LlmRubricSuggestionResponseSchema = z
  .object({
    criteria: z.array(LlmSuggestedCriterionSchema).min(1).max(12),
  })
  .strict();

/**
 * JSON Schema passed as responseSchema to Gemini structured output mode.
 */
export const ESSAY_EVALUATION_RESPONSE_JSON_SCHEMA = {
  type: 'object',
  additionalProperties: false,
  required: ['evaluations', 'general_feedback'],
  properties: {
    evaluations: {
      type: 'array',
      items: {
        type: 'object',
        additionalProperties: false,
        required: [
          'criterion_id',
          'result',
          'explanation',
          'evidence',
          'missing_concepts',
        ],
        properties: {
          criterion_id: { type: 'string' },
          result: { type: 'string', enum: ['YES', 'PARTIAL', 'NO'] },
          explanation: { type: 'string' },
          evidence: { type: 'string' },
          missing_concepts: {
            type: 'array',
            items: { type: 'string' },
          },
        },
      },
    },
    general_feedback: { type: 'string' },
  },
};

export const RUBRIC_SUGGESTION_RESPONSE_JSON_SCHEMA = {
  type: 'object',
  additionalProperties: false,
  required: ['criteria'],
  properties: {
    criteria: {
      type: 'array',
      items: {
        type: 'object',
        additionalProperties: false,
        required: ['title', 'description', 'max_marks'],
        properties: {
          title: { type: 'string' },
          description: { type: 'string' },
          max_marks: { type: 'number' },
        },
      },
    },
  },
};

export class ResponseValidationError extends Error {
  constructor(code, message, details = null) {
    super(message);
    this.name = 'ResponseValidationError';
    this.code = code;
    this.details = details;
    this.permanent = true;
  }
}

/**
 * Parses LLM JSON output safely (no code execution, rejects malformed strings).
 */
export function parseJsonObjectSafely(rawOutput) {
  if (rawOutput && typeof rawOutput === 'object' && !Array.isArray(rawOutput)) {
    return rawOutput;
  }
  if (typeof rawOutput !== 'string') {
    throw new ResponseValidationError(
      'INVALID_JSON',
      'Model returned an empty or non-string payload.'
    );
  }
  const trimmed = rawOutput.trim();
  if (!trimmed) {
    throw new ResponseValidationError(
      'INVALID_JSON',
      'Model returned empty JSON text.'
    );
  }
  try {
    const parsed = JSON.parse(trimmed);
    if (!parsed || typeof parsed !== 'object' || Array.isArray(parsed)) {
      throw new ResponseValidationError(
        'INVALID_JSON',
        'Parsed JSON payload must be a JSON object.'
      );
    }
    return parsed;
  } catch (error) {
    if (error instanceof ResponseValidationError) {
      throw error;
    }
    throw new ResponseValidationError(
      'INVALID_JSON',
      `Malformed JSON from LLM: ${error.message}`
    );
  }
}

/**
 * Validates LLM essay evaluation JSON with Zod AND verifies strict 1-to-1
 * alignment with the approved Rubric criteria stored in Firestore.
 */
export function validateEssayEvaluationPayload(rawOutput, approvedCriteria) {
  if (!Array.isArray(approvedCriteria) || approvedCriteria.length === 0) {
    throw new ResponseValidationError(
      'INVALID_RUBRIC',
      'Approved rubric must contain at least one criterion.'
    );
  }

  const parsedJson = parseJsonObjectSafely(rawOutput);
  const zodResult = LlmEssayEvaluationResponseSchema.safeParse(parsedJson);
  if (!zodResult.success) {
    throw new ResponseValidationError(
      'SCHEMA_VALIDATION_FAILED',
      'LLM evaluation payload failed strict Zod schema validation.',
      zodResult.error.flatten()
    );
  }

  const data = zodResult.data;
  const rubricIds = new Set(
    approvedCriteria.map((criterion) => criterion.criterionId)
  );
  const seenIds = new Set();

  for (const item of data.evaluations) {
    if (!rubricIds.has(item.criterion_id)) {
      throw new ResponseValidationError(
        'UNKNOWN_CRITERION_ID',
        `Unexpected criterion_id "${item.criterion_id}" is not part of the approved rubric.`
      );
    }
    if (seenIds.has(item.criterion_id)) {
      throw new ResponseValidationError(
        'DUPLICATE_CRITERION_ID',
        `Duplicate criterion_id "${item.criterion_id}" in LLM evaluation.`
      );
    }
    seenIds.add(item.criterion_id);
  }

  const missingIds = [...rubricIds].filter((id) => !seenIds.has(id));
  if (missingIds.length > 0) {
    throw new ResponseValidationError(
      'MISSING_CRITERIA',
      `Missing evaluation(s) for approved criteria: ${missingIds.join(', ')}`
    );
  }

  return data;
}

/**
 * Validates LLM-suggested rubric criteria cleanly via strict Zod schema.
 */
export function validateRubricSuggestionPayload(rawOutput) {
  const parsedJson = parseJsonObjectSafely(rawOutput);
  const zodResult = LlmRubricSuggestionResponseSchema.safeParse(parsedJson);
  if (!zodResult.success) {
    throw new ResponseValidationError(
      'SCHEMA_VALIDATION_FAILED',
      'LLM rubric suggestion payload failed Zod validation.',
      zodResult.error.flatten()
    );
  }
  return zodResult.data;
}
