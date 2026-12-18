import '../../teacher_classes/models/class_summary.dart';
import 'essay_rubric.dart';
import 'quiz.dart';
import 'quiz_question.dart';

/// Mutable/copyable per-question draft supporting all [QuizQuestionType] modes.
class QuizDraftQuestion {
  final String questionId;
  final String title;
  final String prompt;
  final QuizQuestionType type;
  final List<String> options;
  final bool allowMultipleAnswers;
  final List<int> correctOptionIndices;
  final List<String> acceptedAnswers;
  final bool caseSensitive;
  final String sampleAnswer;
  final List<QuizMatchingPair> matchingPairs;
  final double points;
  final String attachmentUrl;
  final String explanation;
  final List<RubricCriterion> rubricCriteria;
  final bool rubricApproved;
  final int rubricVersion;
  final int committedRubricVersion;
  final String? sourceRubricId;
  final RubricSource rubricSource;

  const QuizDraftQuestion({
    required this.questionId,
    this.title = '',
    this.prompt = '',
    this.type = QuizQuestionType.mcq,
    this.options = const <String>['', '', '', ''],
    this.allowMultipleAnswers = false,
    this.correctOptionIndices = const <int>[0],
    this.acceptedAnswers = const <String>[''],
    this.caseSensitive = false,
    this.sampleAnswer = '',
    this.matchingPairs = const <QuizMatchingPair>[
      QuizMatchingPair(leftItem: '', rightItem: ''),
      QuizMatchingPair(leftItem: '', rightItem: ''),
    ],
    this.points = 1.0,
    this.attachmentUrl = '',
    this.explanation = '',
    this.rubricCriteria = const <RubricCriterion>[],
    this.rubricApproved = false,
    this.rubricVersion = 1,
    this.committedRubricVersion = 0,
    this.sourceRubricId,
    this.rubricSource = RubricSource.manual,
  });

  double get rubricCriteriaSum => rubricCriteria.fold<double>(
    0.0,
    (double sum, RubricCriterion c) => sum + c.maxMarks,
  );

  bool get hasRubricConfigured => rubricCriteria.isNotEmpty;

  factory QuizDraftQuestion.empty(String questionId) {
    return QuizDraftQuestion(
      questionId: questionId,
      options: List<String>.filled(4, ''),
      correctOptionIndices: const <int>[0],
      acceptedAnswers: const <String>[''],
      matchingPairs: const <QuizMatchingPair>[
        QuizMatchingPair(leftItem: '', rightItem: ''),
        QuizMatchingPair(leftItem: '', rightItem: ''),
      ],
    );
  }

  factory QuizDraftQuestion.fromQuestion(QuizQuestion question, {int? fallbackOrder}) {
    final List<String> resolvedOptions = switch (question.type) {
      QuizQuestionType.trueFalse => const <String>['True', 'False'],
      QuizQuestionType.mcq =>
        question.options.length >= 2
            ? List<String>.from(question.options)
            : List<String>.generate(
                4,
                (int i) => i < question.options.length ? question.options[i] : '',
              ),
      _ => List<String>.from(question.options),
    };

    final List<int> resolvedCorrectIndices = question.correctOptionIndices
        .where((int idx) => idx >= 0 && idx < resolvedOptions.length)
        .toList();
    if ((question.type == QuizQuestionType.mcq ||
            question.type == QuizQuestionType.trueFalse) &&
        resolvedCorrectIndices.isEmpty &&
        resolvedOptions.isNotEmpty) {
      resolvedCorrectIndices.add(0);
    }

    final List<String> resolvedAccepted =
        question.acceptedAnswers.isNotEmpty
        ? List<String>.from(question.acceptedAnswers)
        : <String>[''];

    final List<QuizMatchingPair> resolvedPairs =
        question.matchingPairs.length >= 2
        ? question.matchingPairs.map((QuizMatchingPair p) => p.copyWith()).toList()
        : <QuizMatchingPair>[
            ...question.matchingPairs.map((QuizMatchingPair p) => p.copyWith()),
            for (int i = question.matchingPairs.length; i < 2; i++)
              const QuizMatchingPair(leftItem: '', rightItem: ''),
          ];

    return QuizDraftQuestion(
      questionId: question.questionId.isNotEmpty
          ? question.questionId
          : 'q_${fallbackOrder ?? question.order}',
      title: question.title,
      prompt: question.prompt,
      type: question.type,
      options: resolvedOptions,
      allowMultipleAnswers: question.allowMultipleAnswers,
      correctOptionIndices: resolvedCorrectIndices,
      acceptedAnswers: resolvedAccepted,
      caseSensitive: question.caseSensitive,
      sampleAnswer: question.sampleAnswer ?? '',
      matchingPairs: resolvedPairs,
      points: question.points > 0 ? question.points : 1.0,
      attachmentUrl: question.attachmentUrl ?? '',
      explanation: question.explanation ?? '',
      rubricCriteria: question.rubric != null
          ? question.rubric!.criteria
                .map((RubricCriterion c) => c.copyWith())
                .toList()
          : const <RubricCriterion>[],
      rubricApproved:
          question.rubric != null &&
          question.rubric!.status == RubricStatus.approved,
      rubricVersion:
          question.rubric?.version ?? question.rubricVersion ?? 1,
      committedRubricVersion:
          question.rubric?.version ?? question.rubricVersion ?? 0,
      sourceRubricId: question.rubric?.rubricId ?? question.rubricId,
      rubricSource: question.rubric?.source ?? RubricSource.manual,
    );
  }

