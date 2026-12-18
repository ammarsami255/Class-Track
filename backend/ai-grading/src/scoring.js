import { ResponseValidationError } from './schemas.js';

export const CRITERION_RESULT_MULTIPLIER = Object.freeze({
  YES: 1.0,
  PARTIAL: 0.5,
  NO: 0.0,
});

export function roundMarks(value) {
  return Math.round(Number(value) * 100) / 100;
}

/**
 * Converts a single validated criterion judgment (YES / PARTIAL / NO)
 * into marks strictly using backend policy (100% / 50% / 0%).
 */
export function scoreCriterionResult(result, maxMarks) {
  if (!(result in CRITERION_RESULT_MULTIPLIER)) {
    throw new ResponseValidationError(
      'INVALID_RESULT_STATUS',
      `Unsupported criterion result "${String(result)}".`
    );
  }
  if (!Number.isFinite(maxMarks) || maxMarks <= 0) {
    throw new ResponseValidationError(
      'INVALID_CRITERION_MARKS',
      `Invalid maximum criterion marks "${String(maxMarks)}".`
    );
  }
  const multiplier = CRITERION_RESULT_MULTIPLIER[result];
  return roundMarks(maxMarks * multiplier);
}

/**
 * Computes authoritative criterion marks and proposedTotalMarks strictly in
 * Node.js—never trusting any score or total computed by the LLM.
 */
export function calculateRubricEvaluation({
  approvedCriteria,
  validatedEvaluations,
  maximumMarks,
}) {
  if (!Number.isFinite(maximumMarks) || maximumMarks <= 0) {
    throw new ResponseValidationError(
      'INVALID_MAXIMUM_MARKS',
      `Invalid rubric maximumMarks "${String(maximumMarks)}".`
    );
  }

  const evalByCriterionId = new Map();
  for (const item of validatedEvaluations.evaluations) {
    evalByCriterionId.set(item.criterion_id, item);
  }

  const rubricSum = roundMarks(
    approvedCriteria.reduce((acc, c) => acc + Number(c.maxMarks || 0), 0)
  );
  if (Math.abs(rubricSum - roundMarks(maximumMarks)) > 0.05) {
    throw new ResponseValidationError(
      'RUBRIC_TOTAL_MISMATCH',
      `Approved rubric criteria sum (${rubricSum}) does not match maximumMarks (${maximumMarks}).`
    );
  }

  const evaluatedCriteria = [];
  let rawSum = 0;

  for (const criterion of approvedCriteria) {
    const llmItem = evalByCriterionId.get(criterion.criterionId);
    if (!llmItem) {
      throw new ResponseValidationError(
        'MISSING_CRITERIA',
        `Missing validated evaluation for criterion ${criterion.criterionId}.`
      );
    }

    const maxMarks = roundMarks(criterion.maxMarks);
    const awardMarks = scoreCriterionResult(llmItem.result, maxMarks);
    rawSum += awardMarks;

    evaluatedCriteria.push({
      criterionId: criterion.criterionId,
      title: criterion.title,
      maxMarks,
      result: llmItem.result,
      awardMarks,
      explanation: llmItem.explanation,
      evidence: llmItem.evidence,
      missingConcepts: llmItem.missing_concepts,
      teacherOverrideResult: null,
      finalAwardMarks: awardMarks,
    });
  }

  const proposedTotalMarks = Math.min(
    roundMarks(maximumMarks),
    roundMarks(rawSum)
  );

  if (
    !Number.isFinite(proposedTotalMarks) ||
    proposedTotalMarks < 0 ||
    proposedTotalMarks > roundMarks(maximumMarks) + 0.001
  ) {
    throw new ResponseValidationError(
      'INVALID_TOTAL_SCORE',
      `Calculated proposedTotalMarks (${proposedTotalMarks}) is out of range.`
    );
  }

  return {
    evaluations: evaluatedCriteria,
    proposedTotalMarks,
    generalFeedback: validatedEvaluations.general_feedback,
  };
}

