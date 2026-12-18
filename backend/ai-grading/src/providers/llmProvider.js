/**
 * Typed provider error enabling bounded retry vs permanent review routing.
 */
export class LlmProviderError extends Error {
  constructor(code, message, { retryable = false, cause = null } = {}) {
    super(message);
    this.name = 'LlmProviderError';
    this.code = code;
    this.retryable = retryable;
    this.permanent = !retryable;
    this.cause = cause;
  }
}

/**
 * Provider-agnostic abstraction over external LLM APIs.
 * Allows swapping Gemini for another provider without touching grading logic.
 */
export class LlmProvider {
  get providerName() {
    throw new Error('providerName must be implemented by subclass.');
  }

  get modelName() {
    throw new Error('modelName must be implemented by subclass.');
  }

  /**
   * Evaluates an essay submission against approved rubric criteria and returns
   * raw JSON text/object conforming to ESSAY_EVALUATION_RESPONSE_JSON_SCHEMA.
   */
  async evaluateEssay(_params) {
    throw new Error('evaluateEssay must be implemented by subclass.');
  }

  /**
   * Suggests initial rubric criteria for a teacher-authored essay prompt.
   */
  async suggestRubric(_params) {
    throw new Error('suggestRubric must be implemented by subclass.');
  }
}