  /// Returns `null` when valid, or an explicit teacher-facing validation message.
  String? validate(int displayNumber) {
    if (prompt.trim().isEmpty) {
      return 'Enter the question prompt for Q$displayNumber.';
    }
    if (points <= 0) {
      return 'Set marks greater than 0 for Q$displayNumber.';
    }

    switch (type) {
      case QuizQuestionType.mcq:
        if (options.length < 2) {
          return 'Q$displayNumber (MCQ) requires at least 2 answer options.';
        }
        if (options.any((String o) => o.trim().isEmpty)) {
          return 'Fill in all ${options.length} answer options for Q$displayNumber.';
        }
        final List<int> validCorrect = correctOptionIndices
            .where((int idx) => idx >= 0 && idx < options.length)
            .toList();
        if (validCorrect.isEmpty) {
          return 'Select at least one correct answer for Q$displayNumber.';
        }
        if (!allowMultipleAnswers && validCorrect.length > 1) {
          return 'Q$displayNumber allows only one correct answer unless multi-select is enabled.';
        }
        return null;

      case QuizQuestionType.trueFalse:
        if (correctOptionIndices.length != 1 ||
            (correctOptionIndices.first != 0 &&
                correctOptionIndices.first != 1)) {
          return 'Select True or False as the correct answer for Q$displayNumber.';
        }
        return null;

      case QuizQuestionType.shortAnswer:
        if (acceptedAnswers.where((String a) => a.trim().isNotEmpty).isEmpty) {
          return 'Add at least one accepted answer for Q$displayNumber.';
        }
        return null;

      case QuizQuestionType.essay:
        if (rubricCriteria.isEmpty) {
          return null;
        }
        if (rubricCriteria.any((RubricCriterion c) => c.title.trim().isEmpty)) {
          return 'Enter a title for every rubric criterion in Q$displayNumber.';
        }
        if (rubricCriteria.any((RubricCriterion c) => c.maxMarks <= 0)) {
          return 'Set marks greater than 0 for every criterion in Q$displayNumber.';
        }
        if ((rubricCriteriaSum - points).abs() > 0.01) {
          return 'Rubric criterion marks (${formatQuizMarks(rubricCriteriaSum)}) must equal Q$displayNumber marks (${formatQuizMarks(points)}).';
        }
        if (!rubricApproved) {
          return 'Review and explicitly approve the Essay Rubric for Q$displayNumber before saving.';
        }
        return null;

      case QuizQuestionType.fillInTheBlank:
        final int blanksInPrompt =
            RegExp(r'_{2,}').allMatches(prompt).length;
        if (blanksInPrompt == 0) {
          return 'Include at least one blank placeholder (___) in the prompt for Q$displayNumber.';
        }
        if (acceptedAnswers.length < blanksInPrompt ||
            acceptedAnswers
                .take(blanksInPrompt)
                .any((String a) => a.trim().isEmpty)) {
          return 'Provide the expected answer for every blank ($blanksInPrompt) in Q$displayNumber.';
        }
        return null;

      case QuizQuestionType.matching:
        if (matchingPairs.length < 2) {
          return 'Q$displayNumber (Matching) requires at least 2 pairs.';
        }
        final Set<String> leftSeen = <String>{};
        for (final QuizMatchingPair pair in matchingPairs) {
          final String left = pair.leftItem.trim();
          final String right = pair.rightItem.trim();
          if (left.isEmpty || right.isEmpty) {
            return 'Fill in both left and right items for every pair in Q$displayNumber.';
          }
          if (!leftSeen.add(left.toLowerCase())) {
            return 'Left-side prompts must be unique in Q$displayNumber.';
          }
        }
        return null;
    }
  }

