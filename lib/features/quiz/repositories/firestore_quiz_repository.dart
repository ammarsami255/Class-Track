import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/utils/firestore_helpers.dart';
import '../../authentication/models/auth_user.dart';
import '../models/ai_essay_evaluation.dart';
import '../models/essay_rubric.dart';
import '../models/quiz.dart';
import '../models/quiz_question.dart';
import '../models/quiz_submission.dart';
import 'quiz_repository.dart';

/// Pure evaluation helper computing dynamic marks, auto-graded counts, and review flags.
QuizSubmission buildEvaluatedSubmission({
  required String submissionId,
  required Quiz quiz,
  required List<QuizQuestion> questions,
  required AuthUser student,
  List<int>? selectedAnswers,
  List<QuizQuestionAnswer>? questionAnswers,
  DateTime? submittedAt,
}) {
  if (questions.isEmpty) {
    throw ArgumentError('Quiz has no questions to grade.');
  }

  final Map<String, QuizQuestionAnswer> providedByQuestionId =
      <String, QuizQuestionAnswer>{};
  if (questionAnswers != null) {
    for (final QuizQuestionAnswer qa in questionAnswers) {
      providedByQuestionId[qa.questionId] = qa;
    }
  } else if (selectedAnswers != null) {
    if (selectedAnswers.length != questions.length) {
      throw ArgumentError(
        'Expected ${questions.length} answers, received ${selectedAnswers.length}.',
      );
    }
    for (int i = 0; i < questions.length; i++) {
      final QuizQuestion q = questions[i];
      providedByQuestionId[q.questionId] = QuizQuestionAnswer(
        questionId: q.questionId,
        type: q.type,
        selectedOptionIndices: <int>[selectedAnswers[i]],
      );
    }
  } else {
    throw ArgumentError('Either questionAnswers or selectedAnswers is required.');
  }

  final List<QuizQuestionAnswer> gradedAnswers = <QuizQuestionAnswer>[];
  final List<int> legacyIntAnswers = <int>[];
  double earnedMarks = 0.0;
  double totalMarks = 0.0;
  double autoGradedMaxMarks = 0.0;
  int autoCorrectCount = 0;
  bool hasPendingManualReview = false;

  for (int i = 0; i < questions.length; i++) {
    final QuizQuestion question = questions[i];
    totalMarks += question.points;

    final QuizQuestionAnswer raw =
        providedByQuestionId[question.questionId] ??
        QuizQuestionAnswer(
          questionId: question.questionId,
          type: question.type,
        );
    final QuizQuestionAnswer evaluated = raw.evaluateAgainst(question);
    gradedAnswers.add(evaluated);

    if (evaluated.requiresManualReview) {
      hasPendingManualReview = true;
    } else {
      autoGradedMaxMarks += question.points;
      earnedMarks += evaluated.earnedMarks;
      if (evaluated.isCorrect == true) {
        autoCorrectCount++;
      }
    }

    legacyIntAnswers.add(
      evaluated.selectedOptionIndices.isNotEmpty
          ? evaluated.selectedOptionIndices.first
          : -1,
    );
  }

  final double passingPercent = quiz.passingScorePercent;
  final bool passed = totalMarks <= 0
      ? true
      : ((earnedMarks / totalMarks) * 100.0) >= passingPercent;

  return QuizSubmission(
    submissionId: submissionId,
    quizId: quiz.quizId,
    sessionId: quiz.sessionId,
    classId: quiz.classId,
    teacherId: quiz.teacherId,
    studentId: student.uid,
    studentName: student.fullName,
    studentAcademicId: student.academicId,
    answers: legacyIntAnswers,
    questionAnswers: gradedAnswers,
    score: autoCorrectCount,
    totalQuestions: questions.length,
    earnedMarks: earnedMarks,
    totalMarks: totalMarks,
    autoGradedMaxMarks: autoGradedMaxMarks,
    hasPendingManualReview: hasPendingManualReview,
    passingScorePercent: passingPercent,
    passed: passed,
    submittedAt: submittedAt ?? DateTime.now(),
  );
}

