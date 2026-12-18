import '../../../core/utils/firestore_helpers.dart';
import 'ai_essay_evaluation.dart';
import 'quiz_question.dart';

/// Structured per-question answer recorded by a student for any [QuizQuestionType].
class QuizQuestionAnswer {
  final String questionId;
  final QuizQuestionType type;
  final List<int> selectedOptionIndices;
  final String? textAnswer;
  final List<String> blankAnswers;
  final Map<String, String> matchingSelections;
  final bool? isCorrect;
  final bool requiresManualReview;
  final double earnedMarks;
  final double maxMarks;
  final List<AiCriterionEvaluation> approvedCriteriaFeedback;
  final String? teacherFeedback;
  final String? approvedBy;

  const QuizQuestionAnswer({
    required this.questionId,
    required this.type,
    this.selectedOptionIndices = const <int>[],
    this.textAnswer,
    this.blankAnswers = const <String>[],
    this.matchingSelections = const <String, String>{},
    this.isCorrect,
    this.requiresManualReview = false,
    this.earnedMarks = 0.0,
    this.maxMarks = 1.0,
    this.approvedCriteriaFeedback = const <AiCriterionEvaluation>[],
    this.teacherFeedback,
    this.approvedBy,
  });

  bool get isPartiallyCorrect =>
      !requiresManualReview && isCorrect == null && earnedMarks > 0.001;

  bool isAnsweredFor(QuizQuestion question) {
    switch (question.type) {
      case QuizQuestionType.mcq:
      case QuizQuestionType.trueFalse:
        return selectedOptionIndices.isNotEmpty;
      case QuizQuestionType.shortAnswer:
      case QuizQuestionType.essay:
        return (textAnswer ?? '').trim().isNotEmpty;
      case QuizQuestionType.fillInTheBlank:
        final int expected = question.blankCount > 0
            ? question.blankCount
            : question.acceptedAnswers.length;
        if (expected == 0) {
          return blankAnswers.any((String a) => a.trim().isNotEmpty);
        }
        return blankAnswers.length >= expected &&
            blankAnswers.take(expected).every((String a) => a.trim().isNotEmpty);
      case QuizQuestionType.matching:
        if (question.matchingPairs.isEmpty) return false;
        return question.matchingPairs.every(
          (QuizMatchingPair pair) =>
              (matchingSelections[pair.leftItem] ?? '').trim().isNotEmpty,
        );
    }
  }

  /// Human-readable student answer summary for [QuizResultScreen].
  String describeStudentAnswer(QuizQuestion question) {
    switch (question.type) {
      case QuizQuestionType.mcq:
      case QuizQuestionType.trueFalse:
        final List<String> labels = <String>[];
        for (final int idx in selectedOptionIndices) {
          if (idx >= 0 && idx < question.options.length) {
            labels.add(question.options[idx]);
          }
        }
        return labels.isEmpty ? 'No selection' : labels.join(', ');
      case QuizQuestionType.shortAnswer:
      case QuizQuestionType.essay:
        final String text = (textAnswer ?? '').trim();
        return text.isEmpty ? 'No answer provided' : text;
      case QuizQuestionType.fillInTheBlank:
        final List<String> filled = blankAnswers
            .map((String e) => e.trim())
            .where((String e) => e.isNotEmpty)
            .toList();
        return filled.isEmpty ? 'No answer provided' : filled.join(' | ');
      case QuizQuestionType.matching:
        if (matchingSelections.isEmpty) return 'No matches selected';
        return question.matchingPairs
            .map(
              (QuizMatchingPair p) =>
                  '${p.leftItem} → ${matchingSelections[p.leftItem] ?? '—'}',
            )
            .join('; ');
    }
  }

