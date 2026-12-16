import 'dart:async';

import '../../authentication/models/auth_user.dart';
import '../models/quiz.dart';
import '../models/quiz_question.dart';
import '../models/quiz_submission.dart';
import 'quiz_repository.dart';

/// In-memory [QuizRepository] for offline unit/widget testing.
class MockQuizRepository implements QuizRepository {
  final Map<String, Quiz> _quizzes = <String, Quiz>{};
  final Map<String, List<QuizQuestion>> _questionsByQuiz =
      <String, List<QuizQuestion>>{};
  final Map<String, List<QuizSubmission>> _submissionsBySession =
      <String, List<QuizSubmission>>{};
  final StreamController<void> _updates = StreamController<void>.broadcast();

  @override
  Future<Quiz> createQuizWithQuestions({
    required Quiz quiz,
    required List<QuizQuestion> questions,
  }) async {
    if (questions.length != 5) {
      throw ArgumentError('ClassTrack quizzes require exactly 5 questions.');
    }
    final String id = quiz.quizId.isNotEmpty
        ? quiz.quizId
        : 'quiz_${DateTime.now().microsecondsSinceEpoch}';
    final Quiz stored = Quiz(
      quizId: id,
      sessionId: quiz.sessionId,
      classId: quiz.classId,
      teacherId: quiz.teacherId,
      title: quiz.title,
      questionCount: 5,
      createdAt: DateTime.now(),
    );
    _quizzes[id] = stored;
    _questionsByQuiz[id] = List<QuizQuestion>.unmodifiable(questions);
    return stored;
  }

  @override
  Future<Quiz?> getQuiz(String quizId) async => _quizzes[quizId];

  @override
  Future<List<QuizQuestion>> fetchQuizQuestions(String quizId) async {
    return _questionsByQuiz[quizId] ?? const <QuizQuestion>[];
  }

  @override
  Future<QuizSubmission> submitQuizAnswers({
    required Quiz quiz,
    required List<QuizQuestion> questions,
    required AuthUser student,
    required List<int> selectedAnswers,
  }) async {
    if (questions.length != 5 || selectedAnswers.length != 5) {
      throw ArgumentError('Exactly 5 answers are required.');
    }
    final String submissionId = '${quiz.sessionId}_${student.uid}';
    final List<QuizSubmission> current = List<QuizSubmission>.from(
      _submissionsBySession[quiz.sessionId] ?? const <QuizSubmission>[],
    );
    if (current.any((QuizSubmission s) => s.submissionId == submissionId)) {
      throw StateError('Quiz already submitted for this session.');
    }

    int score = 0;
    for (int i = 0; i < 5; i++) {
      if (selectedAnswers[i] == questions[i].correctOptionIndex) {
        score++;
      }
    }

    final QuizSubmission submission = QuizSubmission(
      submissionId: submissionId,
      quizId: quiz.quizId,
      sessionId: quiz.sessionId,
      classId: quiz.classId,
      teacherId: quiz.teacherId,
      studentId: student.uid,
      studentName: student.fullName,
      studentAcademicId: student.academicId,
      answers: selectedAnswers,
      score: score,
      totalQuestions: 5,
      submittedAt: DateTime.now(),
    );
    current.insert(0, submission);
    _submissionsBySession[quiz.sessionId] = current;
    _updates.add(null);
    return submission;
  }

  @override
  Future<QuizSubmission?> getStudentSubmission({
    required String sessionId,
    required String studentId,
  }) async {
    final String submissionId = '${sessionId}_$studentId';
    for (final QuizSubmission s
        in _submissionsBySession[sessionId] ?? const <QuizSubmission>[]) {
      if (s.submissionId == submissionId) return s;
    }
    return null;
  }

  @override
  Stream<List<QuizSubmission>> watchSessionQuizSubmissions({
    required String sessionId,
    required String teacherId,
  }) async* {
    yield List<QuizSubmission>.unmodifiable(
      _submissionsBySession[sessionId] ?? const <QuizSubmission>[],
    );
    await for (final _ in _updates.stream) {
      yield List<QuizSubmission>.unmodifiable(
        _submissionsBySession[sessionId] ?? const <QuizSubmission>[],
      );
    }
  }
}