/// Re-evaluates a [QuizSubmission] after an instructor marks a specific
/// question as right (`isCorrect == true`) or false (`isCorrect == false`).
QuizSubmission buildManuallyGradedSubmission({
  required QuizSubmission submission,
  required List<QuizQuestion> questions,
  required String questionId,
  required bool isCorrect,
}) {
  final Map<String, QuizQuestion> questionsById = <String, QuizQuestion>{
    for (final QuizQuestion q in questions) q.questionId: q,
  };

  final List<QuizQuestionAnswer> sourceAnswers;
  if (questions.isNotEmpty) {
    sourceAnswers = List<QuizQuestionAnswer>.generate(questions.length, (int i) {
      final QuizQuestion q = questions[i];
      final QuizQuestionAnswer? existing = submission.answerForQuestion(
        q.questionId,
        fallbackIndex: i,
      );
      if (existing != null) {
        if (existing.isCorrect == null && !existing.requiresManualReview) {
          return existing.evaluateAgainst(q);
        }
        return existing.maxMarks > 0
            ? existing
            : existing.copyWith(maxMarks: q.points);
      }
      return QuizQuestionAnswer(
        questionId: q.questionId,
        type: q.type,
        requiresManualReview: q.type == QuizQuestionType.essay,
        maxMarks: q.points,
      );
    });
  } else {
    sourceAnswers = List<QuizQuestionAnswer>.from(submission.questionAnswers);
  }

  final List<QuizQuestionAnswer> updatedAnswers = <QuizQuestionAnswer>[];
  bool matched = false;
  for (final QuizQuestionAnswer answer in sourceAnswers) {
    final QuizQuestion? matchingQuestion = questionsById[answer.questionId];
    final double maxMarks = answer.maxMarks > 0
        ? answer.maxMarks
        : (matchingQuestion?.points ?? 1.0);
    if (answer.questionId == questionId) {
      matched = true;
      updatedAnswers.add(
        answer.copyWith(
          isCorrect: isCorrect,
          requiresManualReview: false,
          earnedMarks: isCorrect ? maxMarks : 0.0,
          maxMarks: maxMarks,
        ),
      );
    } else {
      updatedAnswers.add(answer);
    }
  }

  if (!matched) {
    throw ArgumentError('Question $questionId not found in submission.');
  }

  int updatedScore = 0;
  double updatedEarnedMarks = 0.0;
  double computedTotalMarks = 0.0;
  double updatedAutoGradedMaxMarks = 0.0;
  bool updatedPendingManualReview = false;

  for (final QuizQuestionAnswer qa in updatedAnswers) {
    final double itemMax = qa.maxMarks > 0 ? qa.maxMarks : 1.0;
    computedTotalMarks += itemMax;
    if (qa.requiresManualReview) {
      updatedPendingManualReview = true;
    } else {
      updatedAutoGradedMaxMarks += itemMax;
      updatedEarnedMarks += qa.earnedMarks;
      if (qa.isCorrect == true) {
        updatedScore++;
      }
    }
  }

  final double resolvedTotalMarks = submission.totalMarks > 0
      ? submission.totalMarks
      : computedTotalMarks;
  final double clampedEarnedMarks = updatedEarnedMarks
      .clamp(0.0, resolvedTotalMarks)
      .toDouble();
  final double clampedAutoGradedMax = updatedAutoGradedMaxMarks
      .clamp(0.0, resolvedTotalMarks)
      .toDouble();
  final int resolvedTotalQuestions = submission.totalQuestions > 0
      ? submission.totalQuestions
      : updatedAnswers.length;
  final int clampedScore = updatedScore.clamp(0, resolvedTotalQuestions);
  final bool updatedPassed = resolvedTotalMarks <= 0
      ? true
      : ((clampedEarnedMarks / resolvedTotalMarks) * 100.0) >=
            submission.passingScorePercent;

  return QuizSubmission(
    submissionId: submission.submissionId,
    quizId: submission.quizId,
    sessionId: submission.sessionId,
    classId: submission.classId,
    teacherId: submission.teacherId,
    studentId: submission.studentId,
    studentName: submission.studentName,
    studentAcademicId: submission.studentAcademicId,
    answers: submission.answers,
    questionAnswers: updatedAnswers,
    score: clampedScore,
    totalQuestions: resolvedTotalQuestions,
    earnedMarks: clampedEarnedMarks,
    totalMarks: resolvedTotalMarks,
    autoGradedMaxMarks: clampedAutoGradedMax,
    hasPendingManualReview: updatedPendingManualReview,
    passingScorePercent: submission.passingScorePercent,
    passed: updatedPassed,
    submittedAt: submission.submittedAt,
  );
}

