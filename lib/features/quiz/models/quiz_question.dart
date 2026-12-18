import 'essay_rubric.dart';

/// Supported dynamic question formats inside a ClassTrack quiz.
enum QuizQuestionType {
  mcq,
  trueFalse,
  shortAnswer,
  essay,
  fillInTheBlank,
  matching;

  String get storageValue => switch (this) {
    QuizQuestionType.mcq => 'mcq',
    QuizQuestionType.trueFalse => 'true_false',
    QuizQuestionType.shortAnswer => 'short_answer',
    QuizQuestionType.essay => 'essay',
    QuizQuestionType.fillInTheBlank => 'fill_in_the_blank',
    QuizQuestionType.matching => 'matching',
  };

  String get displayLabel => switch (this) {
    QuizQuestionType.mcq => 'MCQ',
    QuizQuestionType.trueFalse => 'True / False',
    QuizQuestionType.shortAnswer => 'Short Answer',
    QuizQuestionType.essay => 'Essay',
    QuizQuestionType.fillInTheBlank => 'Fill in Blanks',
    QuizQuestionType.matching => 'Matching',
  };

  static QuizQuestionType fromStorage(String? value) {
    return switch (value) {
      'true_false' => QuizQuestionType.trueFalse,
      'short_answer' => QuizQuestionType.shortAnswer,
      'essay' => QuizQuestionType.essay,
      'fill_in_the_blank' => QuizQuestionType.fillInTheBlank,
      'matching' => QuizQuestionType.matching,
      _ => QuizQuestionType.mcq,
    };
  }
}

/// Pair of prompt/term and match for [QuizQuestionType.matching] questions.
class QuizMatchingPair {
  final String leftItem;
  final String rightItem;

  const QuizMatchingPair({
    required this.leftItem,
    required this.rightItem,
  });

  QuizMatchingPair copyWith({String? leftItem, String? rightItem}) {
    return QuizMatchingPair(
      leftItem: leftItem ?? this.leftItem,
      rightItem: rightItem ?? this.rightItem,
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'leftItem': leftItem,
      'rightItem': rightItem,
    };
  }

  factory QuizMatchingPair.fromMap(Map<String, dynamic> map) {
    return QuizMatchingPair(
      leftItem: map['leftItem'] as String? ?? '',
      rightItem: map['rightItem'] as String? ?? '',
    );
  }
}

/// Firestore `quizzes/{quizId}/questions/{questionId}` document model.
class QuizQuestion {
  final String questionId;
  final int order;
  final String title;
  final String prompt;
  final QuizQuestionType type;
  final List<String> options;
  final bool allowMultipleAnswers;
  final List<int>? _correctOptionIndices;
  final int? _legacyCorrectOptionIndex;
  final List<String> acceptedAnswers;
  final bool caseSensitive;
  final String? sampleAnswer;
  final List<QuizMatchingPair> matchingPairs;
  final double points;
  final String? attachmentUrl;
  final String? explanation;
  final String? rubricId;
  final int? rubricVersion;
  final EssayRubric? rubric;

  const QuizQuestion({
    required this.questionId,
    required this.order,
    this.title = '',
    required this.prompt,
    this.type = QuizQuestionType.mcq,
    this.options = const <String>[],
    this.allowMultipleAnswers = false,
    List<int>? correctOptionIndices,
    int? correctOptionIndex,
    this.acceptedAnswers = const <String>[],
    this.caseSensitive = false,
    this.sampleAnswer,
    this.matchingPairs = const <QuizMatchingPair>[],
    this.points = 1.0,
    this.attachmentUrl,
    this.explanation,
    this.rubricId,
    this.rubricVersion,
    this.rubric,
  }) : _correctOptionIndices = correctOptionIndices,
       _legacyCorrectOptionIndex = correctOptionIndex;

  List<int> get correctOptionIndices {
    if (_correctOptionIndices != null) return _correctOptionIndices;
    if (_legacyCorrectOptionIndex != null) {
      return <int>[_legacyCorrectOptionIndex];
    }
    return const <int>[0];
  }

  /// Legacy single-choice getter for backward compatibility with existing consumers/tests.
  int get correctOptionIndex =>
      correctOptionIndices.isNotEmpty ? correctOptionIndices.first : 0;

  /// Effective display heading for review and teacher cards.
  String get displayHeading =>
      title.trim().isNotEmpty ? title.trim() : prompt.trim();

  /// Effective expected blank count derived from `___` placeholders or saved answers.
  int get blankCount {
    final int placeholderCount = RegExp(r'_{2,}').allMatches(prompt).length;
    if (placeholderCount > 0) return placeholderCount;
    return acceptedAnswers.length;
  }

