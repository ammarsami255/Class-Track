import '../../../core/utils/firestore_helpers.dart';

/// Formats numeric quiz marks cleanly (`5.0` -> `'5'`, `2.5` -> `'2.5'`).
String formatQuizMarks(double value) {
  if ((value - value.roundToDouble()).abs() < 0.0001) {
    return value.round().toString();
  }
  return value.toStringAsFixed(1);
}

/// Firestore `quizzes/{quizId}` document model supporting dynamic questions and settings.
class Quiz {
  final String quizId;
  final String sessionId;
  final String classId;
  final String teacherId;
  final String title;
  final String description;
  final int questionCount;
  final double totalMarks;
  final int timeLimitSeconds;
  final double passingScorePercent;
  final bool randomizeQuestions;
  final bool randomizeOptions;
  final DateTime? createdAt;

  const Quiz({
    required this.quizId,
    required this.sessionId,
    required this.classId,
    required this.teacherId,
    required this.title,
    this.description = '',
    required this.questionCount,
    double? totalMarks,
    this.timeLimitSeconds = 120,
    this.passingScorePercent = 60.0,
    this.randomizeQuestions = false,
    this.randomizeOptions = false,
    this.createdAt,
  }) : totalMarks = totalMarks ?? questionCount * 1.0;

  String get formattedDuration {
    final int safeSeconds = timeLimitSeconds < 0 ? 0 : timeLimitSeconds;
    final int minutes = safeSeconds ~/ 60;
    final int seconds = safeSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  double get passingMarks => totalMarks * (passingScorePercent / 100.0);

  Quiz copyWith({
    String? quizId,
    String? sessionId,
    String? classId,
    String? teacherId,
    String? title,
    String? description,
    int? questionCount,
    double? totalMarks,
    int? timeLimitSeconds,
    double? passingScorePercent,
    bool? randomizeQuestions,
    bool? randomizeOptions,
    DateTime? createdAt,
  }) {
    return Quiz(
      quizId: quizId ?? this.quizId,
      sessionId: sessionId ?? this.sessionId,
      classId: classId ?? this.classId,
      teacherId: teacherId ?? this.teacherId,
      title: title ?? this.title,
      description: description ?? this.description,
      questionCount: questionCount ?? this.questionCount,
      totalMarks: totalMarks ?? this.totalMarks,
      timeLimitSeconds: timeLimitSeconds ?? this.timeLimitSeconds,
      passingScorePercent: passingScorePercent ?? this.passingScorePercent,
      randomizeQuestions: randomizeQuestions ?? this.randomizeQuestions,
      randomizeOptions: randomizeOptions ?? this.randomizeOptions,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'quizId': quizId,
      'sessionId': sessionId,
      'classId': classId,
      'teacherId': teacherId,
      'title': title,
      'description': description,
      'questionCount': questionCount,
      'totalMarks': totalMarks,
      'timeLimitSeconds': timeLimitSeconds,
      'passingScorePercent': passingScorePercent,
      'randomizeQuestions': randomizeQuestions,
      'randomizeOptions': randomizeOptions,
      if (createdAt != null) 'createdAt': createdAt!.toIso8601String(),
    };
  }

  factory Quiz.fromMap(Map<String, dynamic> map, {String? documentId}) {
    final int count = (map['questionCount'] as num?)?.toInt() ?? 5;
    final double resolvedTotalMarks =
        (map['totalMarks'] as num?)?.toDouble() ?? count.toDouble();
    return Quiz(
      quizId: documentId ?? map['quizId'] as String? ?? '',
      sessionId: map['sessionId'] as String? ?? '',
      classId: map['classId'] as String? ?? '',
      teacherId: map['teacherId'] as String? ?? '',
      title: map['title'] as String? ?? '',
      description: map['description'] as String? ?? '',
      questionCount: count,
      totalMarks: resolvedTotalMarks,
      timeLimitSeconds: (map['timeLimitSeconds'] as num?)?.toInt() ?? 120,
      passingScorePercent:
          (map['passingScorePercent'] as num?)?.toDouble() ?? 60.0,
      randomizeQuestions: map['randomizeQuestions'] as bool? ?? false,
      randomizeOptions: map['randomizeOptions'] as bool? ?? false,
      createdAt: parseFirestoreDateTime(map['createdAt']),
    );
  }
}