/// Re-evaluates a [QuizSubmission] after an instructor explicitly approves an
/// AI-proposed (and optionally criterion-overridden) Essay evaluation.
QuizSubmission buildRubricApprovedSubmission({
  required QuizSubmission submission,
  required List<QuizQuestion> questions,
  required String questionId,
  required double awardedMarks,
  required List<AiCriterionEvaluation> criteriaFeedback,
  String? teacherFeedback,
  String? approvedBy,
}) {
  final Map<String, QuizQuestion> questionsById = <String, QuizQuestion>{
    for (final QuizQuestion q in questions) q.questionId: q,
  };

  final List<QuizQuestionAnswer> sourceAnswers = questions.isNotEmpty
      ? List<QuizQuestionAnswer>.generate(questions.length, (int i) {
          final QuizQuestion q = questions[i];
          final QuizQuestionAnswer? existing = submission.answerForQuestion(
            q.questionId,
            fallbackIndex: i,
          );
          if (existing != null) {
            return existing.maxMarks > 0
                ? existing
                : existing.copyWith(maxMarks: q.points);
          }
          return QuizQuestionAnswer(
            questionId: q.questionId,
            type: q.type,
            requiresManualReview: q.type == QuizQuestionType.essay,
            maxMarks: q.points,
          );
        })
      : List<QuizQuestionAnswer>.from(submission.questionAnswers);

  final List<QuizQuestionAnswer> updatedAnswers = <QuizQuestionAnswer>[];
  bool matched = false;
  for (final QuizQuestionAnswer answer in sourceAnswers) {
    final QuizQuestion? matchingQuestion = questionsById[answer.questionId];
    final double maxMarks = answer.maxMarks > 0
        ? answer.maxMarks
        : (matchingQuestion?.points ?? 1.0);
    if (answer.questionId == questionId) {
      matched = true;
      final double clamped = awardedMarks.clamp(0.0, maxMarks).toDouble();
      final bool? exactStatus = clamped >= maxMarks - 0.001
          ? true
          : (clamped <= 0.001 ? false : null);
      updatedAnswers.add(
        answer.copyWith(
          isCorrect: exactStatus,
          requiresManualReview: false,
          earnedMarks: clamped,
          maxMarks: maxMarks,
          approvedCriteriaFeedback: criteriaFeedback,
          teacherFeedback: teacherFeedback,
          approvedBy: approvedBy,
        ),
      );
    } else {
      updatedAnswers.add(answer);
    }
  }

  if (!matched) {
    throw ArgumentError('Question $questionId not found in submission.');
  }

  int updatedScore = 0;
  double updatedEarnedMarks = 0.0;
  double computedTotalMarks = 0.0;
  double updatedAutoGradedMaxMarks = 0.0;
  bool updatedPendingManualReview = false;

  for (final QuizQuestionAnswer qa in updatedAnswers) {
    final double itemMax = qa.maxMarks > 0 ? qa.maxMarks : 1.0;
    computedTotalMarks += itemMax;
    if (qa.requiresManualReview) {
      updatedPendingManualReview = true;
    } else {
      updatedAutoGradedMaxMarks += itemMax;
      updatedEarnedMarks += qa.earnedMarks;
      if (qa.isCorrect == true) {
        updatedScore++;
      }
    }
  }

  final double resolvedTotalMarks = submission.totalMarks > 0
      ? submission.totalMarks
      : computedTotalMarks;
  final double clampedEarnedMarks = updatedEarnedMarks
      .clamp(0.0, resolvedTotalMarks)
      .toDouble();
  final double clampedAutoGradedMax = updatedAutoGradedMaxMarks
      .clamp(0.0, resolvedTotalMarks)
      .toDouble();
  final int resolvedTotalQuestions = submission.totalQuestions > 0
      ? submission.totalQuestions
      : updatedAnswers.length;
  final int clampedScore = updatedScore.clamp(0, resolvedTotalQuestions);
  final bool updatedPassed = resolvedTotalMarks <= 0
      ? true
      : ((clampedEarnedMarks / resolvedTotalMarks) * 100.0) >=
            submission.passingScorePercent;

  return QuizSubmission(
    submissionId: submission.submissionId,
    quizId: submission.quizId,
    sessionId: submission.sessionId,
    classId: submission.classId,
    teacherId: submission.teacherId,
    studentId: submission.studentId,
    studentName: submission.studentName,
    studentAcademicId: submission.studentAcademicId,
    answers: submission.answers,
    questionAnswers: updatedAnswers,
    score: clampedScore,
    totalQuestions: resolvedTotalQuestions,
    earnedMarks: clampedEarnedMarks,
    totalMarks: resolvedTotalMarks,
    autoGradedMaxMarks: clampedAutoGradedMax,
    hasPendingManualReview: updatedPendingManualReview,
    passingScorePercent: submission.passingScorePercent,
    passed: updatedPassed,
    submittedAt: submission.submittedAt,
  );
}