  QuizQuestionAnswer evaluateAgainst(QuizQuestion question) {
    switch (question.type) {
      case QuizQuestionType.mcq:
      case QuizQuestionType.trueFalse:
        final Set<int> expected = question.correctOptionIndices.toSet();
        final Set<int> chosen = selectedOptionIndices.toSet();
        final bool correct =
            expected.isNotEmpty &&
            chosen.length == expected.length &&
            chosen.containsAll(expected);
        return copyWith(
          isCorrect: correct,
          requiresManualReview: false,
          earnedMarks: correct ? question.points : 0.0,
          maxMarks: question.points,
        );

      case QuizQuestionType.shortAnswer:
        final String raw = (textAnswer ?? '').trim();
        final bool correct = question.acceptedAnswers.any((String accepted) {
          final String expected = accepted.trim();
          return question.caseSensitive
              ? raw == expected
              : raw.toLowerCase() == expected.toLowerCase();
        });
        return copyWith(
          isCorrect: correct,
          requiresManualReview: false,
          earnedMarks: correct ? question.points : 0.0,
          maxMarks: question.points,
        );

      case QuizQuestionType.fillInTheBlank:
        final List<String> expectedList = question.acceptedAnswers;
        bool correct =
            expectedList.isNotEmpty &&
            blankAnswers.length >= expectedList.length;
        if (correct) {
          for (int i = 0; i < expectedList.length; i++) {
            final String studentWord = blankAnswers[i].trim();
            final String expectedWord = expectedList[i].trim();
            final bool matches = question.caseSensitive
                ? studentWord == expectedWord
                : studentWord.toLowerCase() == expectedWord.toLowerCase();
            if (!matches) {
              correct = false;
              break;
            }
          }
        }
        return copyWith(
          isCorrect: correct,
          requiresManualReview: false,
          earnedMarks: correct ? question.points : 0.0,
          maxMarks: question.points,
        );

      case QuizQuestionType.matching:
        final bool correct =
            question.matchingPairs.isNotEmpty &&
            question.matchingPairs.every(
              (QuizMatchingPair pair) =>
                  (matchingSelections[pair.leftItem] ?? '').trim() ==
                  pair.rightItem.trim(),
            );
        return copyWith(
          isCorrect: correct,
          requiresManualReview: false,
          earnedMarks: correct ? question.points : 0.0,
          maxMarks: question.points,
        );

      case QuizQuestionType.essay:
        return copyWith(
          isCorrect: null,
          requiresManualReview: true,
          earnedMarks: 0.0,
          maxMarks: question.points,
        );
    }
  }

  QuizQuestionAnswer copyWith({
    List<int>? selectedOptionIndices,
    String? textAnswer,
    List<String>? blankAnswers,
    Map<String, String>? matchingSelections,
    Object? isCorrect = _sentinel,
    bool? requiresManualReview,
    double? earnedMarks,
    double? maxMarks,
    List<AiCriterionEvaluation>? approvedCriteriaFeedback,
    Object? teacherFeedback = _sentinel,
    Object? approvedBy = _sentinel,
  }) {
    return QuizQuestionAnswer(
      questionId: questionId,
      type: type,
      selectedOptionIndices:
          selectedOptionIndices ?? List<int>.from(this.selectedOptionIndices),
      textAnswer: textAnswer ?? this.textAnswer,
      blankAnswers: blankAnswers ?? List<String>.from(this.blankAnswers),
      matchingSelections:
          matchingSelections ?? Map<String, String>.from(this.matchingSelections),
      isCorrect: identical(isCorrect, _sentinel)
          ? this.isCorrect
          : isCorrect as bool?,
      requiresManualReview: requiresManualReview ?? this.requiresManualReview,
      earnedMarks: earnedMarks ?? this.earnedMarks,
      maxMarks: maxMarks ?? this.maxMarks,
      approvedCriteriaFeedback:
          approvedCriteriaFeedback ?? this.approvedCriteriaFeedback,
      teacherFeedback: identical(teacherFeedback, _sentinel)
          ? this.teacherFeedback
          : teacherFeedback as String?,
      approvedBy: identical(approvedBy, _sentinel)
          ? this.approvedBy
          : approvedBy as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'questionId': questionId,
      'type': type.storageValue,
      'selectedOptionIndices': selectedOptionIndices,
      if (textAnswer != null) 'textAnswer': textAnswer,
      'blankAnswers': blankAnswers,
      'matchingSelections': matchingSelections,
      if (isCorrect != null) 'isCorrect': isCorrect,
      'requiresManualReview': requiresManualReview,
      'earnedMarks': earnedMarks,
      'maxMarks': maxMarks,
      if (approvedCriteriaFeedback.isNotEmpty)
        'approvedCriteriaFeedback': approvedCriteriaFeedback
            .map((AiCriterionEvaluation c) => c.toMap())
            .toList(growable: false),
      if (teacherFeedback != null && teacherFeedback!.trim().isNotEmpty)
        'teacherFeedback': teacherFeedback!.trim(),
      if (approvedBy != null && approvedBy!.trim().isNotEmpty)
        'approvedBy': approvedBy!.trim(),
    };
  }