  bool isCompleteFor(int displayNumber) => validate(displayNumber) == null;

  bool get isComplete => isCompleteFor(1);

  QuizDraftQuestion withType(QuizQuestionType newType) {
    if (newType == type) return this;
    switch (newType) {
      case QuizQuestionType.trueFalse:
        return copyWith(
          type: newType,
          options: const <String>['True', 'False'],
          allowMultipleAnswers: false,
          correctOptionIndices: <int>[
            correctOptionIndices.contains(1) ? 1 : 0,
          ],
        );
      case QuizQuestionType.mcq:
        final List<String> nextOptions =
            (type == QuizQuestionType.trueFalse || options.length < 2)
            ? List<String>.filled(4, '')
            : List<String>.from(options);
        return copyWith(
          type: newType,
          options: nextOptions,
          correctOptionIndices: <int>[0],
        );
      case QuizQuestionType.shortAnswer:
        return copyWith(
          type: newType,
          acceptedAnswers: acceptedAnswers.isNotEmpty
              ? List<String>.from(acceptedAnswers)
              : const <String>[''],
        );
      case QuizQuestionType.essay:
        return copyWith(type: newType);
      case QuizQuestionType.fillInTheBlank:
        final int blanks = RegExp(r'_{2,}').allMatches(prompt).length;
        final int targetCount = blanks > 0 ? blanks : 1;
        final List<String> synced = List<String>.generate(
          targetCount,
          (int i) => i < acceptedAnswers.length ? acceptedAnswers[i] : '',
        );
        return copyWith(
          type: newType,
          acceptedAnswers: synced,
        );
      case QuizQuestionType.matching:
        final List<QuizMatchingPair> pairs = matchingPairs.length >= 2
            ? matchingPairs.map((QuizMatchingPair p) => p.copyWith()).toList()
            : <QuizMatchingPair>[
                const QuizMatchingPair(leftItem: '', rightItem: ''),
                const QuizMatchingPair(leftItem: '', rightItem: ''),
              ];
        return copyWith(type: newType, matchingPairs: pairs);
    }
  }

  QuizDraftQuestion copyWith({
    String? questionId,
    String? title,
    String? prompt,
    QuizQuestionType? type,
    List<String>? options,
    bool? allowMultipleAnswers,
    List<int>? correctOptionIndices,
    List<String>? acceptedAnswers,
    bool? caseSensitive,
    String? sampleAnswer,
    List<QuizMatchingPair>? matchingPairs,
    double? points,
    String? attachmentUrl,
    String? explanation,
    List<RubricCriterion>? rubricCriteria,
    bool? rubricApproved,
    int? rubricVersion,
    int? committedRubricVersion,
    Object? sourceRubricId = _draftSentinel,
    RubricSource? rubricSource,
  }) {
    return QuizDraftQuestion(
      questionId: questionId ?? this.questionId,
      title: title ?? this.title,
      prompt: prompt ?? this.prompt,
      type: type ?? this.type,
      options: options ?? List<String>.from(this.options),
      allowMultipleAnswers: allowMultipleAnswers ?? this.allowMultipleAnswers,
      correctOptionIndices:
          correctOptionIndices ?? List<int>.from(this.correctOptionIndices),
      acceptedAnswers:
          acceptedAnswers ?? List<String>.from(this.acceptedAnswers),
      caseSensitive: caseSensitive ?? this.caseSensitive,
      sampleAnswer: sampleAnswer ?? this.sampleAnswer,
      matchingPairs:
          matchingPairs ??
          this.matchingPairs.map((QuizMatchingPair p) => p.copyWith()).toList(),
      points: points ?? this.points,
      attachmentUrl: attachmentUrl ?? this.attachmentUrl,
      explanation: explanation ?? this.explanation,
      rubricCriteria:
          rubricCriteria ??
          this.rubricCriteria.map((RubricCriterion c) => c.copyWith()).toList(),
      rubricApproved: rubricApproved ?? this.rubricApproved,
      rubricVersion: rubricVersion ?? this.rubricVersion,
      committedRubricVersion:
          committedRubricVersion ?? this.committedRubricVersion,
      sourceRubricId: identical(sourceRubricId, _draftSentinel)
          ? this.sourceRubricId
          : sourceRubricId as String?,
      rubricSource: rubricSource ?? this.rubricSource,
    );
  }