/// Cloud Firestore implementation of [QuizRepository].
class FirestoreQuizRepository implements QuizRepository {
  final FirebaseFirestore _firestore;

  FirestoreQuizRepository(this._firestore);

  CollectionReference<Map<String, dynamic>> get _quizzes =>
      _firestore.collection(FirestoreCollections.quizzes);

  CollectionReference<Map<String, dynamic>> get _submissions =>
      _firestore.collection(FirestoreCollections.quizSubmissions);

  CollectionReference<Map<String, dynamic>> get _rubrics =>
      _firestore.collection(FirestoreCollections.essayRubrics);

  CollectionReference<Map<String, dynamic>> get _rubricSuggestions =>
      _firestore.collection(FirestoreCollections.rubricSuggestionRequests);

  CollectionReference<Map<String, dynamic>> get _aiJobs =>
      _firestore.collection(FirestoreCollections.aiGradingJobs);

  CollectionReference<Map<String, dynamic>> get _aiEvaluations =>
      _firestore.collection(FirestoreCollections.aiEvaluations);

  @override
  Future<Quiz> createQuizWithQuestions({
    required Quiz quiz,
    required List<QuizQuestion> questions,
  }) async {
    if (questions.isEmpty) {
      throw ArgumentError('ClassTrack quizzes require at least 1 question.');
    }

    final bool isUpdatingExisting = quiz.quizId.isNotEmpty;
    final DocumentReference<Map<String, dynamic>> quizRef =
        isUpdatingExisting ? _quizzes.doc(quiz.quizId) : _quizzes.doc();

    final Set<String> nextIds = <String>{};
    for (int i = 0; i < questions.length; i++) {
      final QuizQuestion q = questions[i];
      nextIds.add(q.questionId.isNotEmpty ? q.questionId : 'q_$i');
    }

    final List<DocumentReference<Map<String, dynamic>>> staleQuestionRefs =
        <DocumentReference<Map<String, dynamic>>>[];
    if (isUpdatingExisting) {
      final QuerySnapshot<Map<String, dynamic>> existingQuestions =
          await quizRef.collection(FirestoreCollections.questions).get();
      for (final QueryDocumentSnapshot<Map<String, dynamic>> doc
          in existingQuestions.docs) {
        if (!nextIds.contains(doc.id)) {
          staleQuestionRefs.add(doc.reference);
        }
      }
    }

    final double totalMarks = questions.fold<double>(
      0.0,
      (double sum, QuizQuestion q) => sum + q.points,
    );

    final WriteBatch batch = _firestore.batch();
    batch.set(quizRef, <String, dynamic>{
      'quizId': quizRef.id,
      'sessionId': quiz.sessionId,
      'classId': quiz.classId,
      'teacherId': quiz.teacherId,
      'title': quiz.title,
      'description': quiz.description,
      'questionCount': questions.length,
      'totalMarks': totalMarks,
      'timeLimitSeconds': quiz.timeLimitSeconds,
      'passingScorePercent': quiz.passingScorePercent,
      'randomizeQuestions': quiz.randomizeQuestions,
      'randomizeOptions': quiz.randomizeOptions,
      'createdAt': FieldValue.serverTimestamp(),
    });

    for (final DocumentReference<Map<String, dynamic>> staleRef
        in staleQuestionRefs) {
      batch.delete(staleRef);
    }

    final List<QuizQuestion> persistedQuestions = <QuizQuestion>[];
    for (int i = 0; i < questions.length; i++) {
      final QuizQuestion q = questions[i];
      final String qId = q.questionId.isNotEmpty ? q.questionId : 'q_$i';
      String? resolvedRubricId = q.rubricId;
      int? resolvedRubricVersion = q.rubricVersion;
      EssayRubric? resolvedRubric = q.rubric;

      if (q.type == QuizQuestionType.essay && q.rubric != null) {
        final int version = q.rubric!.version >= 1 ? q.rubric!.version : 1;
        resolvedRubricId = EssayRubric.buildVersionedId(
          quizId: quizRef.id,
          questionId: qId,
          version: version,
        );
        resolvedRubricVersion = version;

        final DocumentReference<Map<String, dynamic>> rubricRef =
            _rubrics.doc(resolvedRubricId);
        final bool rubricAlreadyExists = isUpdatingExisting
            ? (await rubricRef.get()).exists
            : false;
        if (!rubricAlreadyExists) {
          resolvedRubric = q.rubric!.copyWith(
            rubricId: resolvedRubricId,
            quizId: quizRef.id,
            questionId: qId,
            classId: quiz.classId,
            teacherId: quiz.teacherId,
            version: version,
            status: RubricStatus.approved,
            approvedBy: q.rubric!.approvedBy.isNotEmpty
                ? q.rubric!.approvedBy
                : quiz.teacherId,
          );
          final Map<String, dynamic> rubricPayload = resolvedRubric.toMap()
            ..['approvedAt'] = FieldValue.serverTimestamp()
            ..['createdAt'] = FieldValue.serverTimestamp();
          batch.set(rubricRef, rubricPayload);

          // Archive immediately preceding version when creating a new version.
          if (isUpdatingExisting && version > 1) {
            final String prevId = EssayRubric.buildVersionedId(
              quizId: quizRef.id,
              questionId: qId,
              version: version - 1,
            );
            final DocumentSnapshot<Map<String, dynamic>> prevSnap =
                await _rubrics.doc(prevId).get();
            if (prevSnap.exists) {
              batch.update(_rubrics.doc(prevId), <String, dynamic>{
                'status': RubricStatus.archived.storageValue,
              });
            }
          }
        }
      }

      final QuizQuestion ordered = QuizQuestion(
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
      );
      persistedQuestions.add(ordered);
      batch.set(
        quizRef.collection(FirestoreCollections.questions).doc(qId),
        ordered.toMap(),
      );
    }

    await batch.commit();

    return Quiz(
      quizId: quizRef.id,
      sessionId: quiz.sessionId,
      classId: quiz.classId,
      teacherId: quiz.teacherId,
      title: quiz.title,
      description: quiz.description,
      questionCount: persistedQuestions.length,
      totalMarks: totalMarks,
      timeLimitSeconds: quiz.timeLimitSeconds,
      passingScorePercent: quiz.passingScorePercent,
      randomizeQuestions: quiz.randomizeQuestions,
      randomizeOptions: quiz.randomizeOptions,
      createdAt: DateTime.now(),
    );
  }