  factory QuizQuestionAnswer.fromMap(Map<String, dynamic> map) {
    final List<dynamic> rawSelected =
        map['selectedOptionIndices'] as List<dynamic>? ?? const <dynamic>[];
    final List<dynamic> rawBlanks =
        map['blankAnswers'] as List<dynamic>? ?? const <dynamic>[];
    final Map<dynamic, dynamic> rawMatching =
        map['matchingSelections'] as Map<dynamic, dynamic>? ??
        const <dynamic, dynamic>{};
    final List<dynamic> rawApprovedCriteria =
        map['approvedCriteriaFeedback'] as List<dynamic>? ?? const <dynamic>[];

    return QuizQuestionAnswer(
      questionId: map['questionId'] as String? ?? '',
      type: QuizQuestionType.fromStorage(map['type'] as String?),
      selectedOptionIndices: rawSelected
          .map((dynamic e) => (e as num).toInt())
          .toList(),
      textAnswer: map['textAnswer'] as String?,
      blankAnswers: rawBlanks.map((dynamic e) => e.toString()).toList(),
      matchingSelections: rawMatching.map(
        (dynamic k, dynamic v) => MapEntry<String, String>(
          k.toString(),
          v.toString(),
        ),
      ),
      isCorrect: map['isCorrect'] as bool?,
      requiresManualReview: map['requiresManualReview'] as bool? ?? false,
      earnedMarks: (map['earnedMarks'] as num?)?.toDouble() ?? 0.0,
      maxMarks: (map['maxMarks'] as num?)?.toDouble() ?? 1.0,
      approvedCriteriaFeedback: rawApprovedCriteria
          .map(
            (dynamic e) => AiCriterionEvaluation.fromMap(
              (e as Map<dynamic, dynamic>).cast<String, dynamic>(),
            ),
          )
          .toList(growable: false),
      teacherFeedback: map['teacherFeedback'] as String?,
      approvedBy: map['approvedBy'] as String?,
    );
  }
}

