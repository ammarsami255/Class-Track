import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../attendance/repositories/attendance_repository.dart';
import '../../authentication/models/auth_user.dart';
import '../../teacher_classes/models/class_summary.dart';
import '../models/ai_essay_evaluation.dart';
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
  String? _actionQuestionId;
  String? _actionMessage;
  String? _errorMessage;
  bool _isDisposed = false;

  StreamSubscription<List<AiGradingJob>>? _aiJobsSub;
  final List<StreamSubscription<AiEssayEvaluation?>> _aiEvalSubs =
      <StreamSubscription<AiEssayEvaluation?>>[];
  final Map<String, AiGradingJob> _aiJobsByQuestion =
      <String, AiGradingJob>{};
  final Map<String, AiEssayEvaluation> _aiEvaluationsByQuestion =
      <String, AiEssayEvaluation>{};
  final Map<String, Map<String, AiCriterionResult?>> _criterionOverrides =
      <String, Map<String, AiCriterionResult?>>{};
  final Map<String, String> _teacherNotesByQuestion = <String, String>{};

  SubmissionReviewArgs? get args => _args;
  Quiz? get quiz => _quiz;
  QuizSubmission? get submission => _submission;
  List<QuizQuestion> get questions => List<QuizQuestion>.unmodifiable(_questions);
  bool get isLoading => _isLoading;
  String? get gradingQuestionId => _gradingQuestionId;
  String? get actionQuestionId => _actionQuestionId;
  String? get actionMessage => _actionMessage;
  String? get errorMessage => _errorMessage;

  AiGradingJob? aiJobFor(String questionId) => _aiJobsByQuestion[questionId];

  AiEssayEvaluation? aiEvaluationFor(String questionId) =>
      _aiEvaluationsByQuestion[questionId];

  AiCriterionResult effectiveCriterionResult(
    String questionId,
    AiCriterionEvaluation criterion,
  ) {
    final Map<String, AiCriterionResult?>? overrides =
        _criterionOverrides[questionId];
    if (overrides != null && overrides.containsKey(criterion.criterionId)) {
      return overrides[criterion.criterionId] ?? criterion.result;
    }
    return criterion.effectiveResult;
  }

  bool isCriterionOverridden(
    String questionId,
    AiCriterionEvaluation criterion,
  ) {
    final AiCriterionResult effective = effectiveCriterionResult(
      questionId,
      criterion,
    );
    return effective != criterion.result;
  }

  double previewFinalMarksFor(String questionId) {
    final AiEssayEvaluation? eval = _aiEvaluationsByQuestion[questionId];
    if (eval == null) return 0;
    return eval.computeFinalMarksWith(
      _criterionOverrides[questionId] ?? const <String, AiCriterionResult?>{},
    );
  }

  String teacherFeedbackNoteFor(String questionId) {
    return _teacherNotesByQuestion[questionId] ??
        _aiEvaluationsByQuestion[questionId]?.teacherFeedbackNote ??
        '';
  }

  void _notifySafe() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  Future<void> initialize(SubmissionReviewArgs args) async {
    _cancelAiStreams();
    _args = args;
    _quiz = args.quiz;
    _submission = args.submission;
    _questions = const <QuizQuestion>[];
    _isLoading = true;
    _gradingQuestionId = null;
    _actionQuestionId = null;
    _actionMessage = null;
    _errorMessage = null;
    _aiJobsByQuestion.clear();
    _aiEvaluationsByQuestion.clear();
    _criterionOverrides.clear();
    _teacherNotesByQuestion.clear();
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
      _startAiStreams(
        args: args,
        resolvedQuiz: resolvedQuiz,
        questions: _questions,
      );
      _isLoading = false;
      _notifySafe();
    } catch (_) {
      if (_isDisposed) return;
      _questions = _buildFallbackQuestions(args.submission);
      if (_questions.isEmpty) {
        _errorMessage = 'Unable to load quiz questions right now.';
      } else {
        _startAiStreams(
          args: args,
          resolvedQuiz: args.quiz,
          questions: _questions,
        );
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

  void _startAiStreams({
    required SubmissionReviewArgs args,
    required Quiz? resolvedQuiz,
    required List<QuizQuestion> questions,
  }) {
    _cancelAiStreams();
    final List<QuizQuestion> essayQuestions = questions
        .where((QuizQuestion q) => q.type == QuizQuestionType.essay)
        .toList(growable: false);
    if (essayQuestions.isEmpty) return;

    final String teacherId =
        args.teacher?.uid ??
        resolvedQuiz?.teacherId ??
        args.classSummary.teacherId;
    if (teacherId.isEmpty) return;

    final String sessionId = args.submission.sessionId.isNotEmpty
        ? args.submission.sessionId
        : (resolvedQuiz?.sessionId ?? '');

    if (sessionId.isNotEmpty) {
      _aiJobsSub = _quizRepository
          .watchSessionAiGradingJobs(
            sessionId: sessionId,
            teacherId: teacherId,
          )
          .listen(
            (List<AiGradingJob> jobs) {
              if (_isDisposed) return;
              _aiJobsByQuestion.clear();
              for (final AiGradingJob job in jobs) {
                if (job.submissionId == args.submission.submissionId) {
                  _aiJobsByQuestion[job.questionId] = job;
                }
              }
              _notifySafe();
            },
            onError: (_) {
              // Non-fatal: manual grading remains available.
            },
          );
    }

    for (final QuizQuestion question in essayQuestions) {
      final StreamSubscription<AiEssayEvaluation?> sub = _quizRepository
          .watchEvaluationForQuestion(
            submissionId: args.submission.submissionId,
            questionId: question.questionId,
            userId: teacherId,
            isTeacher: true,
          )
          .listen(
            (AiEssayEvaluation? evaluation) {
              if (_isDisposed) return;
              if (evaluation == null) {
                _aiEvaluationsByQuestion.remove(question.questionId);
              } else {
                _aiEvaluationsByQuestion[question.questionId] = evaluation;
                _criterionOverrides.putIfAbsent(question.questionId, () {
                  return <String, AiCriterionResult?>{
                    for (final AiCriterionEvaluation item
                        in evaluation.evaluations)
                      if (item.teacherOverrideResult != null)
                        item.criterionId: item.teacherOverrideResult,
                  };
                });
                if (evaluation.teacherFeedbackNote != null &&
                    !_teacherNotesByQuestion.containsKey(question.questionId)) {
                  _teacherNotesByQuestion[question.questionId] =
                      evaluation.teacherFeedbackNote!;
                }
              }
              _notifySafe();
            },
            onError: (_) {
              // Non-fatal: manual grading remains available.
            },
          );
      _aiEvalSubs.add(sub);
    }
  }

  void setCriterionOverride({
    required String questionId,
    required String criterionId,
    required AiCriterionResult? result,
  }) {
    final AiEssayEvaluation? eval = _aiEvaluationsByQuestion[questionId];
    if (eval == null) return;
    final Map<String, AiCriterionResult?> overrides = _criterionOverrides
        .putIfAbsent(questionId, () => <String, AiCriterionResult?>{});
    final AiCriterionEvaluation? targetCriterion = eval.evaluations
        .cast<AiCriterionEvaluation?>()
        .firstWhere(
          (AiCriterionEvaluation? c) => c?.criterionId == criterionId,
          orElse: () => null,
        );
    if (result == null ||
        (targetCriterion != null && result == targetCriterion.result)) {
      overrides.remove(criterionId);
    } else {
      overrides[criterionId] = result;
    }
    _actionMessage = null;
    _notifySafe();
  }

  void setTeacherFeedbackNote({
    required String questionId,
    required String note,
  }) {
    _teacherNotesByQuestion[questionId] = note;
  }

  Future<bool> approveAiEvaluation({required String questionId}) async {
    final QuizSubmission? currentSubmission = _submission;
    final AiEssayEvaluation? evaluation = _aiEvaluationsByQuestion[questionId];
    final SubmissionReviewArgs? currentArgs = _args;
    if (currentSubmission == null ||
        evaluation == null ||
        currentArgs == null ||
        _actionQuestionId != null ||
        _gradingQuestionId != null) {
      return false;
    }

    _actionQuestionId = questionId;
    _errorMessage = null;
    _actionMessage = null;
    _notifySafe();

    final String approverId =
        currentArgs.teacher?.uid ??
        _quiz?.teacherId ??
        currentArgs.classSummary.teacherId;

    try {
      final QuizSubmission updated = await _quizRepository.approveAiEvaluation(
        submission: currentSubmission,
        questions: _questions,
        evaluation: evaluation,
        criterionOverrides:
            _criterionOverrides[questionId] ??
            const <String, AiCriterionResult?>{},
        approvedBy: approverId,
        teacherFeedbackNote: teacherFeedbackNoteFor(questionId),
      );
      if (_isDisposed) return false;
      _submission = updated;
      _actionMessage = 'Final essay grade approved and published to student.';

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
      return true;
    } catch (_) {
      if (_isDisposed) return false;
      _errorMessage =
          'Unable to approve AI evaluation right now. Please try again.';
      return false;
    } finally {
      if (!_isDisposed) {
        _actionQuestionId = null;
        _notifySafe();
      }
    }
  }

  Future<bool> rejectAiEvaluation({
    required String questionId,
    String? reason,
  }) async {
    final AiEssayEvaluation? evaluation = _aiEvaluationsByQuestion[questionId];
    if (evaluation == null ||
        _actionQuestionId != null ||
        _gradingQuestionId != null) {
      return false;
    }

    _actionQuestionId = questionId;
    _errorMessage = null;
    _actionMessage = null;
    _notifySafe();

    try {
      await _quizRepository.rejectAiEvaluation(
        evaluation: evaluation,
        reason: reason,
      );
      if (_isDisposed) return false;
      _criterionOverrides.remove(questionId);
      _actionMessage =
          'AI proposal rejected. Use Right / False or request re-evaluation.';
      return true;
    } catch (_) {
      if (_isDisposed) return false;
      _errorMessage =
          'Unable to reject AI evaluation right now. Please try again.';
      return false;
    } finally {
      if (!_isDisposed) {
        _actionQuestionId = null;
        _notifySafe();
      }
    }
  }

  Future<bool> requestAiReevaluation({required String questionId}) async {
    final QuizSubmission? currentSubmission = _submission;
    if (currentSubmission == null ||
        _actionQuestionId != null ||
        _gradingQuestionId != null) {
      return false;
    }

    final QuizQuestion? question = _questions
        .cast<QuizQuestion?>()
        .firstWhere(
          (QuizQuestion? q) => q?.questionId == questionId,
          orElse: () => null,
        );
    if (question == null) return false;

    _actionQuestionId = questionId;
    _errorMessage = null;
    _actionMessage = null;
    _notifySafe();

    try {
      await _quizRepository.requestEssayReevaluation(
        submission: currentSubmission,
        question: question,
      );
      if (_isDisposed) return false;
      _criterionOverrides.remove(questionId);
      _actionMessage = 'Re-evaluation requested. Queued for local AI worker.';
      return true;
    } catch (e) {
      if (_isDisposed) return false;
      final String msg = e.toString().replaceFirst('StateError: ', '').trim();
      _errorMessage = msg.isNotEmpty
          ? msg
          : 'Unable to request AI re-evaluation right now.';
      return false;
    } finally {
      if (!_isDisposed) {
        _actionQuestionId = null;
        _notifySafe();
      }
    }
  }

  void _cancelAiStreams() {
    unawaited(_aiJobsSub?.cancel());
    _aiJobsSub = null;
    for (final StreamSubscription<AiEssayEvaluation?> sub in _aiEvalSubs) {
      unawaited(sub.cancel());
    }
    _aiEvalSubs.clear();
  }

  void clear({bool notify = true}) {
    _cancelAiStreams();
    _args = null;
    _quiz = null;
    _submission = null;
    _questions = const <QuizQuestion>[];
    _isLoading = false;
    _gradingQuestionId = null;
    _actionQuestionId = null;
    _actionMessage = null;
    _errorMessage = null;
    _aiJobsByQuestion.clear();
    _aiEvaluationsByQuestion.clear();
    _criterionOverrides.clear();
    _teacherNotesByQuestion.clear();
    if (notify) {
      _notifySafe();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _cancelAiStreams();
    super.dispose();
  }
}
