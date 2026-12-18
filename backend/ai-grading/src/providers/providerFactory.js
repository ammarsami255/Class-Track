import { GeminiLlmProvider } from './geminiProvider.js';
import { LlmProviderError } from './llmProvider.js';

/**
 * Instantiates the configured external LLM provider behind LlmProvider.
 */
export function createLlmProvider(config) {
  switch (config.llmProvider) {
    case 'google_gemini':
      return new GeminiLlmProvider({
        apiKey: config.geminiApiKey,
        model: config.geminiModel,
      });
    default:
      throw new LlmProviderError(
        'UNSUPPORTED_PROVIDER',
        `Unsupported LLM_PROVIDER "${config.llmProvider}". Supported: google_gemini.`,
        { retryable: false }
      );
  }
}
