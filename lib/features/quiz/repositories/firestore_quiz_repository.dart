import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/utils/firestore_helpers.dart';
import '../../authentication/models/auth_user.dart';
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

/// Cloud Firestore implementation of [QuizRepository].
class FirestoreQuizRepository implements QuizRepository {
  final FirebaseFirestore _firestore;

  FirestoreQuizRepository(this._firestore);

  CollectionReference<Map<String, dynamic>> get _quizzes =>
      _firestore.collection(FirestoreCollections.quizzes);

  CollectionReference<Map<String, dynamic>> get _submissions =>
      _firestore.collection(FirestoreCollections.quizSubmissions);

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