  @override
  Future<Quiz?> getQuiz(String quizId) async {
    final DocumentSnapshot<Map<String, dynamic>> doc =
        await _quizzes.doc(quizId).get();
    if (!doc.exists || doc.data() == null) return null;
    return Quiz.fromMap(doc.data()!, documentId: doc.id);
  }

  @override
  Future<List<QuizQuestion>> fetchQuizQuestions(String quizId) async {
    final QuerySnapshot<Map<String, dynamic>> snapshot = await _quizzes
        .doc(quizId)
        .collection(FirestoreCollections.questions)
        .orderBy('order')
        .get();

    return snapshot.docs
        .map(
          (QueryDocumentSnapshot<Map<String, dynamic>> doc) =>
              QuizQuestion.fromMap(doc.data(), documentId: doc.id),
        )
        .toList(growable: false);
  }

  @override
  Future<EssayRubric?> getEssayRubric(String rubricId) async {
    if (rubricId.trim().isEmpty) return null;
    final DocumentSnapshot<Map<String, dynamic>> doc =
        await _rubrics.doc(rubricId).get();
    if (!doc.exists || doc.data() == null) return null;
    return EssayRubric.fromMap(doc.data()!, documentId: doc.id);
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
    final DocumentReference<Map<String, dynamic>> reqRef =
        _rubricSuggestions.doc();
    await reqRef.set(<String, dynamic>{
      'requestId': reqRef.id,
      'classId': classId,
      'teacherId': teacherId,
      'questionId': questionId,
      'questionPrompt': questionPrompt.trim(),
      if (modelAnswer != null && modelAnswer.trim().isNotEmpty)
        'modelAnswer': modelAnswer.trim(),
      'maximumMarks': maximumMarks,
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    final Completer<List<RubricCriterion>> completer =
        Completer<List<RubricCriterion>>();
    late final StreamSubscription<DocumentSnapshot<Map<String, dynamic>>> sub;

    sub = reqRef.snapshots().listen(
      (DocumentSnapshot<Map<String, dynamic>> snapshot) {
        final Map<String, dynamic>? data = snapshot.data();
        if (data == null) return;
        final String status = data['status'] as String? ?? 'pending';
        if (status == 'completed') {
          final List<dynamic> raw =
              data['suggestedCriteria'] as List<dynamic>? ?? const <dynamic>[];
          final List<RubricCriterion> parsed = List<RubricCriterion>.generate(
            raw.length,
            (int i) => RubricCriterion.fromMap(
              (raw[i] as Map<dynamic, dynamic>).cast<String, dynamic>(),
              fallbackOrder: i,
            ),
          );
          if (!completer.isCompleted) {
            completer.complete(parsed);
          }
        } else if (status == 'failed') {
          final String err =
              data['errorMessage'] as String? ??
              'Unable to generate rubric suggestions.';
          if (!completer.isCompleted) {
            completer.completeError(StateError(err));
          }
        }
      },
      onError: (Object error) {
        if (!completer.isCompleted) {
          completer.completeError(error);
        }
      },
    );

    try {
      return await completer.future.timeout(
        const Duration(seconds: 25),
        onTimeout: () => throw TimeoutException(
          'AI rubric suggestion timed out. Start the local Node.js AI grading worker (backend/ai-grading) and retry.',
        ),
      );
    } finally {
      await sub.cancel();
    }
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
    final QuizSubmission submission = buildEvaluatedSubmission(
      submissionId: submissionId,
      quiz: quiz,
      questions: questions,
      student: student,
      selectedAnswers: selectedAnswers,
      questionAnswers: questionAnswers,
    );

    final Map<String, dynamic> payload = submission.toMap()
      ..['submittedAt'] = FieldValue.serverTimestamp();

    await _submissions.doc(submissionId).set(payload);

    return submission;
  }

  @override
  Future<QuizSubmission?> getStudentSubmission({
    required String sessionId,
    required String studentId,
  }) async {
    final String submissionId = '${sessionId}_$studentId';
    final DocumentSnapshot<Map<String, dynamic>> doc =
        await _submissions.doc(submissionId).get();
    if (!doc.exists || doc.data() == null) return null;
    return QuizSubmission.fromMap(doc.data()!, documentId: doc.id);
  }

  @override
  Stream<List<QuizSubmission>> watchSessionQuizSubmissions({
    required String sessionId,
    required String teacherId,
  }) {
    return _submissions
        .where('sessionId', isEqualTo: sessionId)
        .where('teacherId', isEqualTo: teacherId)
        .orderBy('submittedAt', descending: true)
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> snapshot) {
          return snapshot.docs
              .map(
                (QueryDocumentSnapshot<Map<String, dynamic>> doc) =>
                    QuizSubmission.fromMap(doc.data(), documentId: doc.id),
              )
              .toList(growable: false);
        });
  }

