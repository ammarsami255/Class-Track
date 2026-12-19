import '../../quiz/models/quiz_draft.dart';
import '../../quiz/models/quiz_question.dart';

/// Strict configuration bounds and defaults for isolated AI quiz question generation.
abstract final class QuestionGenerationConstraints {
  static const int minQuestions = 1;
  static const int maxQuestions = 20;
  static const int defaultQuestions = 5;
  static const int maxTitleChars = 300;
  static const int maxContextChars = 3000;
  static const Duration requestTimeout = Duration(seconds: 45);

  /// Supported question formats reused from the ClassTrack Quiz Editor.
  static const List<QuizQuestionType> supportedTypes = <QuizQuestionType>[
    QuizQuestionType.mcq,
    QuizQuestionType.trueFalse,
    QuizQuestionType.shortAnswer,
    QuizQuestionType.essay,
  ];
}

enum QuestionGenerationFailureType {
  emptyLectureTitle,
  invalidQuestionCount,
  unsupportedTypeSelected,
  network,
  timeout,
  rateLimited,
  serviceUnavailable,
  malformedResponse,
  countMismatch,
  invalidQuestionData,
  duplicateQuestions,
  unauthenticated,
  permissionDenied,
  unknown,
}

class QuestionGenerationException implements Exception {
  final QuestionGenerationFailureType type;
  final String message;

  const QuestionGenerationException({
    required this.type,
    required this.message,
  });

  factory QuestionGenerationException.fromBackendCode(
    String? code,
    String? rawMessage,
  ) {
    final String normalizedCode = (code ?? '').trim().toUpperCase();
    final String fallback = (rawMessage ?? '').trim().isNotEmpty
        ? rawMessage!.trim()
        : 'Unable to generate questions right now. Please try again.';

    return switch (normalizedCode) {
      'EMPTY_LECTURE_TITLE' => QuestionGenerationException(
          type: QuestionGenerationFailureType.emptyLectureTitle,
          message: fallback,
        ),
      'INVALID_QUESTION_COUNT' => QuestionGenerationException(
          type: QuestionGenerationFailureType.invalidQuestionCount,
          message: fallback,
        ),
      'UNSUPPORTED_QUESTION_TYPE' => QuestionGenerationException(
          type: QuestionGenerationFailureType.unsupportedTypeSelected,
          message: fallback,
        ),
      'TIMEOUT' || 'ETIMEDOUT' => QuestionGenerationException(
          type: QuestionGenerationFailureType.timeout,
          message:
              'AI question generation timed out. Check connection and try again.',
        ),
      'RATE_LIMITED' => QuestionGenerationException(
          type: QuestionGenerationFailureType.rateLimited,
          message:
              'AI rate limit reached. Wait a moment before generating again.',
        ),
      'SERVICE_UNAVAILABLE' || 'PROVIDER_UNAVAILABLE' =>
        QuestionGenerationException(
          type: QuestionGenerationFailureType.serviceUnavailable,
          message:
              'AI generation service is temporarily unavailable. Please retry.',
        ),
      'NETWORK_ERROR' => QuestionGenerationException(
          type: QuestionGenerationFailureType.network,
          message:
              'Network error while contacting the AI generation service.',
        ),
      'COUNT_MISMATCH' => QuestionGenerationException(
          type: QuestionGenerationFailureType.countMismatch,
          message: fallback,
        ),
      'MALFORMED_RESPONSE' || 'SCHEMA_VALIDATION_FAILED' =>
        QuestionGenerationException(
          type: QuestionGenerationFailureType.malformedResponse,
          message:
              'AI returned an unexpected format. No questions were added — please retry.',
        ),
      'DUPLICATE_QUESTION' => QuestionGenerationException(
          type: QuestionGenerationFailureType.duplicateQuestions,
          message: fallback,
        ),
      'INVALID_PROMPT' ||
      'INVALID_MCQ_OPTIONS' ||
      'DUPLICATE_MCQ_OPTIONS' ||
      'INVALID_CORRECT_ANSWER' ||
      'MISSING_SHORT_ANSWER' =>
        QuestionGenerationException(
          type: QuestionGenerationFailureType.invalidQuestionData,
          message: fallback,
        ),
      _ => QuestionGenerationException(
          type: QuestionGenerationFailureType.unknown,
          message: fallback,
        ),
    };
  }

  @override
  String toString() => message;
}

/// Request parameters validated locally before contacting the backend worker.
class QuizGenerationRequestParams {
  final String classId;
  final String lectureTitle;
  final String lectureContext;
  final int questionCount;
  final List<QuizQuestionType> allowedTypes;
  final List<String> avoidPrompts;

