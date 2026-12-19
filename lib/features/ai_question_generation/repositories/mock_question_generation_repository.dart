import '../../quiz/models/quiz_question.dart';
import '../models/question_generation_models.dart';
import 'question_generation_repository.dart';

typedef RawQuestionGenerationOverride = Future<List<dynamic>?> Function(
  QuizGenerationRequestParams params,
);

/// Deterministic in-memory repository for unit/widget tests and offline QA.
class MockQuestionGenerationRepository implements QuestionGenerationRepository {
  Duration simulatedLatency;
  QuestionGenerationException? forcedException;
  RawQuestionGenerationOverride? rawOverride;
  int generationCalls = 0;
  final List<QuizGenerationRequestParams> recordedRequests =
      <QuizGenerationRequestParams>[];

  int _variantSeed = 1;

  MockQuestionGenerationRepository({
    this.simulatedLatency = Duration.zero,
    this.forcedException,
    this.rawOverride,
  });

  @override
  Future<List<GeneratedQuestionDraft>> generateQuestions(
    QuizGenerationRequestParams params,
  ) async {
    generationCalls++;
    recordedRequests.add(params);

    final String? validationError = params.validate();
    if (validationError != null) {
      throw QuestionGenerationException(
        type: params.lectureTitle.trim().length < 2
            ? QuestionGenerationFailureType.emptyLectureTitle
            : QuestionGenerationFailureType.invalidQuestionCount,
        message: validationError,
      );
    }

    if (simulatedLatency > Duration.zero) {
      await Future<void>.delayed(simulatedLatency);
    }

    if (forcedException != null) {
      throw forcedException!;
    }

    if (rawOverride != null) {
      final List<dynamic>? rawList = await rawOverride!(params);
      return validateGeneratedDraftBatch(
        rawList,
        requestedCount: params.questionCount,
        allowedTypes: params.allowedTypes,
        avoidPrompts: params.avoidPrompts,
        draftIdOffset: _variantSeed,
      );
    }

    final List<Map<String, dynamic>> rawItems = <Map<String, dynamic>>[];
    final Set<String> avoidSet = params.avoidPrompts
        .map(GeneratedQuestionDraft.normalizePromptFingerprint)
        .toSet();
    final String topic = params.lectureTitle.trim();
    final String contextSnippet = params.lectureContext.trim().isNotEmpty
        ? ' (${params.lectureContext.trim().split(RegExp(r'\s+')).take(4).join(' ')})'
        : '';

    int generated = 0;
    int offset = 0;
    while (generated < params.questionCount) {
      final QuizQuestionType type =
          params.allowedTypes[offset % params.allowedTypes.length];
      final int batchNum = _variantSeed + offset;
      offset++;

      final Map<String, dynamic> candidate = _buildCandidate(
        type: type,
        topic: topic,
        contextSnippet: contextSnippet,
        batchNum: batchNum,
        ordinal: generated + 1,
      );
      final String fp = GeneratedQuestionDraft.normalizePromptFingerprint(
        candidate['prompt'] as String,
      );
      if (avoidSet.contains(fp)) {
        continue;
      }
      avoidSet.add(fp);
      rawItems.add(candidate);
      generated++;
    }

    _variantSeed += offset + 1;

    return validateGeneratedDraftBatch(
      rawItems,
      requestedCount: params.questionCount,
      allowedTypes: params.allowedTypes,
      avoidPrompts: params.avoidPrompts,
      draftIdOffset: _variantSeed,
    );
  }

  Map<String, dynamic> _buildCandidate({
    required QuizQuestionType type,
    required String topic,
    required String contextSnippet,
    required int batchNum,
    required int ordinal,
  }) {
    return switch (type) {
      QuizQuestionType.mcq => <String, dynamic>{
          'questionType': 'mcq',
          'title': '$topic — Concept $ordinal',
          'prompt':
              'In $topic$contextSnippet, which principle best explains scenario #$batchNum?',
          'options': <String>[
            'Core invariant preserving consistency (#$batchNum)',
            'Unbounded polling loop without backoff',
            'Bypassing input validation at the boundary',
            'Storing mutable secrets in client preferences',
          ],
          'correctOptionIndex': 0,
          'points': 1.0,
          'explanation':
              'Consistent invariants prevent invalid state transitions in $topic.',
        },
      QuizQuestionType.trueFalse => <String, dynamic>{
          'questionType': 'true_false',
          'title': '$topic — Verification #$batchNum',
          'prompt':
              'True or False: In $topic$contextSnippet, validating boundaries guarantees integrity (#$batchNum).',
          'correctOptionIndex': 0,
          'points': 1.0,
          'explanation': 'Boundary validation enforces domain constraints.',
        },
      QuizQuestionType.shortAnswer => <String, dynamic>{
          'questionType': 'short_answer',
          'title': '$topic — Key Term #$batchNum',
          'prompt':
              'Name the primary mechanism in $topic$contextSnippet addressed in concept #$batchNum.',
          'acceptedAnswers': <String>['validation', 'normalization'],
          'points': 2.0,
          'explanation': 'Validation normalizes incoming data safely.',
        },
      QuizQuestionType.essay => <String, dynamic>{
          'questionType': 'essay',
          'title': '$topic — Analysis #$batchNum',
          'prompt':
              'Compare trade-offs when applying $topic$contextSnippet design pattern #$batchNum.',
          'sampleAnswer':
              'A strong answer discusses reliability, trade-offs, and failure handling in $topic.',
          'points': 5.0,
          'explanation': 'Evaluates conceptual clarity and engineering trade-offs.',
        },
      _ => <String, dynamic>{
          'questionType': 'mcq',
          'prompt': 'Fallback $topic #$batchNum',
          'options': <String>['A', 'B'],
          'correctOptionIndex': 0,
        },
    };
  }
}
