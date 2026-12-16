/// Firestore `quizzes/{quizId}/questions/{questionId}` document model.
class QuizQuestion {
  final String questionId;
  final int order;
  final String prompt;
  final List<String> options;
  final int correctOptionIndex;

  const QuizQuestion({
    required this.questionId,
    required this.order,
    required this.prompt,
    required this.options,
    required this.correctOptionIndex,
  });

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'questionId': questionId,
      'order': order,
      'prompt': prompt,
      'options': options,
      'correctOptionIndex': correctOptionIndex,
    };
  }

  factory QuizQuestion.fromMap(
    Map<String, dynamic> map, {
    String? documentId,
  }) {
    final List<dynamic> rawOptions =
        map['options'] as List<dynamic>? ?? const <dynamic>[];
    return QuizQuestion(
      questionId: documentId ?? map['questionId'] as String? ?? '',
      order: (map['order'] as num?)?.toInt() ?? 0,
      prompt: map['prompt'] as String? ?? '',
      options: rawOptions.map((dynamic e) => e.toString()).toList(),
      correctOptionIndex: (map['correctOptionIndex'] as num?)?.toInt() ?? 0,
    );
  }
}