  const QuizGenerationRequestParams({
    required this.classId,
    required this.lectureTitle,
    this.lectureContext = '',
    required this.questionCount,
    this.allowedTypes = QuestionGenerationConstraints.supportedTypes,
    this.avoidPrompts = const <String>[],
  });

  String? validate({int maxAllowedCount = QuestionGenerationConstraints.maxQuestions}) {
    final String trimmedTitle = lectureTitle.trim();
    if (trimmedTitle.length < 2) {
      return 'Please enter a lecture title (at least 2 characters).';
    }
    if (trimmedTitle.length > QuestionGenerationConstraints.maxTitleChars) {
      return 'Lecture title must be ${QuestionGenerationConstraints.maxTitleChars} characters or fewer.';
    }
    if (questionCount < QuestionGenerationConstraints.minQuestions ||
        questionCount > maxAllowedCount) {
      return 'Question count must be between ${QuestionGenerationConstraints.minQuestions} and $maxAllowedCount.';
    }
    if (allowedTypes.isEmpty) {
      return 'Select at least one supported question format.';
    }
    for (final QuizQuestionType type in allowedTypes) {
      if (!QuestionGenerationConstraints.supportedTypes.contains(type)) {
        return 'Unsupported question type "${type.displayLabel}".';
      }
    }
    return null;
  }
}

/// Mutable draft generated by AI for teacher review and editing BEFORE quiz approval.
class GeneratedQuestionDraft {
  final String draftId;
  final QuizQuestionType type;
  final String title;
  final String prompt;
  final List<String> options;
  final int correctOptionIndex;
  final List<String> acceptedAnswers;
  final String sampleAnswer;
  final double points;
  final String explanation;

  const GeneratedQuestionDraft({
    required this.draftId,
    required this.type,
    this.title = '',
    required this.prompt,
    this.options = const <String>[],
    this.correctOptionIndex = 0,
    this.acceptedAnswers = const <String>[],
    this.sampleAnswer = '',
    this.points = 1.0,
    this.explanation = '',
  });

  GeneratedQuestionDraft copyWith({
    String? draftId,
    QuizQuestionType? type,
    String? title,
    String? prompt,
    List<String>? options,
    int? correctOptionIndex,
    List<String>? acceptedAnswers,
    String? sampleAnswer,
    double? points,
    String? explanation,
  }) {
    return GeneratedQuestionDraft(
      draftId: draftId ?? this.draftId,
      type: type ?? this.type,
      title: title ?? this.title,
      prompt: prompt ?? this.prompt,
      options: options ?? List<String>.from(this.options),
      correctOptionIndex: correctOptionIndex ?? this.correctOptionIndex,
      acceptedAnswers:
          acceptedAnswers ?? List<String>.from(this.acceptedAnswers),
      sampleAnswer: sampleAnswer ?? this.sampleAnswer,
      points: points ?? this.points,
      explanation: explanation ?? this.explanation,
    );
  }

  /// Switches question format cleanly during teacher review without mutating unrelated fields.
  GeneratedQuestionDraft withType(QuizQuestionType nextType) {
    if (nextType == type) return this;
    return switch (nextType) {
      QuizQuestionType.mcq => copyWith(
          type: QuizQuestionType.mcq,
          options: options.length >= 2 && type == QuizQuestionType.mcq
              ? List<String>.from(options)
              : <String>['Option A', 'Option B', 'Option C', 'Option D'],
          correctOptionIndex: 0,
          acceptedAnswers: const <String>[],
          sampleAnswer: '',
        ),
      QuizQuestionType.trueFalse => copyWith(
          type: QuizQuestionType.trueFalse,
          options: const <String>['True', 'False'],
          correctOptionIndex: correctOptionIndex == 1 ? 1 : 0,
          acceptedAnswers: const <String>[],
          sampleAnswer: '',
        ),
      QuizQuestionType.shortAnswer => copyWith(
          type: QuizQuestionType.shortAnswer,
          options: const <String>[],
          correctOptionIndex: 0,
          acceptedAnswers: acceptedAnswers.isNotEmpty
              ? List<String>.from(acceptedAnswers)
              : <String>[''],
          sampleAnswer: '',
        ),
      QuizQuestionType.essay => copyWith(
          type: QuizQuestionType.essay,
          options: const <String>[],
          correctOptionIndex: 0,
          acceptedAnswers: const <String>[],
          sampleAnswer: sampleAnswer,
        ),
      QuizQuestionType.fillInTheBlank || QuizQuestionType.matching => this,
    };
  }

