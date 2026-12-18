import 'dart:async';

import '../../authentication/models/auth_user.dart';
import '../models/ai_essay_evaluation.dart';
import '../models/essay_rubric.dart';
import '../models/quiz.dart';
import '../models/quiz_question.dart';
import '../models/quiz_submission.dart';
import 'firestore_quiz_repository.dart';
import 'quiz_repository.dart';

/// In-memory [QuizRepository] supporting dynamic multi-type quizzes, versioned
/// Essay rubrics, and simulated AI evaluations for tests/offline mode.
class MockQuizRepository implements QuizRepository {
  final Map<String, Quiz> _quizzes = <String, Quiz>{};
  final Map<String, List<QuizQuestion>> _questionsByQuiz =
      <String, List<QuizQuestion>>{};
  final Map<String, List<QuizSubmission>> _submissionsBySession =
      <String, List<QuizSubmission>>{};
  final Map<String, EssayRubric> _rubrics = <String, EssayRubric>{};
  final Map<String, AiGradingJob> _aiJobs = <String, AiGradingJob>{};
  final Map<String, AiEssayEvaluation> _aiEvaluations =
      <String, AiEssayEvaluation>{};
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
      final String qId = q.questionId.isNotEmpty ? q.questionId : 'q_$i';
      String? resolvedRubricId = q.rubricId;
      int? resolvedRubricVersion = q.rubricVersion;
      EssayRubric? resolvedRubric = q.rubric;

      if (q.type == QuizQuestionType.essay && q.rubric != null) {
        final int version = q.rubric!.version >= 1 ? q.rubric!.version : 1;
        resolvedRubricId = EssayRubric.buildVersionedId(
          quizId: id,
          questionId: qId,
          version: version,
        );
        resolvedRubricVersion = version;
        if (!_rubrics.containsKey(resolvedRubricId)) {
          resolvedRubric = q.rubric!.copyWith(
            rubricId: resolvedRubricId,
            quizId: id,
            questionId: qId,
            classId: quiz.classId,
            teacherId: quiz.teacherId,
            version: version,
            status: RubricStatus.approved,
            approvedAt: DateTime.now(),
            createdAt: DateTime.now(),
          );
          _rubrics[resolvedRubricId] = resolvedRubric;
          if (version > 1) {
            final String prevId = EssayRubric.buildVersionedId(
              quizId: id,
              questionId: qId,
              version: version - 1,
            );
            final EssayRubric? prev = _rubrics[prevId];
            if (prev != null) {
              _rubrics[prevId] = prev.copyWith(status: RubricStatus.archived);
            }
          }
        }
      }

