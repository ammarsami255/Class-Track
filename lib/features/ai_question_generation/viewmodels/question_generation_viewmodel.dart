import 'package:flutter/foundation.dart';

import '../../quiz/models/quiz_draft.dart';
import '../../quiz/models/quiz_question.dart';
import '../models/question_generation_models.dart';
import '../repositories/question_generation_repository.dart';

enum QuestionGenerationStage {
  configure,
  review,
}

/// Isolated ViewModel managing AI question draft generation, validation,
/// teacher editing, regeneration, and explicit approval before quiz insertion.
class QuestionGenerationViewModel extends ChangeNotifier {
  final QuestionGenerationRepository _repository;

  QuestionGenerationViewModel(this._repository);

  String _classId = '';
  String _courseCode = '';
  String _className = '';
  List<String> _existingPrompts = const <String>[];
  int _maxAllowedCount = QuestionGenerationConstraints.maxQuestions;

  String _lectureTitle = '';
  String _lectureContext = '';
  String _questionCountInput =
      '${QuestionGenerationConstraints.defaultQuestions}';
  int _questionCount = QuestionGenerationConstraints.defaultQuestions;
  Set<QuizQuestionType> _selectedTypes = Set<QuizQuestionType>.from(
    QuestionGenerationConstraints.supportedTypes,
  );

  QuestionGenerationStage _stage = QuestionGenerationStage.configure;
  List<GeneratedQuestionDraft> _drafts = <GeneratedQuestionDraft>[];
  bool _isGenerating = false;
  int? _regeneratingIndex;
  String? _errorMessage;
  bool _isDisposed = false;

  String get classId => _classId;
  String get courseCode => _courseCode;
  String get className => _className;
  int get maxAllowedCount => _maxAllowedCount;
  String get lectureTitle => _lectureTitle;
  String get lectureContext => _lectureContext;
  String get questionCountInput => _questionCountInput;
  int get questionCount => _questionCount;
  Set<QuizQuestionType> get selectedTypes =>
      Set<QuizQuestionType>.unmodifiable(_selectedTypes);
  QuestionGenerationStage get stage => _stage;
  List<GeneratedQuestionDraft> get drafts =>
      List<GeneratedQuestionDraft>.unmodifiable(_drafts);
  bool get isGenerating => _isGenerating;
  int? get regeneratingIndex => _regeneratingIndex;
  bool get isBusy => _isGenerating || _regeneratingIndex != null;
  String? get errorMessage => _errorMessage;

  void _safeNotify() {
    if (!_isDisposed) notifyListeners();
  }

  void initialize(AiQuestionGeneratorArgs args) {
    _classId = args.classId;
    _courseCode = args.courseCode;
    _className = args.className;
    _existingPrompts = List<String>.from(args.existingPrompts);
    _maxAllowedCount = args.maxAddableQuestions.clamp(
      0,
      QuestionGenerationConstraints.maxQuestions,
    );

    final int defaultCount = _maxAllowedCount > 0
        ? QuestionGenerationConstraints.defaultQuestions.clamp(
            QuestionGenerationConstraints.minQuestions,
            _maxAllowedCount,
          )
        : QuestionGenerationConstraints.minQuestions;

    _lectureTitle = '';
    _lectureContext = '';
    _questionCount = defaultCount;
    _questionCountInput = '$defaultCount';
    _selectedTypes = Set<QuizQuestionType>.from(
      QuestionGenerationConstraints.supportedTypes,
    );
    _stage = QuestionGenerationStage.configure;
    _drafts = <GeneratedQuestionDraft>[];
    _isGenerating = false;
    _regeneratingIndex = null;
    _errorMessage = null;
    _safeNotify();
  }

  void setLectureTitle(String value) {
    _lectureTitle = value;
    if (_errorMessage != null) {
      _errorMessage = null;
      _safeNotify();
    }
  }

  void setLectureContext(String value) {
    _lectureContext = value;
    if (_errorMessage != null) {
      _errorMessage = null;
      _safeNotify();
    }
  }

  void setQuestionCountInput(String raw) {
    _questionCountInput = raw;
    final int? parsed = int.tryParse(raw.trim());
    if (parsed != null) {
      _questionCount = parsed;
    }
    _errorMessage = null;
    _safeNotify();
  }