  /// Validates teacher edits on a reviewed draft before merging into Quiz Editor.
  String? validateDraft(int questionNumber) {
    if (prompt.trim().length < 5) {
      return 'Generated Q$questionNumber needs a clearer question prompt (at least 5 characters).';
    }
    if (!points.isFinite || points < 0.5 || points > 20.0) {
      return 'Generated Q$questionNumber marks must be between 0.5 and 20.';
    }
    switch (type) {
      case QuizQuestionType.mcq:
        if (options.length < 2 || options.length > 10) {
          return 'Generated MCQ Q$questionNumber requires between 2 and 10 options.';
        }
        final Set<String> seen = <String>{};
        for (int i = 0; i < options.length; i++) {
          final String trimmed = options[i].trim();
          if (trimmed.isEmpty) {
            return 'Generated MCQ Q$questionNumber option ${i + 1} cannot be empty.';
          }
          if (!seen.add(trimmed.toLowerCase())) {
            return 'Generated MCQ Q$questionNumber contains duplicate options.';
          }
        }
        if (correctOptionIndex < 0 || correctOptionIndex >= options.length) {
          return 'Generated MCQ Q$questionNumber needs a valid correct answer selection.';
        }
        return null;
      case QuizQuestionType.trueFalse:
        if (correctOptionIndex != 0 && correctOptionIndex != 1) {
          return 'Generated True/False Q$questionNumber needs True or False selected.';
        }
        return null;
      case QuizQuestionType.shortAnswer:
        final bool hasNonEmpty = acceptedAnswers.any(
          (String a) => a.trim().isNotEmpty,
        );
        if (!hasNonEmpty) {
          return 'Generated Short Answer Q$questionNumber needs at least one accepted answer.';
        }
        return null;
      case QuizQuestionType.essay:
        return null;
      case QuizQuestionType.fillInTheBlank:
      case QuizQuestionType.matching:
        return 'Unsupported draft question format.';
    }
  }

  /// Converts ONLY after explicit teacher approval into the existing Quiz Editor draft model.
  QuizDraftQuestion toQuizDraftQuestion({required String questionId}) {
    final List<String> cleanedMcq = options
        .map((String o) => o.trim())
        .where((String o) => o.isNotEmpty)
        .toList(growable: false);
    final List<String> cleanedAccepted = acceptedAnswers
        .map((String a) => a.trim())
        .where((String a) => a.isNotEmpty)
        .toList(growable: false);

    return switch (type) {
      QuizQuestionType.mcq => QuizDraftQuestion(
          questionId: questionId,
          title: title.trim(),
          prompt: prompt.trim(),
          type: QuizQuestionType.mcq,
          options: cleanedMcq,
          allowMultipleAnswers: false,
          correctOptionIndices: <int>[
            correctOptionIndex.clamp(0, cleanedMcq.length - 1),
          ],
          points: points,
          explanation: explanation.trim(),
        ),
      QuizQuestionType.trueFalse => QuizDraftQuestion(
          questionId: questionId,
          title: title.trim(),
          prompt: prompt.trim(),
          type: QuizQuestionType.trueFalse,
          options: const <String>['True', 'False'],
          allowMultipleAnswers: false,
          correctOptionIndices: <int>[correctOptionIndex == 1 ? 1 : 0],
          points: points,
          explanation: explanation.trim(),
        ),
      QuizQuestionType.shortAnswer => QuizDraftQuestion(
          questionId: questionId,
          title: title.trim(),
          prompt: prompt.trim(),
          type: QuizQuestionType.shortAnswer,
          acceptedAnswers: cleanedAccepted,
          caseSensitive: false,
          points: points,
          explanation: explanation.trim(),
        ),
      QuizQuestionType.essay => QuizDraftQuestion(
          questionId: questionId,
          title: title.trim(),
          prompt: prompt.trim(),
          type: QuizQuestionType.essay,
          sampleAnswer: sampleAnswer.trim(),
          points: points,
          explanation: explanation.trim(),
        ),
      QuizQuestionType.fillInTheBlank ||
      QuizQuestionType.matching =>
        throw const QuestionGenerationException(
          type: QuestionGenerationFailureType.unsupportedTypeSelected,
          message: 'Unsupported question type in draft.',
        ),
    };
  }