  QuizQuestion toQuizQuestion(
    int order, {
    String quizId = '',
    String classId = '',
    String teacherId = '',
  }) {
    final List<String> finalOptions;
    final List<int> finalCorrect;
    switch (type) {
      case QuizQuestionType.mcq:
        finalOptions = options.map((String o) => o.trim()).toList();
        finalCorrect = correctOptionIndices
            .where((int idx) => idx >= 0 && idx < finalOptions.length)
            .toSet()
            .toList()
          ..sort();
        break;
      case QuizQuestionType.trueFalse:
        finalOptions = const <String>['True', 'False'];
        final int picked =
            correctOptionIndices.isNotEmpty && correctOptionIndices.first == 1
            ? 1
            : 0;
        finalCorrect = <int>[picked];
        break;
      default:
        finalOptions = const <String>[];
        finalCorrect = const <int>[];
        break;
    }

    final int blankTarget = type == QuizQuestionType.fillInTheBlank
        ? RegExp(r'_{2,}').allMatches(prompt).length
        : acceptedAnswers.length;

    final List<String> finalAccepted = switch (type) {
      QuizQuestionType.shortAnswer =>
        acceptedAnswers
            .map((String e) => e.trim())
            .where((String e) => e.isNotEmpty)
            .toList(),
      QuizQuestionType.fillInTheBlank =>
        acceptedAnswers
            .take(blankTarget)
            .map((String e) => e.trim())
            .toList(),
      _ => const <String>[],
    };

    final List<QuizMatchingPair> finalPairs = type == QuizQuestionType.matching
        ? matchingPairs
              .map(
                (QuizMatchingPair p) => QuizMatchingPair(
                  leftItem: p.leftItem.trim(),
                  rightItem: p.rightItem.trim(),
                ),
              )
              .toList()
        : const <QuizMatchingPair>[];

    EssayRubric? resolvedRubric;
    String? resolvedRubricId;
    int? resolvedRubricVersion;
    if (type == QuizQuestionType.essay &&
        rubricCriteria.isNotEmpty &&
        rubricApproved) {
      final List<RubricCriterion> orderedCriteria =
          List<RubricCriterion>.generate(rubricCriteria.length, (int i) {
            final RubricCriterion raw = rubricCriteria[i];
            final String id = raw.criterionId.trim().isNotEmpty
                ? raw.criterionId.trim()
                : 'criterion_${(i + 1).toString().padLeft(3, '0')}';
            return RubricCriterion(
              criterionId: id,
              title: raw.title.trim(),
              description: raw.description.trim(),
              maxMarks: raw.maxMarks,
              order: i,
            );
          });
      resolvedRubricId =
          (quizId.isNotEmpty)
          ? EssayRubric.buildVersionedId(
              quizId: quizId,
              questionId: questionId,
              version: rubricVersion,
            )
          : sourceRubricId;
      resolvedRubricVersion = rubricVersion;
      resolvedRubric = EssayRubric(
        rubricId: resolvedRubricId ?? '',
        quizId: quizId,
        questionId: questionId,
        classId: classId,
        teacherId: teacherId,
        version: rubricVersion,
        maximumMarks: points,
        modelAnswer: sampleAnswer.trim().isNotEmpty ? sampleAnswer.trim() : null,
        criteria: orderedCriteria,
        source: rubricSource,
        status: RubricStatus.approved,
        approvedBy: teacherId,
      );
    }

    return QuizQuestion(
      questionId: questionId,
      order: order,
      title: title.trim(),
      prompt: prompt.trim(),
      type: type,
      options: finalOptions,
      allowMultipleAnswers:
          type == QuizQuestionType.mcq && allowMultipleAnswers,
      correctOptionIndices: finalCorrect,
      acceptedAnswers: finalAccepted,
      caseSensitive:
          (type == QuizQuestionType.shortAnswer ||
              type == QuizQuestionType.fillInTheBlank) &&
          caseSensitive,
      sampleAnswer:
          type == QuizQuestionType.essay && sampleAnswer.trim().isNotEmpty
          ? sampleAnswer.trim()
          : null,
      matchingPairs: finalPairs,
      points: points,
      attachmentUrl: attachmentUrl.trim().isNotEmpty
          ? attachmentUrl.trim()
          : null,
      explanation: explanation.trim().isNotEmpty ? explanation.trim() : null,
      rubricId: resolvedRubricId,
      rubricVersion: resolvedRubricVersion,
      rubric: resolvedRubric,
    );
  }
}