  /// Human-readable correct answer description for review feedback.
  String describeCorrectAnswer() {
    switch (type) {
      case QuizQuestionType.mcq:
      case QuizQuestionType.trueFalse:
        final List<String> labels = <String>[];
        for (final int idx in correctOptionIndices) {
          if (idx >= 0 && idx < options.length) {
            labels.add(options[idx]);
          }
        }
        return labels.join(', ');
      case QuizQuestionType.shortAnswer:
        return acceptedAnswers.join(' / ');
      case QuizQuestionType.fillInTheBlank:
        return acceptedAnswers.join(' | ');
      case QuizQuestionType.matching:
        return matchingPairs
            .map((QuizMatchingPair p) => '${p.leftItem} → ${p.rightItem}')
            .join('; ');
      case QuizQuestionType.essay:
        return sampleAnswer?.trim().isNotEmpty == true
            ? sampleAnswer!.trim()
            : 'Instructor reviewed';
    }
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'questionId': questionId,
      'order': order,
      'title': title,
      'prompt': prompt,
      'type': type.storageValue,
      'options': options,
      'allowMultipleAnswers': allowMultipleAnswers,
      'correctOptionIndex': correctOptionIndex,
      'correctOptionIndices': correctOptionIndices,
      'acceptedAnswers': acceptedAnswers,
      'caseSensitive': caseSensitive,
      if (sampleAnswer != null && sampleAnswer!.trim().isNotEmpty)
        'sampleAnswer': sampleAnswer!.trim(),
      'matchingPairs': matchingPairs
          .map((QuizMatchingPair pair) => pair.toMap())
          .toList(growable: false),
      'points': points,
      if (attachmentUrl != null && attachmentUrl!.trim().isNotEmpty)
        'attachmentUrl': attachmentUrl!.trim(),
      if (explanation != null && explanation!.trim().isNotEmpty)
        'explanation': explanation!.trim(),
      if (rubricId != null && rubricId!.trim().isNotEmpty)
        'rubricId': rubricId!.trim(),
      if (rubricVersion != null && rubricVersion! > 0)
        'rubricVersion': rubricVersion,
    };
  }

  factory QuizQuestion.fromMap(
    Map<String, dynamic> map, {
    String? documentId,
  }) {
    final QuizQuestionType parsedType = QuizQuestionType.fromStorage(
      map['type'] as String?,
    );
    final List<dynamic> rawOptions =
        map['options'] as List<dynamic>? ?? const <dynamic>[];
    final List<String> parsedOptions = rawOptions
        .map((dynamic e) => e.toString())
        .toList();

    final List<dynamic>? rawCorrectIndices =
        map['correctOptionIndices'] as List<dynamic>?;
    final List<int> parsedCorrectIndices;
    if (rawCorrectIndices != null && rawCorrectIndices.isNotEmpty) {
      parsedCorrectIndices =
          rawCorrectIndices.map((dynamic e) => (e as num).toInt()).toList();
    } else if (map['correctOptionIndex'] != null) {
      parsedCorrectIndices = <int>[(map['correctOptionIndex'] as num).toInt()];
    } else {
      parsedCorrectIndices = const <int>[0];
    }

    final List<dynamic> rawAccepted =
        map['acceptedAnswers'] as List<dynamic>? ?? const <dynamic>[];
    final List<dynamic> rawPairs =
        map['matchingPairs'] as List<dynamic>? ?? const <dynamic>[];

    return QuizQuestion(
      questionId: documentId ?? map['questionId'] as String? ?? '',
      order: (map['order'] as num?)?.toInt() ?? 0,
      title: map['title'] as String? ?? '',
      prompt: map['prompt'] as String? ?? '',
      type: parsedType,
      options: parsedType == QuizQuestionType.trueFalse && parsedOptions.isEmpty
          ? const <String>['True', 'False']
          : parsedOptions,
      allowMultipleAnswers: map['allowMultipleAnswers'] as bool? ?? false,
      correctOptionIndices: parsedCorrectIndices,
      acceptedAnswers: rawAccepted.map((dynamic e) => e.toString()).toList(),
      caseSensitive: map['caseSensitive'] as bool? ?? false,
      sampleAnswer: map['sampleAnswer'] as String?,
      matchingPairs: rawPairs
          .map(
            (dynamic e) => QuizMatchingPair.fromMap(
              (e as Map<dynamic, dynamic>).cast<String, dynamic>(),
            ),
          )
          .toList(),
      points: (map['points'] as num?)?.toDouble() ?? 1.0,
      attachmentUrl: map['attachmentUrl'] as String?,
      explanation: map['explanation'] as String?,
      rubricId: map['rubricId'] as String?,
      rubricVersion: (map['rubricVersion'] as num?)?.toInt(),
    );
  }
}