  void incrementQuestionCount() {
    final int maxBound = _maxAllowedCount > 0
        ? _maxAllowedCount
        : QuestionGenerationConstraints.maxQuestions;
    final int current = int.tryParse(_questionCountInput.trim()) ?? _questionCount;
    final int next = (current + 1).clamp(
      QuestionGenerationConstraints.minQuestions,
      maxBound,
    );
    _questionCount = next;
    _questionCountInput = '$next';
    _errorMessage = null;
    _safeNotify();
  }

  void decrementQuestionCount() {
    final int maxBound = _maxAllowedCount > 0
        ? _maxAllowedCount
        : QuestionGenerationConstraints.maxQuestions;
    final int current = int.tryParse(_questionCountInput.trim()) ?? _questionCount;
    final int next = (current - 1).clamp(
      QuestionGenerationConstraints.minQuestions,
      maxBound,
    );
    _questionCount = next;
    _questionCountInput = '$next';
    _errorMessage = null;
    _safeNotify();
  }

  void toggleQuestionType(QuizQuestionType type) {
    if (!QuestionGenerationConstraints.supportedTypes.contains(type)) return;
    if (_selectedTypes.contains(type)) {
      if (_selectedTypes.length <= 1) {
        _errorMessage =
            'Keep at least one question type selected for generation.';
        _safeNotify();
        return;
      }
      _selectedTypes.remove(type);
    } else {
      _selectedTypes.add(type);
    }
    _errorMessage = null;
    _safeNotify();
  }

  void backToConfigure() {
    if (isBusy) return;
    _stage = QuestionGenerationStage.configure;
    _errorMessage = null;
    _safeNotify();
  }

  void clearError() {
    if (_errorMessage == null) return;
    _errorMessage = null;
    _safeNotify();
  }

  QuizGenerationRequestParams? _buildValidatedParams({
    required int requestedCount,
    required List<QuizQuestionType> types,
    required List<String> avoidPrompts,
  }) {
    if (_maxAllowedCount < QuestionGenerationConstraints.minQuestions) {
      _errorMessage =
          'This quiz has reached the maximum question limit (50). Remove a question before generating more.';
      _safeNotify();
      return null;
    }

    final int? parsedCount = _stage == QuestionGenerationStage.configure
        ? int.tryParse(_questionCountInput.trim())
        : requestedCount;
    if (parsedCount == null) {
      _errorMessage =
          'Enter a valid whole number between ${QuestionGenerationConstraints.minQuestions} and $_maxAllowedCount.';
      _safeNotify();
      return null;
    }

    final QuizGenerationRequestParams params = QuizGenerationRequestParams(
      classId: _classId,
      lectureTitle: _lectureTitle,
      lectureContext: _lectureContext,
      questionCount: parsedCount,
      allowedTypes: types,
      avoidPrompts: avoidPrompts,
    );

    final String? validationError = params.validate(
      maxAllowedCount: _maxAllowedCount,
    );
    if (validationError != null) {
      _errorMessage = validationError;
      _safeNotify();
      return null;
    }

    return params;
  }

  Future<bool> generateQuestions() async {
    if (isBusy) return false;

    final int parsed = int.tryParse(_questionCountInput.trim()) ?? -1;
    final QuizGenerationRequestParams? params = _buildValidatedParams(
      requestedCount: parsed,
      types: _selectedTypes.toList(growable: false),
      avoidPrompts: _existingPrompts,
    );
    if (params == null) return false;

    _questionCount = params.questionCount;
    _isGenerating = true;
    _errorMessage = null;
    _safeNotify();

    try {
      final List<GeneratedQuestionDraft> generated =
          await _repository.generateQuestions(params);
      if (_isDisposed) return false;

      _drafts = generated;
      _stage = QuestionGenerationStage.review;
      _isGenerating = false;
      _errorMessage = null;
      _safeNotify();
      return true;
    } on QuestionGenerationException catch (err) {
      if (_isDisposed) return false;
      _isGenerating = false;
      _errorMessage = err.message;
      _safeNotify();
      return false;
    } catch (_) {
      if (_isDisposed) return false;
      _isGenerating = false;
      _errorMessage =
          'Unable to generate draft questions right now. Please try again.';
      _safeNotify();
      return false;
    }
  }

