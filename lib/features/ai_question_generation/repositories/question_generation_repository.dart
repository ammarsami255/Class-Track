import '../models/question_generation_models.dart';

/// Isolated data-source interface for AI-powered quiz question draft generation.
///
/// Implementations must NEVER persist drafts directly to `quizzes`.
abstract class QuestionGenerationRepository {
  Future<List<GeneratedQuestionDraft>> generateQuestions(
    QuizGenerationRequestParams params,
  );
}
