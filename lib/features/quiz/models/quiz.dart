import '../../../core/utils/firestore_helpers.dart';

/// Firestore `quizzes/{quizId}` document model (5-question quiz metadata).
class Quiz {
  final String quizId;
  final String sessionId;
  final String classId;
  final String teacherId;
  final String title;
  final int questionCount;
  final DateTime? createdAt;

  const Quiz({
    required this.quizId,
    required this.sessionId,
    required this.classId,
    required this.teacherId,
    required this.title,
    this.questionCount = 5,
    this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'quizId': quizId,
      'sessionId': sessionId,
      'classId': classId,
      'teacherId': teacherId,
      'title': title,
      'questionCount': questionCount,
      if (createdAt != null) 'createdAt': createdAt!.toIso8601String(),
    };
  }

  factory Quiz.fromMap(Map<String, dynamic> map, {String? documentId}) {
    return Quiz(
      quizId: documentId ?? map['quizId'] as String? ?? '',
      sessionId: map['sessionId'] as String? ?? '',
      classId: map['classId'] as String? ?? '',
      teacherId: map['teacherId'] as String? ?? '',
      title: map['title'] as String? ?? '',
      questionCount: (map['questionCount'] as num?)?.toInt() ?? 5,
      createdAt: parseFirestoreDateTime(map['createdAt']),
    );
  }
}