  Future<bool> regenerateAll() async {
    if (isBusy) return false;

    final QuizGenerationRequestParams? params = _buildValidatedParams(
      requestedCount: _questionCount,
      types: _selectedTypes.toList(growable: false),
      avoidPrompts: _existingPrompts,
    );
    if (params == null) return false;

    _isGenerating = true;
    _errorMessage = null;
    _safeNotify();

    try {
      final List<GeneratedQuestionDraft> regenerated =
          await _repository.generateQuestions(params);
      if (_isDisposed) return false;

      _drafts = regenerated;
      _isGenerating = false;
      _errorMessage = null;
      _safeNotify();
      return true;
    } on QuestionGenerationException catch (err) {
      if (_isDisposed) return false;
      _isGenerating = false;
      _errorMessage = err.message;
      _safeNotify();
      return false;
    } catch (_) {
      if (_isDisposed) return false;
      _isGenerating = false;
      _errorMessage =
          'Could not regenerate question set. Your current drafts are preserved.';
      _safeNotify();
      return false;
    }
  }

  Future<bool> regenerateSingleQuestion(int index) async {
    if (isBusy || index < 0 || index >= _drafts.length) return false;

    final GeneratedQuestionDraft target = _drafts[index];
    final List<QuizQuestionType> allowedForSingle =
        _selectedTypes.contains(target.type)
            ? <QuizQuestionType>[target.type]
            : _selectedTypes.toList(growable: false);
    final List<String> avoidList = <String>[
      ..._existingPrompts,
      ..._drafts.map((GeneratedQuestionDraft d) => d.prompt),
    ];

    final QuizGenerationRequestParams params = QuizGenerationRequestParams(
      classId: _classId,
      lectureTitle: _lectureTitle,
      lectureContext: _lectureContext,
      questionCount: 1,
      allowedTypes: allowedForSingle,
      avoidPrompts: avoidList,
    );

    final String? validationError = params.validate(
      maxAllowedCount: QuestionGenerationConstraints.maxQuestions,
    );
    if (validationError != null) {
      _errorMessage = validationError;
      _safeNotify();
      return false;
    }

    _regeneratingIndex = index;
    _errorMessage = null;
    _safeNotify();

    try {
      final List<GeneratedQuestionDraft> replacementBatch =
          await _repository.generateQuestions(params);
      if (_isDisposed) return false;

      if (replacementBatch.length != 1) {
        _regeneratingIndex = null;
        _errorMessage =
            'AI did not return a single valid replacement question. Please try again.';
        _safeNotify();
        return false;
      }

      final GeneratedQuestionDraft replacement =
          replacementBatch.first.copyWith(draftId: target.draftId);
      if (index < _drafts.length) {
        _drafts[index] = replacement;
      }
      _regeneratingIndex = null;
      _errorMessage = null;
      _safeNotify();
      return true;
    } on QuestionGenerationException catch (err) {
      if (_isDisposed) return false;
      _regeneratingIndex = null;
      _errorMessage = err.message;
      _safeNotify();
      return false;
    } catch (_) {
      if (_isDisposed) return false;
      _regeneratingIndex = null;
      _errorMessage =
          'Could not regenerate Q${index + 1}. Check connection and retry.';
      _safeNotify();
      return false;
    }
  }

  // ---------------------------------------------------------------------------
  // Editable Review Actions (Drafts stay completely off Firestore until approval)
  // ---------------------------------------------------------------------------

  void updateDraftTitle(int index, String title) {
    if (index < 0 || index >= _drafts.length) return;
    _drafts[index] = _drafts[index].copyWith(title: title);
    _errorMessage = null;
    _safeNotify();
  }

  void updateDraftPrompt(int index, String prompt) {
    if (index < 0 || index >= _drafts.length) return;
    _drafts[index] = _drafts[index].copyWith(prompt: prompt);
    _errorMessage = null;
    _safeNotify();
  }

  void updateDraftType(int index, QuizQuestionType nextType) {
    if (index < 0 || index >= _drafts.length) return;
    if (!QuestionGenerationConstraints.supportedTypes.contains(nextType)) {
      return;
    }
    _drafts[index] = _drafts[index].withType(nextType);
    _errorMessage = null;
    _safeNotify();
  }

  void updateDraftPoints(int index, double points) {
    if (index < 0 || index >= _drafts.length) return;
    final double clamped = points.clamp(0.5, 20.0);
    _drafts[index] = _drafts[index].copyWith(points: clamped);
    _errorMessage = null;
    _safeNotify();
  }

  void updateDraftExplanation(int index, String explanation) {
    if (index < 0 || index >= _drafts.length) return;
    _drafts[index] = _drafts[index].copyWith(explanation: explanation);
    _errorMessage = null;
    _safeNotify();
  }

  void updateDraftSampleAnswer(int index, String sampleAnswer) {
    if (index < 0 || index >= _drafts.length) return;
    _drafts[index] = _drafts[index].copyWith(sampleAnswer: sampleAnswer);
    _errorMessage = null;
    _safeNotify();
  }

