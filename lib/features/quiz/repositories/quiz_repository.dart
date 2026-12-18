import '../../authentication/models/auth_user.dart';
import '../models/ai_essay_evaluation.dart';
import '../models/essay_rubric.dart';
import '../models/quiz.dart';
import '../models/quiz_question.dart';
import '../models/quiz_submission.dart';

/// Repository contract for managing dynamic quizzes, rubrics, AI evaluations,
/// and student submissions.
abstract interface class QuizRepository {
  Future<Quiz> createQuizWithQuestions({
    required Quiz quiz,
    required List<QuizQuestion> questions,
  });

  Future<Quiz?> getQuiz(String quizId);

  Future<List<QuizQuestion>> fetchQuizQuestions(String quizId);

  Future<EssayRubric?> getEssayRubric(String rubricId);

  Future<List<RubricCriterion>> suggestRubricCriteria({
    required String classId,
    required String teacherId,
    required String questionId,
    required String questionPrompt,
    required double maximumMarks,
    String? modelAnswer,
  });

  Future<QuizSubmission> submitQuizAnswers({
    required Quiz quiz,
    required List<QuizQuestion> questions,
    required AuthUser student,
    List<int>? selectedAnswers,
    List<QuizQuestionAnswer>? questionAnswers,
  });

  Future<QuizSubmission?> getStudentSubmission({
    required String sessionId,
    required String studentId,
  });

  Stream<List<QuizSubmission>> watchSessionQuizSubmissions({
    required String sessionId,
    required String teacherId,
  });

  Future<List<QuizSubmission>> fetchSessionQuizSubmissions({
    required String sessionId,
    required String teacherId,
  });

  Future<QuizSubmission> gradeSubmissionQuestion({
    required QuizSubmission submission,
    required List<QuizQuestion> questions,
    required String questionId,
    required bool isCorrect,
  });

  Stream<List<AiGradingJob>> watchSessionAiGradingJobs({
    required String sessionId,
    required String teacherId,
  });

  Stream<List<AiGradingJob>> watchSubmissionAiGradingJobs({
    required String submissionId,
    required String studentId,
  });

  Stream<AiEssayEvaluation?> watchEvaluationForQuestion({
    required String submissionId,
    required String questionId,
    required String userId,
    required bool isTeacher,
  });

  Future<QuizSubmission> approveAiEvaluation({
    required QuizSubmission submission,
    required List<QuizQuestion> questions,
    required AiEssayEvaluation evaluation,
    required Map<String, AiCriterionResult?> criterionOverrides,
    required String approvedBy,
    String? teacherFeedbackNote,
  });

  Future<void> rejectAiEvaluation({
    required AiEssayEvaluation evaluation,
    String? reason,
  });

  Future<void> requestEssayReevaluation({
    required QuizSubmission submission,
    required QuizQuestion question,
  });

  Future<List<QuizSubmission>> fetchStudentClassSubmissions({
    required String classId,
    required String studentId,
  });
}
