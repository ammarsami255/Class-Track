import '../../authentication/models/auth_user.dart';
import '../models/quiz.dart';
import '../models/quiz_question.dart';
import '../models/quiz_submission.dart';

/// Repository contract for managing 5-question quizzes and student submissions.
abstract interface class QuizRepository {
  Future<Quiz> createQuizWithQuestions({
    required Quiz quiz,
    required List<QuizQuestion> questions,
  });

  Future<Quiz?> getQuiz(String quizId);

  Future<List<QuizQuestion>> fetchQuizQuestions(String quizId);

  Future<QuizSubmission> submitQuizAnswers({
    required Quiz quiz,
    required List<QuizQuestion> questions,
    required AuthUser student,
    required List<int> selectedAnswers,
  });

  Future<QuizSubmission?> getStudentSubmission({
    required String sessionId,
    required String studentId,
  });

  Stream<List<QuizSubmission>> watchSessionQuizSubmissions({
    required String sessionId,
    required String teacherId,
  });
}
