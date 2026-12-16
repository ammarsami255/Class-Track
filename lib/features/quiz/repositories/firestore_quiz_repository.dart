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