  @override
  Future<List<QuizSubmission>> fetchSessionQuizSubmissions({
    required String sessionId,
    required String teacherId,
  }) async {
    final QuerySnapshot<Map<String, dynamic>> snapshot = await _submissions
        .where('sessionId', isEqualTo: sessionId)
        .where('teacherId', isEqualTo: teacherId)
        .orderBy('submittedAt', descending: true)
        .get();
    return snapshot.docs
        .map(
          (QueryDocumentSnapshot<Map<String, dynamic>> doc) =>
              QuizSubmission.fromMap(doc.data(), documentId: doc.id),
        )
        .toList(growable: false);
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

    await _submissions.doc(updated.submissionId).update(<String, dynamic>{
      'questionAnswers': updated.questionAnswers
          .map((QuizQuestionAnswer qa) => qa.toMap())
          .toList(growable: false),
      'score': updated.score,
      'earnedMarks': updated.earnedMarks,
      'autoGradedMaxMarks': updated.autoGradedMaxMarks,
      'hasPendingManualReview': updated.hasPendingManualReview,
      'passed': updated.passed,
    });

    return updated;
  }

  @override
  Stream<List<AiGradingJob>> watchSessionAiGradingJobs({
    required String sessionId,
    required String teacherId,
  }) {
    return _aiJobs
        .where('sessionId', isEqualTo: sessionId)
        .where('teacherId', isEqualTo: teacherId)
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> snapshot) {
          return snapshot.docs
              .map(
                (QueryDocumentSnapshot<Map<String, dynamic>> doc) =>
                    AiGradingJob.fromMap(doc.data(), documentId: doc.id),
              )
              .toList(growable: false);
        });
  }

  @override
  Stream<List<AiGradingJob>> watchSubmissionAiGradingJobs({
    required String submissionId,
    required String studentId,
  }) {
    return _aiJobs
        .where('submissionId', isEqualTo: submissionId)
        .where('studentId', isEqualTo: studentId)
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> snapshot) {
          return snapshot.docs
              .map(
                (QueryDocumentSnapshot<Map<String, dynamic>> doc) =>
                    AiGradingJob.fromMap(doc.data(), documentId: doc.id),
              )
              .toList(growable: false);
        });
  }

  @override
  Stream<AiEssayEvaluation?> watchEvaluationForQuestion({
    required String submissionId,
    required String questionId,
    required String userId,
    required bool isTeacher,
  }) {
    Query<Map<String, dynamic>> query = _aiEvaluations
        .where('submissionId', isEqualTo: submissionId)
        .where('questionId', isEqualTo: questionId);
    if (isTeacher) {
      query = query.where('teacherId', isEqualTo: userId);
    } else {
      query = query
          .where('studentId', isEqualTo: userId)
          .where('teacherApprovalStatus', isEqualTo: 'approved');
    }

    return query.snapshots().map((QuerySnapshot<Map<String, dynamic>> snap) {
      if (snap.docs.isEmpty) return null;
      final QueryDocumentSnapshot<Map<String, dynamic>> doc = snap.docs.first;
      return AiEssayEvaluation.fromMap(doc.data(), documentId: doc.id);
    });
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

    final String trimmedNote = teacherFeedbackNote?.trim() ?? '';
    final String combinedFeedback = trimmedNote.isNotEmpty
        ? trimmedNote
        : evaluation.generalFeedback;

    final QuizSubmission updatedSubmission = buildRubricApprovedSubmission(
      submission: submission,
      questions: questions,
      questionId: evaluation.questionId,
      awardedMarks: finalMarks,
      criteriaFeedback: updatedCriteria,
      teacherFeedback: combinedFeedback,
      approvedBy: approvedBy,
    );

    final WriteBatch batch = _firestore.batch();
    batch.update(_aiEvaluations.doc(evaluation.evaluationId), <String, dynamic>{
      'evaluations': updatedCriteria
          .map((AiCriterionEvaluation c) => c.toMap())
          .toList(growable: false),
      'teacherApprovalStatus': AiGradingJobStatus.approved.storageValue,
      'approvedBy': approvedBy,
      'approvedAt': FieldValue.serverTimestamp(),
      'finalMarks': finalMarks,
      if (trimmedNote.isNotEmpty) 'teacherFeedbackNote': trimmedNote,
    });

    final DocumentReference<Map<String, dynamic>> jobRef =
        _aiJobs.doc(evaluation.evaluationId);
    final DocumentSnapshot<Map<String, dynamic>> jobSnap = await jobRef.get();
    if (jobSnap.exists &&
        jobSnap.data()?['status'] != AiGradingJobStatus.approved.storageValue) {
      batch.update(jobRef, <String, dynamic>{
        'status': AiGradingJobStatus.approved.storageValue,
        'errorMessage': null,
        'errorCode': null,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }

    batch.update(_submissions.doc(updatedSubmission.submissionId), <String, dynamic>{
      'questionAnswers': updatedSubmission.questionAnswers
          .map((QuizQuestionAnswer qa) => qa.toMap())
          .toList(growable: false),
      'score': updatedSubmission.score,
      'earnedMarks': updatedSubmission.earnedMarks,
      'autoGradedMaxMarks': updatedSubmission.autoGradedMaxMarks,
      'hasPendingManualReview': updatedSubmission.hasPendingManualReview,
      'passed': updatedSubmission.passed,
    });

    await batch.commit();
    return updatedSubmission;
  }

  @override
  Future<void> rejectAiEvaluation({
    required AiEssayEvaluation evaluation,
    String? reason,
  }) async {
    final String note = (reason ?? '').trim();
    final WriteBatch batch = _firestore.batch();
    batch.update(_aiEvaluations.doc(evaluation.evaluationId), <String, dynamic>{
      'teacherApprovalStatus': AiGradingJobStatus.rejected.storageValue,
      if (note.isNotEmpty) 'teacherFeedbackNote': note,
    });

    final DocumentReference<Map<String, dynamic>> jobRef =
        _aiJobs.doc(evaluation.evaluationId);
    final DocumentSnapshot<Map<String, dynamic>> jobSnap = await jobRef.get();
    if (jobSnap.exists &&
        jobSnap.data()?['status'] != AiGradingJobStatus.approved.storageValue) {
      batch.update(jobRef, <String, dynamic>{
        'status': AiGradingJobStatus.rejected.storageValue,
        if (note.isNotEmpty) 'errorMessage': note,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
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
    final DocumentReference<Map<String, dynamic>> evalRef =
        _aiEvaluations.doc(jobId);
    final DocumentSnapshot<Map<String, dynamic>> evalSnap = await evalRef.get();
    if (evalSnap.exists &&
        evalSnap.data()?['teacherApprovalStatus'] ==
            AiGradingJobStatus.approved.storageValue) {
      throw StateError(
        'Cannot overwrite an already teacher-approved evaluation.',
      );
    }

    final DocumentReference<Map<String, dynamic>> jobRef = _aiJobs.doc(jobId);
    final DocumentSnapshot<Map<String, dynamic>> jobSnap = await jobRef.get();
    if (jobSnap.exists) {
      await jobRef.update(<String, dynamic>{
        'status': AiGradingJobStatus.pending.storageValue,
        'errorMessage': null,
        'errorCode': null,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } else {
      await jobRef.set(<String, dynamic>{
        'jobId': jobId,
        'submissionId': submission.submissionId,
        'quizId': submission.quizId,
        'sessionId': submission.sessionId,
        'classId': submission.classId,
        'teacherId': submission.teacherId,
        'studentId': submission.studentId,
        'questionId': question.questionId,
        'rubricId': question.rubricId,
        'rubricVersion': question.rubricVersion ?? 1,
        'status': AiGradingJobStatus.pending.storageValue,
        'attempts': 0,
        'maxAttempts': 3,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
  }

  @override
  Future<List<QuizSubmission>> fetchStudentClassSubmissions({
    required String classId,
    required String studentId,
  }) async {
    final QuerySnapshot<Map<String, dynamic>> snapshot = await _submissions
        .where('classId', isEqualTo: classId)
        .where('studentId', isEqualTo: studentId)
        .orderBy('submittedAt', descending: true)
        .get();
    return snapshot.docs
        .map(
          (QueryDocumentSnapshot<Map<String, dynamic>> doc) =>
              QuizSubmission.fromMap(doc.data(), documentId: doc.id),
        )
        .toList(growable: false);
  }
}
