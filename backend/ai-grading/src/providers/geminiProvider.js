import { ApiError, GoogleGenAI } from '@google/genai';

import {
  ESSAY_EVALUATION_RESPONSE_JSON_SCHEMA,
  RUBRIC_SUGGESTION_RESPONSE_JSON_SCHEMA,
} from '../schemas.js';
import { LlmProvider, LlmProviderError } from './llmProvider.js';

export const DEFAULT_GEMINI_FALLBACK_MODELS = Object.freeze([
  'gemini-3.1-flash-lite',
  'gemini-flash-lite-latest',
  'gemini-3.1-flash-lite-preview',
]);

/**
 * Free-tier compatible Google Gemini implementation built on `@google/genai`.
 */
export class GeminiLlmProvider extends LlmProvider {
  constructor({
    apiKey,
    model = 'gemini-3.5-flash-lite',
    fallbackModels = null,
    client = null,
  }) {
    super();
    this._apiKey = apiKey || '';
    this._model = model;
    this._lastUsedModel = model;
    this._client = client;
    if (Array.isArray(fallbackModels)) {
      this._fallbackModels = fallbackModels.filter((m) => m && m !== model);
    } else if (client) {
      // Preserve single-model behavior for explicit mock clients in tests.
      this._fallbackModels = [];
    } else {
      this._fallbackModels = DEFAULT_GEMINI_FALLBACK_MODELS.filter(
        (m) => m !== model
      );
    }
  }

  get providerName() {
    return 'google_gemini';
  }

  get modelName() {
    return this._lastUsedModel || this._model;
  }

  _getClient() {
    if (this._client) {
      return this._client;
    }
    if (!this._apiKey) {
      throw new LlmProviderError(
        'MISSING_API_KEY',
        'GEMINI_API_KEY is missing in environment configuration.',
        { retryable: false }
      );
    }
    this._client = new GoogleGenAI({ apiKey: this._apiKey });
    return this._client;
  }

  async _generateWithModel({
    client,
    model,
    systemInstruction,
    userPrompt,
    responseJsonSchema,
    maxOutputTokens,
    timeoutMs,
  }) {
    const controller = new AbortController();
    const timeoutHandle = setTimeout(() => {
      controller.abort(
        new Error(`Gemini request timed out after ${timeoutMs}ms`)
      );
    }, timeoutMs);

    try {
      const response = await client.models.generateContent({
        model,
        contents: userPrompt,
        config: {
          systemInstruction,
          temperature: 0.1,
          maxOutputTokens,
          responseMimeType: 'application/json',
          responseJsonSchema,
          abortSignal: controller.signal,
        },
      });

      const text = typeof response?.text === 'string' ? response.text : '';
      if (!text.trim()) {
        throw new LlmProviderError(
          'EMPTY_RESPONSE',
          'Gemini returned an empty response body.',
          { retryable: true }
        );
      }
      this._lastUsedModel = model;
      return text;
    } catch (error) {
      throw this._classifyError(error);
    } finally {
      clearTimeout(timeoutHandle);
    }
  }

  async _generateJson({
    systemInstruction,
    userPrompt,
    responseJsonSchema,
    maxOutputTokens,
    timeoutMs,
  }) {
    const client = this._getClient();
    const candidates = [this._model, ...this._fallbackModels];
    const perAttemptTimeoutMs = Math.max(
      3000,
      Math.floor(timeoutMs / candidates.length)
    );
    let lastError = null;

    for (let i = 0; i < candidates.length; i++) {
      const candidateModel = candidates[i];
      try {
        return await this._generateWithModel({
          client,
          model: candidateModel,
          systemInstruction,
          userPrompt,
          responseJsonSchema,
          maxOutputTokens,
          timeoutMs: candidates.length === 1 ? timeoutMs : perAttemptTimeoutMs,
        });
      } catch (error) {
        lastError = error;
        const canFallback =
          i < candidates.length - 1 &&
          error instanceof LlmProviderError &&
          error.retryable === true &&
          error.code !== 'TIMEOUT';
        if (!canFallback) {
          throw error;
        }
      }
    }

    throw lastError;
  }

  _classifyError(error) {
    if (error instanceof LlmProviderError) {
      return error;
    }

    const message = String(error?.message || error || 'Unknown Gemini API error');
    const lower = message.toLowerCase();

    if (
      error?.name === 'AbortError' ||
      lower.includes('timed out') ||
      lower.includes('timeout') ||
      lower.includes('aborted')
    ) {
      return new LlmProviderError('TIMEOUT', `LLM request timed out: ${message}`, {
        retryable: true,
        cause: error,
      });
    }

    const status =
      error instanceof ApiError
        ? error.status
        : typeof error?.status === 'number'
          ? error.status
          : null;

    if (status === 429 || lower.includes('quota') || lower.includes('rate limit')) {
      return new LlmProviderError(
        'RATE_LIMIT',
        `Gemini free-tier rate limit / quota exceeded: ${message}`,
        { retryable: true, cause: error }
      );
    }

    if (status === 401 || status === 403 || lower.includes('api key')) {
      return new LlmProviderError(
        'AUTH',
        `Gemini authentication or API key permission error: ${message}`,
        { retryable: false, cause: error }
      );
    }

    if (status !== null && status >= 500) {
      return new LlmProviderError(
        'PROVIDER_UNAVAILABLE',
        `Gemini temporary server error (${status}): ${message}`,
        { retryable: true, cause: error }
      );
    }

    if (
      lower.includes('econnreset') ||
      lower.includes('enotfound') ||
      lower.includes('network') ||
      lower.includes('fetch failed')
    ) {
      return new LlmProviderError(
        'PROVIDER_UNAVAILABLE',
        `Network error reaching Gemini API: ${message}`,
        { retryable: true, cause: error }
      );
    }

    return new LlmProviderError('PROVIDER_ERROR', message, {
      retryable: false,
      cause: error,
    });
  }

  async evaluateEssay({
    systemInstruction,
    userPrompt,
    maxOutputTokens = 1500,
    timeoutMs = 25000,
  }) {
    return this._generateJson({
      systemInstruction,
      userPrompt,
      responseJsonSchema: ESSAY_EVALUATION_RESPONSE_JSON_SCHEMA,
      maxOutputTokens,
      timeoutMs,
    });
  }

  async suggestRubric({
    systemInstruction,
    userPrompt,
    maxOutputTokens = 1000,
    timeoutMs = 25000,
  }) {
    return this._generateJson({
      systemInstruction,
      userPrompt,
      responseJsonSchema: RUBRIC_SUGGESTION_RESPONSE_JSON_SCHEMA,
      maxOutputTokens,
      timeoutMs,
    });
  }
}