const Object _sentinel = Object();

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
  final List<QuizQuestionAnswer> questionAnswers;
  final int score;
  final int totalQuestions;
  final double earnedMarks;
  final double totalMarks;
  final double autoGradedMaxMarks;
  final bool hasPendingManualReview;
  final double passingScorePercent;
  final bool passed;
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
    this.answers = const <int>[],
    this.questionAnswers = const <QuizQuestionAnswer>[],
    required this.score,
    required this.totalQuestions,
    double? earnedMarks,
    double? totalMarks,
    double? autoGradedMaxMarks,
    this.hasPendingManualReview = false,
    this.passingScorePercent = 60.0,
    bool? passed,
    required this.submittedAt,
  }) : earnedMarks = earnedMarks ?? score * 1.0,
       totalMarks = totalMarks ?? totalQuestions * 1.0,
       autoGradedMaxMarks =
           autoGradedMaxMarks ?? totalMarks ?? totalQuestions * 1.0,
       passed =
           passed ??
           ((totalMarks ?? totalQuestions * 1.0) <= 0
               ? true
               : (((earnedMarks ?? score * 1.0) /
                             (totalMarks ?? totalQuestions * 1.0)) *
                         100.0) >=
                     passingScorePercent);

  double get percentage =>
      totalMarks <= 0 ? 0.0 : (earnedMarks / totalMarks) * 100.0;

  QuizQuestionAnswer? answerForQuestion(String questionId, {int? fallbackIndex}) {
    for (final QuizQuestionAnswer qa in questionAnswers) {
      if (qa.questionId == questionId) return qa;
    }
    if (fallbackIndex != null &&
        fallbackIndex >= 0 &&
        fallbackIndex < answers.length) {
      return QuizQuestionAnswer(
        questionId: questionId,
        type: QuizQuestionType.mcq,
        selectedOptionIndices: <int>[answers[fallbackIndex]],
      );
    }
    return null;
  }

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
      'questionAnswers': questionAnswers
          .map((QuizQuestionAnswer qa) => qa.toMap())
          .toList(growable: false),
      'score': score,
      'totalQuestions': totalQuestions,
      'earnedMarks': earnedMarks,
      'totalMarks': totalMarks,
      'autoGradedMaxMarks': autoGradedMaxMarks,
      'hasPendingManualReview': hasPendingManualReview,
      'passingScorePercent': passingScorePercent,
      'passed': passed,
      'submittedAt': submittedAt.toIso8601String(),
    };
  }

  factory QuizSubmission.fromMap(
    Map<String, dynamic> map, {
    String? documentId,
  }) {
    final List<dynamic> rawAnswers =
        map['answers'] as List<dynamic>? ?? const <dynamic>[];
    final List<int> parsedAnswers = rawAnswers
        .map((dynamic e) => (e as num).toInt())
        .toList();

    final List<dynamic> rawQuestionAnswers =
        map['questionAnswers'] as List<dynamic>? ?? const <dynamic>[];
    final List<QuizQuestionAnswer> parsedQuestionAnswers;
    if (rawQuestionAnswers.isNotEmpty) {
      parsedQuestionAnswers = rawQuestionAnswers
          .map(
            (dynamic e) => QuizQuestionAnswer.fromMap(
              (e as Map<dynamic, dynamic>).cast<String, dynamic>(),
            ),
          )
          .toList();
    } else {
      parsedQuestionAnswers = List<QuizQuestionAnswer>.generate(
        parsedAnswers.length,
        (int i) => QuizQuestionAnswer(
          questionId: 'q_$i',
          type: QuizQuestionType.mcq,
          selectedOptionIndices: <int>[parsedAnswers[i]],
        ),
      );
    }

    final int score = (map['score'] as num?)?.toInt() ?? 0;
    final int totalQuestions =
        (map['totalQuestions'] as num?)?.toInt() ??
        (parsedQuestionAnswers.isNotEmpty ? parsedQuestionAnswers.length : 5);
    final double earnedMarks =
        (map['earnedMarks'] as num?)?.toDouble() ?? score.toDouble();
    final double totalMarks =
        (map['totalMarks'] as num?)?.toDouble() ?? totalQuestions.toDouble();
    final double autoGradedMax =
        (map['autoGradedMaxMarks'] as num?)?.toDouble() ?? totalMarks;
    final double passingPercent =
        (map['passingScorePercent'] as num?)?.toDouble() ?? 60.0;

    return QuizSubmission(
      submissionId: documentId ?? map['submissionId'] as String? ?? '',
      quizId: map['quizId'] as String? ?? '',
      sessionId: map['sessionId'] as String? ?? '',
      classId: map['classId'] as String? ?? '',
      teacherId: map['teacherId'] as String? ?? '',
      studentId: map['studentId'] as String? ?? '',
      studentName: map['studentName'] as String? ?? '',
      studentAcademicId: map['studentAcademicId'] as String? ?? '',
      answers: parsedAnswers,
      questionAnswers: parsedQuestionAnswers,
      score: score,
      totalQuestions: totalQuestions,
      earnedMarks: earnedMarks,
      totalMarks: totalMarks,
      autoGradedMaxMarks: autoGradedMax,
      hasPendingManualReview: map['hasPendingManualReview'] as bool? ?? false,
      passingScorePercent: passingPercent,
      passed: map['passed'] as bool?,
      submittedAt:
          parseFirestoreDateTime(map['submittedAt']) ?? DateTime.now(),
    );
  }
}
