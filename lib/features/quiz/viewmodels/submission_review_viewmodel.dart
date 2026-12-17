import 'package:flutter/foundation.dart';

import '../../attendance/repositories/attendance_repository.dart';
import '../../authentication/models/auth_user.dart';
import '../../teacher_classes/models/class_summary.dart';
import '../models/quiz.dart';
import '../models/quiz_question.dart';
import '../models/quiz_submission.dart';
import '../repositories/quiz_repository.dart';

/// Route arguments for opening a student's quiz submission answers for review.
class SubmissionReviewArgs {
  final ClassSummary classSummary;
  final QuizSubmission submission;
  final Quiz? quiz;
  final AuthUser? teacher;

  const SubmissionReviewArgs({
    required this.classSummary,
    required this.submission,
    this.quiz,
    this.teacher,
  });
}

/// ViewModel managing instructor inspection and manual grading of a student's
/// [QuizSubmission], including marking essay answers as Right or False.
class SubmissionReviewViewModel extends ChangeNotifier {
  final QuizRepository _quizRepository;
  final AttendanceRepository _attendanceRepository;

  SubmissionReviewViewModel(
    this._quizRepository,
    this._attendanceRepository,
  );

  SubmissionReviewArgs? _args;
  Quiz? _quiz;
  QuizSubmission? _submission;
  List<QuizQuestion> _questions = const <QuizQuestion>[];
  bool _isLoading = false;
  String? _gradingQuestionId;
  String? _errorMessage;
  bool _isDisposed = false;

  SubmissionReviewArgs? get args => _args;
  Quiz? get quiz => _quiz;
  QuizSubmission? get submission => _submission;
  List<QuizQuestion> get questions => List<QuizQuestion>.unmodifiable(_questions);
  bool get isLoading => _isLoading;
  String? get gradingQuestionId => _gradingQuestionId;
  String? get errorMessage => _errorMessage;

  void _notifySafe() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  Future<void> initialize(SubmissionReviewArgs args) async {
    _args = args;
    _quiz = args.quiz;
    _submission = args.submission;
    _questions = const <QuizQuestion>[];
    _isLoading = true;
    _gradingQuestionId = null;
    _errorMessage = null;
    _notifySafe();

    try {
      final String quizId = args.submission.quizId;
      Quiz? resolvedQuiz = args.quiz;
      List<QuizQuestion> fetchedQuestions = const <QuizQuestion>[];

      if (quizId.isNotEmpty) {
        final Future<Quiz?> quizFuture = resolvedQuiz == null
            ? _quizRepository.getQuiz(quizId)
            : Future<Quiz?>.value(resolvedQuiz);
        final Future<List<QuizQuestion>> questionsFuture =
            _quizRepository.fetchQuizQuestions(quizId);

        final List<Object?> results = await Future.wait<Object?>(<Future<Object?>>[
          quizFuture,
          questionsFuture,
        ]);
        if (_isDisposed) return;
        resolvedQuiz = results[0] as Quiz?;
        fetchedQuestions = results[1] as List<QuizQuestion>;
      }

      _quiz = resolvedQuiz;
      _questions = fetchedQuestions.isNotEmpty
          ? fetchedQuestions
          : _buildFallbackQuestions(args.submission);
      _isLoading = false;
      _notifySafe();
    } catch (_) {
      if (_isDisposed) return;
      _questions = _buildFallbackQuestions(args.submission);
      if (_questions.isEmpty) {
        _errorMessage = 'Unable to load quiz questions right now.';
      }
      _isLoading = false;
      _notifySafe();
    }
  }

  List<QuizQuestion> _buildFallbackQuestions(QuizSubmission submission) {
    return List<QuizQuestion>.generate(submission.questionAnswers.length, (
      int i,
    ) {
      final QuizQuestionAnswer qa = submission.questionAnswers[i];
      return QuizQuestion(
        questionId: qa.questionId.isNotEmpty ? qa.questionId : 'q_$i',
        order: i,
        prompt: 'Question ${i + 1}',
        type: qa.type,
        points: qa.maxMarks > 0 ? qa.maxMarks : 1.0,
      );
    }, growable: false);
  }

  /// Marks a submitted question as right (`isCorrect == true`) or false
  /// (`isCorrect == false`), recomputes totals, persists the submission, and
  /// best-effort syncs the student's `AttendanceRecord.quizScore`.
  Future<void> gradeQuestion({
    required String questionId,
    required bool isCorrect,
  }) async {
    final QuizSubmission? current = _submission;
    if (current == null || _gradingQuestionId != null) return;

    _gradingQuestionId = questionId;
    _errorMessage = null;
    _notifySafe();

    try {
      final QuizSubmission updated = await _quizRepository.gradeSubmissionQuestion(
        submission: current,
        questions: _questions,
        questionId: questionId,
        isCorrect: isCorrect,
      );
      if (_isDisposed) return;
      _submission = updated;

      // Keep Attendance tab summary count aligned with finalized question score.
      try {
        await _attendanceRepository.updateStudentQuizScore(
          sessionId: updated.sessionId,
          studentId: updated.studentId,
          quizScore: updated.score,
          quizTotal: updated.totalQuestions,
        );
      } catch (_) {
        // Non-fatal: quiz submission document holds authoritative score.
      }
    } catch (_) {
      if (_isDisposed) return;
      _errorMessage = 'Unable to save grade right now. Please try again.';
    } finally {
      if (!_isDisposed) {
        _gradingQuestionId = null;
        _notifySafe();
      }
    }
  }

  void clear({bool notify = true}) {
    _args = null;
    _quiz = null;
    _submission = null;
    _questions = const <QuizQuestion>[];
    _isLoading = false;
    _gradingQuestionId = null;
    _errorMessage = null;
    if (notify) {
      _notifySafe();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
