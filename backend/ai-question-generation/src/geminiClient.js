import { ApiError, GoogleGenAI } from '@google/genai';

import { QUESTION_GENERATION_JSON_SCHEMA } from './validation.js';

export const DEFAULT_QUESTION_GEN_FALLBACK_MODELS = Object.freeze([
  'gemini-3.1-flash-lite',
  'gemini-flash-lite-latest',
  'gemini-3.1-flash-lite-preview',
]);

export class QuestionGenProviderError extends Error {
  constructor(code, message, { retryable = false, cause = null } = {}) {
    super(message);
    this.name = 'QuestionGenProviderError';
    this.code = code;
    this.retryable = retryable;
    this.cause = cause;
  }
}

/**
 * Standalone Gemini client dedicated solely to AI Quiz Question Generation.
 * Completely independent from Essay Grading / Criteria Suggestion.
 */
export class QuizGeneratorGeminiClient {
  constructor({
    apiKey,
    model = 'gemini-3.5-flash-lite',
    fallbackModels = null,
    client = null,
  }) {
    this._apiKey = apiKey || '';
    this._model = model;
    this._lastUsedModel = model;
    this._client = client;

    if (Array.isArray(fallbackModels)) {
      this._fallbackModels = fallbackModels.filter((m) => m && m !== model);
    } else if (client) {
      this._fallbackModels = [];
    } else {
      this._fallbackModels = DEFAULT_QUESTION_GEN_FALLBACK_MODELS.filter(
        (m) => m !== model
      );
    }
  }

  get modelName() {
    return this._lastUsedModel || this._model;
  }

  _getClient() {
    if (this._client) return this._client;
    if (!this._apiKey) {
      throw new QuestionGenProviderError(
        'MISSING_API_KEY',
        'Gemini API key is missing in backend/ai-question-generation configuration.',
        { retryable: false }
      );
    }
    this._client = new GoogleGenAI({ apiKey: this._apiKey });
    return this._client;
  }

  _classifyError(error) {
    if (error instanceof QuestionGenProviderError) {
      return error;
    }
    const message = String(error?.message || error || 'Unknown AI service error');
    const lower = message.toLowerCase();

    if (
      error?.name === 'AbortError' ||
      lower.includes('timed out') ||
      lower.includes('timeout') ||
      lower.includes('aborted')
    ) {
      return new QuestionGenProviderError(
        'TIMEOUT',
        `AI generation request timed out: ${message}`,
        { retryable: true, cause: error }
      );
    }

    const status =
      error instanceof ApiError
        ? error.status
        : typeof error?.status === 'number'
          ? error.status
          : null;

    if (
      status === 429 ||
      lower.includes('quota') ||
      lower.includes('rate limit')
    ) {
      return new QuestionGenProviderError(
        'RATE_LIMIT',
        'AI rate limit reached temporarily. Please retry in a moment.',
        { retryable: true, cause: error }
      );
    }

    if (status === 401 || status === 403 || lower.includes('api key')) {
      return new QuestionGenProviderError(
        'AUTH_ERROR',
        'AI service authentication failed. Verify backend API key configuration.',
        { retryable: false, cause: error }
      );
    }

    if (status !== null && status >= 500) {
      return new QuestionGenProviderError(
        'SERVICE_UNAVAILABLE',
        `AI service temporarily unavailable (${status}). Please try again.`,
        { retryable: true, cause: error }
      );
    }

    if (
      lower.includes('econnreset') ||
      lower.includes('enotfound') ||
      lower.includes('network') ||
      lower.includes('fetch failed')
    ) {
      return new QuestionGenProviderError(
        'NETWORK_ERROR',
        `Network failure contacting AI service: ${message}`,
        { retryable: true, cause: error }
      );
    }

    return new QuestionGenProviderError('PROVIDER_ERROR', message, {
      retryable: false,
      cause: error,
    });
  }

  async _callWithModel({
    client,
    model,
    systemInstruction,
    userPrompt,
    maxOutputTokens,
    timeoutMs,
  }) {
    const controller = new AbortController();
    const timer = setTimeout(() => {
      controller.abort(
        new Error(`Question generation timed out after ${timeoutMs}ms`)
      );
    }, timeoutMs);

    try {
      const response = await client.models.generateContent({
        model,
        contents: userPrompt,
        config: {
          systemInstruction,
          temperature: 0.4,
          maxOutputTokens,
          responseMimeType: 'application/json',
          responseJsonSchema: QUESTION_GENERATION_JSON_SCHEMA,
          abortSignal: controller.signal,
        },
      });
      const text = typeof response?.text === 'string' ? response.text : '';
      if (!text.trim()) {
        throw new QuestionGenProviderError(
          'EMPTY_RESPONSE',
          'AI service returned an empty response.',
          { retryable: true }
        );
      }
      this._lastUsedModel = model;
      return text;
    } catch (error) {
      throw this._classifyError(error);
    } finally {
      clearTimeout(timer);
    }
  }

  async generateQuestionsJson({
    systemInstruction,
    userPrompt,
    maxOutputTokens = 4096,
    timeoutMs = 25000,
  }) {
    const client = this._getClient();
    const candidates = [this._model, ...this._fallbackModels];
    const perAttemptTimeoutMs = Math.max(
      4000,
      Math.floor(timeoutMs / candidates.length)
    );
    let lastError = null;

    for (let i = 0; i < candidates.length; i++) {
      try {
        return await this._callWithModel({
          client,
          model: candidates[i],
          systemInstruction,
          userPrompt,
          maxOutputTokens,
          timeoutMs: candidates.length === 1 ? timeoutMs : perAttemptTimeoutMs,
        });
      } catch (error) {
        lastError = error;
        const canFallback =
          i < candidates.length - 1 &&
          error instanceof QuestionGenProviderError &&
          error.retryable === true &&
          error.code !== 'TIMEOUT';
        if (!canFallback) {
          throw error;
        }
      }
    }

    throw lastError;
  }
}
