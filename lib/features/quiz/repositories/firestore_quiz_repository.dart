import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/utils/firestore_helpers.dart';
import '../../authentication/models/auth_user.dart';
import '../models/quiz.dart';
import '../models/quiz_question.dart';
import '../models/quiz_submission.dart';
import 'quiz_repository.dart';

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
    if (questions.length != 5) {
      throw ArgumentError('ClassTrack quizzes require exactly 5 questions.');
    }

    final DocumentReference<Map<String, dynamic>> quizRef =
        quiz.quizId.isNotEmpty ? _quizzes.doc(quiz.quizId) : _quizzes.doc();

    final WriteBatch batch = _firestore.batch();
    batch.set(quizRef, <String, dynamic>{
      'quizId': quizRef.id,
      'sessionId': quiz.sessionId,
      'classId': quiz.classId,
      'teacherId': quiz.teacherId,
      'title': quiz.title,
      'questionCount': 5,
      'createdAt': FieldValue.serverTimestamp(),
    });

    for (int i = 0; i < questions.length; i++) {
      final QuizQuestion q = questions[i];
      final String qId = q.questionId.isNotEmpty ? q.questionId : 'q_$i';
      batch.set(
        quizRef.collection(FirestoreCollections.questions).doc(qId),
        <String, dynamic>{
          'questionId': qId,
          'order': i,
          'prompt': q.prompt,
          'options': q.options,
          'correctOptionIndex': q.correctOptionIndex,
        },
      );
    }

    await batch.commit();

    return Quiz(
      quizId: quizRef.id,
      sessionId: quiz.sessionId,
      classId: quiz.classId,
      teacherId: quiz.teacherId,
      title: quiz.title,
      questionCount: 5,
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
    required List<int> selectedAnswers,
  }) async {
    if (questions.length != 5 || selectedAnswers.length != 5) {
      throw ArgumentError('Exactly 5 answers are required.');
    }

    int score = 0;
    for (int i = 0; i < 5; i++) {
      if (selectedAnswers[i] == questions[i].correctOptionIndex) {
        score++;
      }
    }

    final String submissionId = '${quiz.sessionId}_${student.uid}';
    await _submissions.doc(submissionId).set(<String, dynamic>{
      'submissionId': submissionId,
      'quizId': quiz.quizId,
      'sessionId': quiz.sessionId,
      'classId': quiz.classId,
      'teacherId': quiz.teacherId,
      'studentId': student.uid,
      'studentName': student.fullName,
      'studentAcademicId': student.academicId,
      'answers': selectedAnswers,
      'score': score,
      'totalQuestions': 5,
      'submittedAt': FieldValue.serverTimestamp(),
    });

    return QuizSubmission(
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
}