const Object _draftSentinel = Object();

/// Complete dynamic quiz draft passed to or returned from [QuizEditorScreen].
class QuizDraft {
  final String quizId;
  final String title;
  final String description;
  final int timeLimitSeconds;
  final double passingScorePercent;
  final bool randomizeQuestions;
  final bool randomizeOptions;
  final List<QuizDraftQuestion> questions;

  const QuizDraft({
    this.quizId = '',
    required this.title,
    this.description = '',
    this.timeLimitSeconds = 120,
    this.passingScorePercent = 60.0,
    this.randomizeQuestions = false,
    this.randomizeOptions = false,
    required this.questions,
  });

  factory QuizDraft.empty({
    String title = 'Quick Check Quiz',
    int initialQuestionCount = 3,
  }) {
    final int count = initialQuestionCount < 1 ? 1 : initialQuestionCount;
    return QuizDraft(
      title: title,
      questions: List<QuizDraftQuestion>.generate(
        count,
        (int i) => QuizDraftQuestion.empty('q_$i'),
      ),
    );
  }

  factory QuizDraft.fromSaved({
    required Quiz quiz,
    required List<QuizQuestion> questions,
  }) {
    final List<QuizDraftQuestion> mapped = questions.isEmpty
        ? <QuizDraftQuestion>[QuizDraftQuestion.empty('q_0')]
        : List<QuizDraftQuestion>.generate(
            questions.length,
            (int i) =>
                QuizDraftQuestion.fromQuestion(questions[i], fallbackOrder: i),
          );
    return QuizDraft(
      quizId: quiz.quizId,
      title: quiz.title,
      description: quiz.description,
      timeLimitSeconds: quiz.timeLimitSeconds,
      passingScorePercent: quiz.passingScorePercent,
      randomizeQuestions: quiz.randomizeQuestions,
      randomizeOptions: quiz.randomizeOptions,
      questions: mapped,
    );
  }

  double get totalMarks => questions.fold<double>(
    0.0,
    (double sum, QuizDraftQuestion q) => sum + q.points,
  );

  int get completedCount {
    int count = 0;
    for (int i = 0; i < questions.length; i++) {
      if (questions[i].isCompleteFor(i + 1)) {
        count++;
      }
    }
    return count;
  }

  bool get isAllComplete =>
      questions.isNotEmpty && completedCount == questions.length;
}

/// Route arguments opening Screen 06 (`QuizEditorScreen`).
class QuizEditorArgs {
  final ClassSummary classSummary;
  final QuizDraft? initialDraft;

  const QuizEditorArgs({
    required this.classSummary,
    this.initialDraft,
  });
}

/// Returned to Screen 05 when the teacher successfully saves a dynamic quiz.
class QuizEditorResult {
  final Quiz quiz;
  final List<QuizQuestion> questions;
  final QuizDraft draft;

  const QuizEditorResult({
    required this.quiz,
    required this.questions,
    required this.draft,
  });
}