/**
 * Recomputes teacher-reviewed total marks whenever an instructor overrides any
 * criterion between YES / PARTIAL / NO.
 */
export function recalculateTeacherReviewedMarks({ evaluations, maximumMarks }) {
  let total = 0;
  const updatedEvaluations = evaluations.map((item) => {
    const effectiveResult = item.teacherOverrideResult || item.result;
    const finalAwardMarks = scoreCriterionResult(
      effectiveResult,
      item.maxMarks
    );
    total += finalAwardMarks;
    return {
      ...item,
      finalAwardMarks,
    };
  });

  return {
    evaluations: updatedEvaluations,
    finalMarks: Math.min(roundMarks(maximumMarks), roundMarks(total)),
  };
}

/**
 * Deterministically grades an empty / blank essay response with 0 marks
 * (all criteria = NO) without wasting LLM calls or inventing feedback.
 */
export function buildEmptyAnswerEvaluation({ approvedCriteria, maximumMarks }) {
  const evaluations = approvedCriteria.map((criterion) => {
    const maxMarks = roundMarks(criterion.maxMarks);
    return {
      criterionId: criterion.criterionId,
      title: criterion.title,
      maxMarks,
      result: 'NO',
      awardMarks: 0,
      explanation: 'No response was submitted for this essay question.',
      evidence: '',
      missingConcepts: [criterion.title],
      teacherOverrideResult: null,
      finalAwardMarks: 0,
    };
  });

  return {
    evaluations,
    proposedTotalMarks: 0,
    generalFeedback:
      'No essay answer was provided, so none of the grading criteria could be satisfied.',
    maximumMarks: roundMarks(maximumMarks),
  };
}

/**
 * Normalizes LLM-suggested criterion max marks onto clean 0.5 increments whose
 * total equals the requested question maximumMarks exactly.
 */
export function normalizeSuggestedCriteria(rawCriteria, maximumMarks) {
  const targetTotal = roundMarks(maximumMarks);
  const count = rawCriteria.length;
  if (count === 0 || targetTotal <= 0) {
    throw new ResponseValidationError(
      'INVALID_SUGGESTED_RUBRIC',
      'Suggested rubric must include criteria and positive maximumMarks.'
    );
  }

  const rawTotal = rawCriteria.reduce(
    (sum, item) => sum + Number(item.max_marks || 1),
    0
  );
  const scaled = rawCriteria.map((item) => {
    const proportion = rawTotal > 0 ? Number(item.max_marks) / rawTotal : 1 / count;
    const snapped = Math.max(0.5, Math.round(proportion * targetTotal * 2) / 2);
    return {
      title: item.title.trim(),
      description: item.description.trim(),
      maxMarks: snapped,
    };
  });

  let currentSum = roundMarks(
    scaled.reduce((acc, item) => acc + item.maxMarks, 0)
  );
  let diff = roundMarks(targetTotal - currentSum);

  // Adjust in 0.5 steps so sum matches targetTotal cleanly.
  let idx = 0;
  let guard = 0;
  while (Math.abs(diff) >= 0.25 && guard < 200) {
    const step = diff > 0 ? 0.5 : -0.5;
    const candidate = roundMarks(scaled[idx].maxMarks + step);
    if (candidate >= 0.5 || diff > 0) {
      scaled[idx].maxMarks = candidate;
      currentSum = roundMarks(currentSum + step);
      diff = roundMarks(targetTotal - currentSum);
    }
    idx = (idx + 1) % scaled.length;
    guard++;
  }

  // Final sub-0.5 fractional residual adjustment if question points has custom decimals.
  const residual = roundMarks(targetTotal - currentSum);
  if (Math.abs(residual) > 0.001 && scaled[0].maxMarks + residual > 0) {
    scaled[0].maxMarks = roundMarks(scaled[0].maxMarks + residual);
  }

  return scaled.map((item, order) => ({
    criterionId: `criterion_${String(order + 1).padStart(3, '0')}`,
    title: item.title,
    description: item.description,
    maxMarks: item.maxMarks,
    order,
  }));
}