  /// Parses and validates a single backend JSON question map into [GeneratedQuestionDraft].
  factory GeneratedQuestionDraft.fromBackendMap(
    Map<String, dynamic> raw, {
    required String draftId,
    required Set<QuizQuestionType> allowedTypes,
    required int indexForErrors,
  }) {
    final String rawType =
        (raw['questionType'] ?? raw['type'] ?? '').toString().trim();
    if (rawType.isEmpty) {
      throw QuestionGenerationException(
        type: QuestionGenerationFailureType.malformedResponse,
        message: 'Generated Q${indexForErrors + 1} is missing a question type.',
      );
    }

    final QuizQuestionType? resolvedType = switch (rawType) {
      'mcq' => QuizQuestionType.mcq,
      'true_false' => QuizQuestionType.trueFalse,
      'short_answer' => QuizQuestionType.shortAnswer,
      'essay' => QuizQuestionType.essay,
      _ => null,
    };

    if (resolvedType == null || !allowedTypes.contains(resolvedType)) {
      throw QuestionGenerationException(
        type: QuestionGenerationFailureType.unsupportedTypeSelected,
        message:
            'Generated Q${indexForErrors + 1} returned unsupported format "$rawType".',
      );
    }

    final String prompt = (raw['prompt'] ?? '').toString().trim();
    if (prompt.length < 5) {
      throw QuestionGenerationException(
        type: QuestionGenerationFailureType.invalidQuestionData,
        message: 'Generated Q${indexForErrors + 1} has an empty or invalid prompt.',
      );
    }

    final String title = (raw['title'] ?? '').toString().trim();
    final String explanation = (raw['explanation'] ?? '').toString().trim();
    final num? rawPoints = raw['points'] as num?;
    final double parsedPoints = rawPoints == null || !rawPoints.isFinite
        ? 1.0
        : ((rawPoints.toDouble() * 2).round() / 2).clamp(0.5, 20.0);

    switch (resolvedType) {
      case QuizQuestionType.mcq:
        final List<dynamic>? rawOptions = raw['options'] as List<dynamic>?;
        if (rawOptions == null) {
          throw QuestionGenerationException(
            type: QuestionGenerationFailureType.invalidQuestionData,
            message: 'Generated MCQ Q${indexForErrors + 1} is missing options.',
          );
        }
        final List<String> options = rawOptions
            .map((dynamic item) => item.toString().trim())
            .toList(growable: false);
        if (options.any((String o) => o.isEmpty)) {
          throw QuestionGenerationException(
            type: QuestionGenerationFailureType.invalidQuestionData,
            message: 'Generated MCQ Q${indexForErrors + 1} has blank options.',
          );
        }
        if (options.length < 2 || options.length > 10) {
          throw QuestionGenerationException(
            type: QuestionGenerationFailureType.invalidQuestionData,
            message:
                'Generated MCQ Q${indexForErrors + 1} must have 2 to 10 options.',
          );
        }
        final Set<String> distinct = options
            .map((String o) => o.toLowerCase())
            .toSet();
        if (distinct.length != options.length) {
          throw QuestionGenerationException(
            type: QuestionGenerationFailureType.invalidQuestionData,
            message:
                'Generated MCQ Q${indexForErrors + 1} contains duplicate answer options.',
          );
        }
        final dynamic rawIdx =
            raw['correctOptionIndex'] ?? raw['correct_option_index'];
        if (rawIdx is! int || rawIdx < 0 || rawIdx >= options.length) {
          throw QuestionGenerationException(
            type: QuestionGenerationFailureType.invalidQuestionData,
            message:
                'Generated MCQ Q${indexForErrors + 1} has an invalid correct answer index.',
          );
        }
        return GeneratedQuestionDraft(
          draftId: draftId,
          type: QuizQuestionType.mcq,
          title: title,
          prompt: prompt,
          options: options,
          correctOptionIndex: rawIdx,
          points: parsedPoints,
          explanation: explanation,
        );

      case QuizQuestionType.trueFalse:
        final dynamic rawIdx =
            raw['correctOptionIndex'] ?? raw['correct_option_index'];
        if (rawIdx is! int || (rawIdx != 0 && rawIdx != 1)) {
          throw QuestionGenerationException(
            type: QuestionGenerationFailureType.invalidQuestionData,
            message:
                'Generated True/False Q${indexForErrors + 1} has an invalid correct answer.',
          );
        }
        return GeneratedQuestionDraft(
          draftId: draftId,
          type: QuizQuestionType.trueFalse,
          title: title,
          prompt: prompt,
          options: const <String>['True', 'False'],
          correctOptionIndex: rawIdx,
          points: parsedPoints,
          explanation: explanation,
        );

      case QuizQuestionType.shortAnswer:
        final List<dynamic>? rawAccepted =
            (raw['acceptedAnswers'] ?? raw['accepted_answers'])
                as List<dynamic>?;
        final List<String> cleaned = <String>[];
        final Set<String> seen = <String>{};
        if (rawAccepted != null) {
          for (final dynamic entry in rawAccepted) {
            final String ans = entry.toString().trim();
            if (ans.isNotEmpty && seen.add(ans.toLowerCase())) {
              cleaned.add(ans);
            }
          }
        }
        if (cleaned.isEmpty) {
          throw QuestionGenerationException(
            type: QuestionGenerationFailureType.invalidQuestionData,
            message:
                'Generated Short Answer Q${indexForErrors + 1} must provide at least one accepted answer.',
          );
        }
        return GeneratedQuestionDraft(
          draftId: draftId,
          type: QuizQuestionType.shortAnswer,
          title: title,
          prompt: prompt,
          acceptedAnswers: cleaned,
          points: parsedPoints,
          explanation: explanation,
        );

      case QuizQuestionType.essay:
        final String sample =
            (raw['sampleAnswer'] ?? raw['sample_answer'] ?? '')
                .toString()
                .trim();
        return GeneratedQuestionDraft(
          draftId: draftId,
          type: QuizQuestionType.essay,
          title: title,
          prompt: prompt,
          sampleAnswer: sample,
          points: parsedPoints,
          explanation: explanation,
        );

      case QuizQuestionType.fillInTheBlank:
      case QuizQuestionType.matching:
        throw QuestionGenerationException(
          type: QuestionGenerationFailureType.unsupportedTypeSelected,
          message: 'Unsupported question format returned by AI.',
        );
    }
  }