      persisted.add(
        QuizQuestion(
          questionId: qId,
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
          rubricId: resolvedRubricId,
          rubricVersion: resolvedRubricVersion,
          rubric: resolvedRubric,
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
  Future<EssayRubric?> getEssayRubric(String rubricId) async =>
      _rubrics[rubricId];

  List<RubricCriterion>? nextSuggestedCriteria;
  Object? nextSuggestionError;
  int reevaluationRequestsCount = 0;

  void seedAiJob(AiGradingJob job) {
    _aiJobs[job.jobId] = job;
    _updates.add(null);
  }

  void seedAiEvaluation(AiEssayEvaluation evaluation) {
    _aiEvaluations[evaluation.evaluationId] = evaluation;
    _updates.add(null);
  }

  @override
  Future<List<RubricCriterion>> suggestRubricCriteria({
    required String classId,
    required String teacherId,
    required String questionId,
    required String questionPrompt,
    required double maximumMarks,
    String? modelAnswer,
  }) async {
    if (nextSuggestionError != null) {
      throw nextSuggestionError!;
    }
    if (nextSuggestedCriteria != null) {
      return nextSuggestedCriteria!;
    }
    final double total = maximumMarks > 0 ? maximumMarks : 10.0;
    final double first = ((total * 0.4) * 2).round() / 2;
    final double second = ((total * 0.4) * 2).round() / 2;
    final double third = ((total - first - second) * 100).round() / 100;
    return <RubricCriterion>[
      RubricCriterion(
        criterionId: 'criterion_001',
        title: 'Core Concept Accuracy',
        description: 'Accurately explains the main technical concepts.',
        maxMarks: first > 0 ? first : 0.5,
        order: 0,
      ),
      RubricCriterion(
        criterionId: 'criterion_002',
        title: 'Comparison & Analysis',
        description: 'Highlights key contrasts, relationships, or tradeoffs.',
        maxMarks: second > 0 ? second : 0.5,
        order: 1,
      ),
      if (third > 0.001)
        RubricCriterion(
          criterionId: 'criterion_003',
          title: 'Examples & Clarity',
          description: 'Includes a relevant example with clear organization.',
          maxMarks: third,
          order: 2,
        ),
    ];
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
  Stream<List<AiGradingJob>> watchSessionAiGradingJobs({
    required String sessionId,
    required String teacherId,
  }) async* {
    List<AiGradingJob> read() => _aiJobs.values
        .where(
          (AiGradingJob j) =>
              j.sessionId == sessionId && j.teacherId == teacherId,
        )
        .toList(growable: false);
    yield read();
    await for (final _ in _updates.stream) {
      yield read();
    }
  }

  @override
  Stream<List<AiGradingJob>> watchSubmissionAiGradingJobs({
    required String submissionId,
    required String studentId,
  }) async* {
    List<AiGradingJob> read() => _aiJobs.values
        .where(
          (AiGradingJob j) =>
              j.submissionId == submissionId && j.studentId == studentId,
        )
        .toList(growable: false);
    yield read();
    await for (final _ in _updates.stream) {
      yield read();
    }
  }

  @override
  Stream<AiEssayEvaluation?> watchEvaluationForQuestion({
    required String submissionId,
    required String questionId,
    required String userId,
    required bool isTeacher,
  }) async* {
    AiEssayEvaluation? read() {
      for (final AiEssayEvaluation e in _aiEvaluations.values) {
        if (e.submissionId == submissionId && e.questionId == questionId) {
          if (isTeacher && e.teacherId == userId) return e;
          if (!isTeacher && e.studentId == userId && e.isApproved) return e;
        }
      }
      return null;
    }

    yield read();
    await for (final _ in _updates.stream) {
      yield read();
    }
  }

  @override
  Future<QuizSubmission> approveAiEvaluation({
    required QuizSubmission submission,
    required List<QuizQuestion> questions,
    required AiEssayEvaluation evaluation,
    required Map<String, AiCriterionResult?> criterionOverrides,
    required String approvedBy,
    String? teacherFeedbackNote,
  }) async {
    final List<AiCriterionEvaluation> updatedCriteria =
        evaluation.applyOverrides(criterionOverrides);
    final double finalMarks =
        evaluation.computeFinalMarksWith(criterionOverrides);
    final String note = (teacherFeedbackNote ?? '').trim();
    final String combinedFeedback =
        note.isNotEmpty ? note : evaluation.generalFeedback;

    final AiEssayEvaluation approvedEval = evaluation.copyWith(
      evaluations: updatedCriteria,
      teacherApprovalStatus: AiGradingJobStatus.approved,
      approvedBy: approvedBy,
      approvedAt: DateTime.now(),
      finalMarks: finalMarks,
      teacherFeedbackNote: note.isNotEmpty ? note : null,
    );
    _aiEvaluations[approvedEval.evaluationId] = approvedEval;

    final AiGradingJob? existingJob = _aiJobs[approvedEval.evaluationId];
    if (existingJob != null) {
      _aiJobs[existingJob.jobId] = AiGradingJob(
        jobId: existingJob.jobId,
        submissionId: existingJob.submissionId,
        quizId: existingJob.quizId,
        sessionId: existingJob.sessionId,
        classId: existingJob.classId,
        teacherId: existingJob.teacherId,
        studentId: existingJob.studentId,
        questionId: existingJob.questionId,
        rubricId: existingJob.rubricId,
        rubricVersion: existingJob.rubricVersion,
        status: AiGradingJobStatus.approved,
        attempts: existingJob.attempts,
        maxAttempts: existingJob.maxAttempts,
        createdAt: existingJob.createdAt,
        updatedAt: DateTime.now(),
      );
    }

    final QuizSubmission updatedSub = buildRubricApprovedSubmission(
      submission: submission,
      questions: questions,
      questionId: evaluation.questionId,
      awardedMarks: finalMarks,
      criteriaFeedback: updatedCriteria,
      teacherFeedback: combinedFeedback,
      approvedBy: approvedBy,
    );
    seedSubmission(updatedSub);
    return updatedSub;
  }

  @override
  Future<void> rejectAiEvaluation({
    required AiEssayEvaluation evaluation,
    String? reason,
  }) async {
    final String note = (reason ?? '').trim();
    final AiEssayEvaluation rejected = evaluation.copyWith(
      teacherApprovalStatus: AiGradingJobStatus.rejected,
      teacherFeedbackNote: note.isNotEmpty ? note : null,
    );
    _aiEvaluations[rejected.evaluationId] = rejected;

    final AiGradingJob? existingJob = _aiJobs[rejected.evaluationId];
    if (existingJob != null &&
        existingJob.status != AiGradingJobStatus.approved) {
      _aiJobs[existingJob.jobId] = AiGradingJob(
        jobId: existingJob.jobId,
        submissionId: existingJob.submissionId,
        quizId: existingJob.quizId,
        sessionId: existingJob.sessionId,
        classId: existingJob.classId,
        teacherId: existingJob.teacherId,
        studentId: existingJob.studentId,
        questionId: existingJob.questionId,
        rubricId: existingJob.rubricId,
        rubricVersion: existingJob.rubricVersion,
        status: AiGradingJobStatus.rejected,
        attempts: existingJob.attempts,
        maxAttempts: existingJob.maxAttempts,
        errorMessage: note.isNotEmpty ? note : null,
        createdAt: existingJob.createdAt,
        updatedAt: DateTime.now(),
      );
    }
    _updates.add(null);
  }

  @override
  Future<void> requestEssayReevaluation({
    required QuizSubmission submission,
    required QuizQuestion question,
  }) async {
    if (question.rubricId == null || question.rubricId!.trim().isEmpty) {
      throw StateError(
        'Cannot request AI evaluation without an approved Essay Rubric.',
      );
    }
    final String jobId = '${submission.submissionId}_${question.questionId}';
    final AiEssayEvaluation? existingEval = _aiEvaluations[jobId];
    if (existingEval != null && existingEval.isApproved) {
      throw StateError(
        'Cannot overwrite an already teacher-approved evaluation.',
      );
    }
    reevaluationRequestsCount++;
    final AiGradingJob? prevJob = _aiJobs[jobId];
    _aiJobs[jobId] = AiGradingJob(
      jobId: jobId,
      submissionId: submission.submissionId,
      quizId: submission.quizId,
      sessionId: submission.sessionId,
      classId: submission.classId,
      teacherId: submission.teacherId,
      studentId: submission.studentId,
      questionId: question.questionId,
      rubricId: question.rubricId!,
      rubricVersion: question.rubricVersion ?? 1,
      status: AiGradingJobStatus.pending,
      attempts: prevJob?.attempts ?? 0,
      maxAttempts: prevJob?.maxAttempts ?? 3,
      createdAt: prevJob?.createdAt ?? DateTime.now(),
      updatedAt: DateTime.now(),
    );
    _updates.add(null);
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
