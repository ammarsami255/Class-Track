/**
 * Builds isolated system and user prompts strictly for Quiz Question Generation
 * from a teacher-supplied lecture title and optional lecture context.
 */
export function buildQuestionGenerationPrompts({
  lectureTitle,
  lectureContext = '',
  questionCount,
  allowedTypes = ['mcq', 'true_false', 'short_answer', 'essay'],
  avoidPrompts = [],
}) {
  const safeTitle = String(lectureTitle || '').trim();
  const safeContext = String(lectureContext || '').trim();
  const safeTypes = allowedTypes.join(', ');

  const systemInstruction = [
    'You are an academic university quiz author assisting a lecturer.',
    'Generate clear, fair, university-level draft quiz questions directly aligned with the supplied lecture.',
    '',
    'STRICT OUTPUT & COUNT RULES:',
    `- Generate EXACTLY ${questionCount} question(s) — never fewer, never more.`,
    `- Allowed question types ONLY: ${safeTypes}.`,
    '- Every question must test a distinct concept — NEVER repeat or paraphrase another question in the set or in the avoid list.',
    '- Keep wording unambiguous and educationally sound.',
    '',
    'PER-TYPE FORMAT RULES:',
    '- "mcq": provide exactly 4 distinct, non-empty plausible options, and set "correct_option_index" (0..3) to the single clearly correct option.',
    '- "true_false": set "options" to ["True", "False"] and "correct_option_index" to 0 (for True) or 1 (for False). Provide an unambiguous factual statement.',
    '- "short_answer": set "accepted_answers" to 1 to 3 concise valid expected text answers.',
    '- "essay": set "sample_answer" to key points a lecturer expects when grading manually.',
    '- Output strictly valid JSON matching the schema with no commentary or markdown fences.',
  ].join('\n');

  const avoidSection =
    Array.isArray(avoidPrompts) && avoidPrompts.length > 0
      ? `\nDO NOT REPEAT OR PARAPHRASE THESE EXISTING QUESTIONS:\n${avoidPrompts
          .map((p, idx) => `${idx + 1}. ${String(p).trim()}`)
          .join('\n')}`
      : '';

  const userPrompt = [
    `Lecture Title: ${safeTitle}`,
    safeContext
      ? `Lecture Context / Learning Objectives / Topics:\n${safeContext}`
      : 'Lecture Context: (None provided — derive well-structured core university concepts from the lecture title.)',
    `Exact Question Count Required: ${questionCount}`,
    `Allowed Question Types: ${safeTypes}`,
    avoidSection,
  ]
    .filter(Boolean)
    .join('\n\n');

  return { systemInstruction, userPrompt };
}