  static String normalizePromptFingerprint(String prompt) {
    return prompt
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
}

/// Validates a full backend batch: exact count match, schema integrity, and duplicate exclusion.
List<GeneratedQuestionDraft> validateGeneratedDraftBatch(
  List<dynamic>? rawItems, {
  required int requestedCount,
  required List<QuizQuestionType> allowedTypes,
  List<String> avoidPrompts = const <String>[],
  int draftIdOffset = 1,
}) {
  if (rawItems == null) {
    throw const QuestionGenerationException(
      type: QuestionGenerationFailureType.malformedResponse,
      message:
          'AI response did not include a valid question list. No questions were added.',
    );
  }
  if (rawItems.length != requestedCount) {
    throw QuestionGenerationException(
      type: QuestionGenerationFailureType.countMismatch,
      message:
          'Expected exactly $requestedCount generated question(s), but received ${rawItems.length}. Please retry.',
    );
  }

  final Set<QuizQuestionType> allowedSet = allowedTypes.toSet();
  final Set<String> seenPrompts = <String>{};
  final Set<String> avoided = avoidPrompts
      .map(GeneratedQuestionDraft.normalizePromptFingerprint)
      .where((String s) => s.isNotEmpty)
      .toSet();

  final List<GeneratedQuestionDraft> drafts = <GeneratedQuestionDraft>[];
  for (int i = 0; i < rawItems.length; i++) {
    final dynamic item = rawItems[i];
    if (item is! Map) {
      throw QuestionGenerationException(
        type: QuestionGenerationFailureType.malformedResponse,
        message: 'Generated Q${i + 1} has malformed structure.',
      );
    }
    final Map<String, dynamic> map = Map<String, dynamic>.from(item);
    final GeneratedQuestionDraft parsed = GeneratedQuestionDraft.fromBackendMap(
      map,
      draftId: 'ai_draft_${draftIdOffset + i}',
      allowedTypes: allowedSet,
      indexForErrors: i,
    );

    final String fp = GeneratedQuestionDraft.normalizePromptFingerprint(
      parsed.prompt,
    );
    if (fp.isEmpty || !seenPrompts.add(fp)) {
      throw QuestionGenerationException(
        type: QuestionGenerationFailureType.duplicateQuestions,
        message: 'AI generated duplicate questions. Please retry.',
      );
    }
    if (avoided.contains(fp)) {
      throw QuestionGenerationException(
        type: QuestionGenerationFailureType.duplicateQuestions,
        message:
            'AI generated a question matching an existing prompt. Please retry.',
      );
    }
    drafts.add(parsed);
  }

  return drafts;
}

/// Route arguments passed when launching AI Question Generation from Quiz Editor.
class AiQuestionGeneratorArgs {
  final String classId;
  final String courseCode;
  final String className;
  final List<String> existingPrompts;
  final int maxAddableQuestions;

  const AiQuestionGeneratorArgs({
    required this.classId,
    required this.courseCode,
    required this.className,
    this.existingPrompts = const <String>[],
    this.maxAddableQuestions = QuestionGenerationConstraints.maxQuestions,
  });
}
