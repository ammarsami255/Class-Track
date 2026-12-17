import 'dart:async';

import '../../authentication/models/auth_user.dart';
import '../models/quiz.dart';
import '../models/quiz_question.dart';
import '../models/quiz_submission.dart';
import 'firestore_quiz_repository.dart';
import 'quiz_repository.dart';

/// In-memory [QuizRepository] supporting dynamic multi-type quizzes for tests/offline mode.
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
    if (questions.isEmpty) {
      throw ArgumentError('ClassTrack quizzes require at least 1 question.');
    }
    final String id = quiz.quizId.isNotEmpty
        ? quiz.quizId
        : 'quiz_${DateTime.now().microsecondsSinceEpoch}';
    final double totalMarks = questions.fold<double>(
      0.0,
      (double sum, QuizQuestion q) => sum + q.points,
    );

    final List<QuizQuestion> persisted = <QuizQuestion>[];
    for (int i = 0; i < questions.length; i++) {
      final QuizQuestion q = questions[i];
      persisted.add(
        QuizQuestion(
          questionId: q.questionId.isNotEmpty ? q.questionId : 'q_$i',
          order: i,
          title: q.title,
          prompt: q.prompt,
          type: q.type,
          options: q.options,
          allowMultipleAnswers: q.allowMultipleAnswers,
          correctOptionIndices: q.correctOptionIndices,
          acceptedAnswers: q.acceptedAnswers,
          caseSensitive: q.caseSensitive,
          sampleAnswer: q.sampleAnswer,
          matchingPairs: q.matchingPairs,
          points: q.points,
          attachmentUrl: q.attachmentUrl,
          explanation: q.explanation,
        ),
      );
    }

    final Quiz stored = Quiz(
      quizId: id,
      sessionId: quiz.sessionId,
      classId: quiz.classId,
      teacherId: quiz.teacherId,
      title: quiz.title,
      description: quiz.description,
      questionCount: persisted.length,
      totalMarks: totalMarks,
      timeLimitSeconds: quiz.timeLimitSeconds,
      passingScorePercent: quiz.passingScorePercent,
      randomizeQuestions: quiz.randomizeQuestions,
      randomizeOptions: quiz.randomizeOptions,
      createdAt: DateTime.now(),
    );
    _quizzes[id] = stored;
    _questionsByQuiz[id] = List<QuizQuestion>.unmodifiable(persisted);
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
    List<int>? selectedAnswers,
    List<QuizQuestionAnswer>? questionAnswers,
  }) async {
    final String submissionId = '${quiz.sessionId}_${student.uid}';
    final List<QuizSubmission> current = List<QuizSubmission>.from(
      _submissionsBySession[quiz.sessionId] ?? const <QuizSubmission>[],
    );
    if (current.any((QuizSubmission s) => s.submissionId == submissionId)) {
      throw StateError('Quiz already submitted for this session.');
    }

    final QuizSubmission submission = buildEvaluatedSubmission(
      submissionId: submissionId,
      quiz: quiz,
      questions: questions,
      student: student,
      selectedAnswers: selectedAnswers,
      questionAnswers: questionAnswers,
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

  /// Seeds a submission directly into memory for offline history tests.
  void seedSubmission(QuizSubmission submission) {
    final List<QuizSubmission> current = List<QuizSubmission>.from(
      _submissionsBySession[submission.sessionId] ?? const <QuizSubmission>[],
    );
    current.removeWhere(
      (QuizSubmission s) => s.submissionId == submission.submissionId,
    );
    current.add(submission);
    current.sort(
      (QuizSubmission a, QuizSubmission b) =>
          b.submittedAt.compareTo(a.submittedAt),
    );
    _submissionsBySession[submission.sessionId] = current;
    _updates.add(null);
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

  @override
  Future<List<QuizSubmission>> fetchSessionQuizSubmissions({
    required String sessionId,
    required String teacherId,
  }) async {
    final List<QuizSubmission> list =
        (_submissionsBySession[sessionId] ?? const <QuizSubmission>[])
            .where((QuizSubmission s) => s.teacherId == teacherId)
            .toList();
    list.sort(
      (QuizSubmission a, QuizSubmission b) =>
          b.submittedAt.compareTo(a.submittedAt),
    );
    return List<QuizSubmission>.unmodifiable(list);
  }

  @override
  Future<QuizSubmission> gradeSubmissionQuestion({
    required QuizSubmission submission,
    required List<QuizQuestion> questions,
    required String questionId,
    required bool isCorrect,
  }) async {
    final QuizSubmission updated = buildManuallyGradedSubmission(
      submission: submission,
      questions: questions,
      questionId: questionId,
      isCorrect: isCorrect,
    );
    seedSubmission(updated);
    return updated;
  }

  @override
  Future<List<QuizSubmission>> fetchStudentClassSubmissions({
    required String classId,
    required String studentId,
  }) async {
    final List<QuizSubmission> list = _submissionsBySession.values
        .expand((List<QuizSubmission> items) => items)
        .where(
          (QuizSubmission s) =>
              s.classId == classId && s.studentId == studentId,
        )
        .toList();
    list.sort(
      (QuizSubmission a, QuizSubmission b) =>
          b.submittedAt.compareTo(a.submittedAt),
    );
    return List<QuizSubmission>.unmodifiable(list);
  }
}
