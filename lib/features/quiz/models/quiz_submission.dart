import '../../../core/utils/firestore_helpers.dart';

/// Firestore `quiz_submissions/{sessionId}_{studentId}` document model.
class QuizSubmission {
  final String submissionId;
  final String quizId;
  final String sessionId;
  final String classId;
  final String teacherId;
  final String studentId;
  final String studentName;
  final String studentAcademicId;
  final List<int> answers;
  final int score;
  final int totalQuestions;
  final DateTime submittedAt;

  const QuizSubmission({
    required this.submissionId,
    required this.quizId,
    required this.sessionId,
    required this.classId,
    required this.teacherId,
    required this.studentId,
    required this.studentName,
    required this.studentAcademicId,
    required this.answers,
    required this.score,
    this.totalQuestions = 5,
    required this.submittedAt,
  });

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'submissionId': submissionId,
      'quizId': quizId,
      'sessionId': sessionId,
      'classId': classId,
      'teacherId': teacherId,
      'studentId': studentId,
      'studentName': studentName,
      'studentAcademicId': studentAcademicId,
      'answers': answers,
      'score': score,
      'totalQuestions': totalQuestions,
      'submittedAt': submittedAt.toIso8601String(),
    };
  }

  factory QuizSubmission.fromMap(
    Map<String, dynamic> map, {
    String? documentId,
  }) {
    final List<dynamic> rawAnswers =
        map['answers'] as List<dynamic>? ?? const <dynamic>[];
    return QuizSubmission(
      submissionId: documentId ?? map['submissionId'] as String? ?? '',
      quizId: map['quizId'] as String? ?? '',
      sessionId: map['sessionId'] as String? ?? '',
      classId: map['classId'] as String? ?? '',
      teacherId: map['teacherId'] as String? ?? '',
      studentId: map['studentId'] as String? ?? '',
      studentName: map['studentName'] as String? ?? '',
      studentAcademicId: map['studentAcademicId'] as String? ?? '',
      answers: rawAnswers.map((dynamic e) => (e as num).toInt()).toList(),
      score: (map['score'] as num?)?.toInt() ?? 0,
      totalQuestions: (map['totalQuestions'] as num?)?.toInt() ?? 5,
      submittedAt:
          parseFirestoreDateTime(map['submittedAt']) ?? DateTime.now(),
    );
  }
}