  void updateMcqOption(int index, int optionIndex, String text) {
    if (index < 0 || index >= _drafts.length) return;
    final List<String> opts = List<String>.from(_drafts[index].options);
    if (optionIndex < 0 || optionIndex >= opts.length) return;
    opts[optionIndex] = text;
    _drafts[index] = _drafts[index].copyWith(options: opts);
    _errorMessage = null;
    _safeNotify();
  }

  void addMcqOption(int index) {
    if (index < 0 || index >= _drafts.length) return;
    final List<String> opts = List<String>.from(_drafts[index].options);
    if (opts.length >= 10) return;
    opts.add('Option ${opts.length + 1}');
    _drafts[index] = _drafts[index].copyWith(options: opts);
    _errorMessage = null;
    _safeNotify();
  }

  void removeMcqOption(int index, int optionIndex) {
    if (index < 0 || index >= _drafts.length) return;
    final GeneratedQuestionDraft current = _drafts[index];
    if (current.options.length <= 2 ||
        optionIndex < 0 ||
        optionIndex >= current.options.length) {
      return;
    }
    final List<String> opts = List<String>.from(current.options)
      ..removeAt(optionIndex);
    int nextCorrect = current.correctOptionIndex;
    if (nextCorrect == optionIndex) {
      nextCorrect = 0;
    } else if (nextCorrect > optionIndex) {
      nextCorrect--;
    }
    nextCorrect = nextCorrect.clamp(0, opts.length - 1);
    _drafts[index] = current.copyWith(
      options: opts,
      correctOptionIndex: nextCorrect,
    );
    _errorMessage = null;
    _safeNotify();
  }

  void setCorrectOptionIndex(int index, int optionIndex) {
    if (index < 0 || index >= _drafts.length) return;
    final GeneratedQuestionDraft current = _drafts[index];
    if (optionIndex < 0 || optionIndex >= current.options.length) return;
    _drafts[index] = current.copyWith(correctOptionIndex: optionIndex);
    _errorMessage = null;
    _safeNotify();
  }

  void updateShortAnswerAccepted(int index, int answerIndex, String text) {
    if (index < 0 || index >= _drafts.length) return;
    final List<String> answers = List<String>.from(_drafts[index].acceptedAnswers);
    if (answerIndex < 0 || answerIndex >= answers.length) return;
    answers[answerIndex] = text;
    _drafts[index] = _drafts[index].copyWith(acceptedAnswers: answers);
    _errorMessage = null;
    _safeNotify();
  }

  void addShortAnswerAccepted(int index) {
    if (index < 0 || index >= _drafts.length) return;
    final List<String> answers = List<String>.from(_drafts[index].acceptedAnswers);
    if (answers.length >= 6) return;
    answers.add('');
    _drafts[index] = _drafts[index].copyWith(acceptedAnswers: answers);
    _errorMessage = null;
    _safeNotify();
  }

  void removeShortAnswerAccepted(int index, int answerIndex) {
    if (index < 0 || index >= _drafts.length) return;
    final List<String> answers = List<String>.from(_drafts[index].acceptedAnswers);
    if (answers.length <= 1 ||
        answerIndex < 0 ||
        answerIndex >= answers.length) {
      return;
    }
    answers.removeAt(answerIndex);
    _drafts[index] = _drafts[index].copyWith(acceptedAnswers: answers);
    _errorMessage = null;
    _safeNotify();
  }

  void removeDraftQuestion(int index) {
    if (isBusy || index < 0 || index >= _drafts.length) return;
    _drafts.removeAt(index);
    _errorMessage = null;
    _safeNotify();
  }

  /// Validates and converts reviewed drafts for explicit approval into Quiz Editor.
  List<QuizDraftQuestion>? approveDrafts({int idSeedStart = 1}) {
    if (isBusy) return null;
    if (_drafts.isEmpty) {
      _errorMessage =
          'No draft questions remain to add. Generate new questions or return.';
      _safeNotify();
      return null;
    }

    for (int i = 0; i < _drafts.length; i++) {
      final String? err = _drafts[i].validateDraft(i + 1);
      if (err != null) {
        _errorMessage = err;
        _safeNotify();
        return null;
      }
    }

    return List<QuizDraftQuestion>.generate(
      _drafts.length,
      (int i) => _drafts[i].toQuizDraftQuestion(
        questionId: 'ai_approved_${idSeedStart + i}',
      ),
      growable: false,
    );
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
