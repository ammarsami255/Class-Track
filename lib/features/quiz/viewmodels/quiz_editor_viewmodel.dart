import 'package:flutter/foundation.dart';

import '../../teacher_classes/models/class_summary.dart';
import '../models/quiz.dart';
import '../models/quiz_draft.dart';
import '../models/quiz_question.dart';
import '../repositories/quiz_repository.dart';

/// ViewModel managing dynamic quiz creation, settings, question types, and persistence (Feature 06).
class QuizEditorViewModel extends ChangeNotifier {
  final QuizRepository _quizRepository;

  QuizEditorViewModel(this._quizRepository);

  static const int minQuestions = 1;
  static const int maxQuestions = 50;
  static const int minMcqOptions = 2;
  static const int maxMcqOptions = 10;
  static const int minMatchingPairs = 2;

  ClassSummary? _classSummary;
  String _quizId = '';
  String _quizTitle = 'Quick Check Quiz';
  String _quizDescription = '';
  int _timeLimitSeconds = 120;
  double _passingScorePercent = 60.0;
  bool _randomizeQuestions = false;
  bool _randomizeOptions = false;
  List<QuizDraftQuestion> _questions = <QuizDraftQuestion>[
    QuizDraftQuestion.empty('q_0'),
  ];
  int _activeQuestionIndex = 0;
  bool _isSaving = false;
  String? _errorMessage;
  int _idSeed = 1;

  ClassSummary? get classSummary => _classSummary;
  String get quizId => _quizId;
  String get quizTitle => _quizTitle;
  String get quizDescription => _quizDescription;
  int get timeLimitSeconds => _timeLimitSeconds;
  double get passingScorePercent => _passingScorePercent;
  bool get randomizeQuestions => _randomizeQuestions;
  bool get randomizeOptions => _randomizeOptions;
  List<QuizDraftQuestion> get questions =>
      List<QuizDraftQuestion>.unmodifiable(_questions);
  int get questionCount => _questions.length;
  int get activeQuestionIndex =>
      _activeQuestionIndex.clamp(0, _questions.length - 1);
  QuizDraftQuestion get activeQuestion => _questions[activeQuestionIndex];
  bool get isSaving => _isSaving;
  String? get errorMessage => _errorMessage;

  double get totalMarks => _questions.fold<double>(
    0.0,
    (double sum, QuizDraftQuestion q) => sum + q.points,
  );

  int get completedCount {
    int count = 0;
    for (int i = 0; i < _questions.length; i++) {
      if (_questions[i].isCompleteFor(i + 1)) {
        count++;
      }
    }
    return count;
  }

  bool get isAllComplete =>
      _questions.isNotEmpty && completedCount == _questions.length;

  String get completionLabel => '$completedCount/${_questions.length} complete';

  String get formattedDuration {
    final int mins = _timeLimitSeconds ~/ 60;
    final int secs = _timeLimitSeconds % 60;
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  String _allocateQuestionId() {
    final Set<String> used = _questions
        .map((QuizDraftQuestion q) => q.questionId)
        .toSet();
    while (used.contains('q_$_idSeed')) {
      _idSeed++;
    }
    final String id = 'q_$_idSeed';
    _idSeed++;
    return id;
  }

  void initialize(QuizEditorArgs args) {
    _classSummary = args.classSummary;
    final QuizDraft draft =
        args.initialDraft ??
        QuizDraft.empty(
          title: '${args.classSummary.courseCode} Quick Check',
          initialQuestionCount: 3,
        );
    _quizId = draft.quizId;
    _quizTitle = draft.title.trim().isNotEmpty
        ? draft.title.trim()
        : '${args.classSummary.courseCode} Quick Check';
    _quizDescription = draft.description;
    _timeLimitSeconds = draft.timeLimitSeconds >= 30
        ? draft.timeLimitSeconds
        : 120;
    _passingScorePercent = draft.passingScorePercent.clamp(0.0, 100.0);
    _randomizeQuestions = draft.randomizeQuestions;
    _randomizeOptions = draft.randomizeOptions;
    _questions = draft.questions.isNotEmpty
        ? draft.questions.map((QuizDraftQuestion q) => q.copyWith()).toList()
        : <QuizDraftQuestion>[QuizDraftQuestion.empty('q_0')];
    _idSeed = _questions.length + 1;
    _activeQuestionIndex = 0;
    _isSaving = false;
    _errorMessage = null;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Quiz Settings
  // ---------------------------------------------------------------------------

  void updateQuizSettings({
    String? title,
    String? description,
    int? timeLimitSeconds,
    double? passingScorePercent,
    bool? randomizeQuestions,
    bool? randomizeOptions,
    int? targetQuestionCount,
  }) {
    if (title != null) _quizTitle = title;
    if (description != null) _quizDescription = description;
    if (timeLimitSeconds != null && timeLimitSeconds >= 30) {
      _timeLimitSeconds = timeLimitSeconds;
    }
    if (passingScorePercent != null) {
      _passingScorePercent = passingScorePercent.clamp(0.0, 100.0);
    }
    if (randomizeQuestions != null) _randomizeQuestions = randomizeQuestions;
    if (randomizeOptions != null) _randomizeOptions = randomizeOptions;
    if (targetQuestionCount != null) {
      setQuestionCount(targetQuestionCount, notify: false);
    }
    _errorMessage = null;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Dynamic Question Management
  // ---------------------------------------------------------------------------

  void selectQuestion(int index) {
    if (index < 0 || index >= _questions.length) return;
    if (_activeQuestionIndex == index) return;
    _activeQuestionIndex = index;
    _errorMessage = null;
    notifyListeners();
  }

  void setQuestionCount(int targetCount, {bool notify = true}) {
    final int clamped = targetCount.clamp(minQuestions, maxQuestions);
    while (_questions.length < clamped) {
      _questions.add(QuizDraftQuestion.empty(_allocateQuestionId()));
    }
    if (_questions.length > clamped) {
      _questions.removeRange(clamped, _questions.length);
      if (_activeQuestionIndex >= _questions.length) {
        _activeQuestionIndex = _questions.length - 1;
      }
    }
    if (notify) {
      _errorMessage = null;
      notifyListeners();
    }
  }

  void addQuestion({QuizQuestionType type = QuizQuestionType.mcq}) {
    if (_questions.length >= maxQuestions) return;
    final QuizDraftQuestion added = QuizDraftQuestion.empty(
      _allocateQuestionId(),
    ).withType(type);
    _questions.add(added);
    _activeQuestionIndex = _questions.length - 1;
    _errorMessage = null;
    notifyListeners();
  }

  void duplicateQuestion(int index) {
    if (index < 0 || index >= _questions.length) return;
    if (_questions.length >= maxQuestions) return;
    final QuizDraftQuestion copy = _questions[index].copyWith(
      questionId: _allocateQuestionId(),
    );
    _questions.insert(index + 1, copy);
    _activeQuestionIndex = index + 1;
    _errorMessage = null;
    notifyListeners();
  }

  void removeQuestion(int index) {
    if (_questions.length <= minQuestions) return;
    if (index < 0 || index >= _questions.length) return;
    _questions.removeAt(index);
    if (_activeQuestionIndex >= _questions.length) {
      _activeQuestionIndex = _questions.length - 1;
    } else if (_activeQuestionIndex > index) {
      _activeQuestionIndex--;
    }
    _errorMessage = null;
    notifyListeners();
  }

  void reorderQuestion(int oldIndex, int newIndex) {
    if (oldIndex < 0 ||
        oldIndex >= _questions.length ||
        newIndex < 0 ||
        newIndex >= _questions.length ||
        oldIndex == newIndex) {
      return;
    }
    final QuizDraftQuestion moved = _questions.removeAt(oldIndex);
    _questions.insert(newIndex, moved);
    if (_activeQuestionIndex == oldIndex) {
      _activeQuestionIndex = newIndex;
    } else if (oldIndex < _activeQuestionIndex &&
        newIndex >= _activeQuestionIndex) {
      _activeQuestionIndex--;
    } else if (oldIndex > _activeQuestionIndex &&
        newIndex <= _activeQuestionIndex) {
      _activeQuestionIndex++;
    }
    _errorMessage = null;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Active Question Configuration & Type Adaptation
  // ---------------------------------------------------------------------------

  void setQuestionType(int index, QuizQuestionType type) {
    if (index < 0 || index >= _questions.length) return;
    _questions[index] = _questions[index].withType(type);
    _errorMessage = null;
    notifyListeners();
  }

  void updateQuestionTitle(int index, String value) {
    if (index < 0 || index >= _questions.length) return;
    _questions[index] = _questions[index].copyWith(title: value);
    _errorMessage = null;
    notifyListeners();
  }

  void updatePrompt(int questionIndex, String value) {
    if (questionIndex < 0 || questionIndex >= _questions.length) return;
    QuizDraftQuestion updated = _questions[questionIndex].copyWith(
      prompt: value,
    );
    if (updated.type == QuizQuestionType.fillInTheBlank) {
      updated = _syncBlankAnswersCount(updated);
    }
    _questions[questionIndex] = updated;
    _errorMessage = null;
    notifyListeners();
  }

  void setQuestionPoints(int index, double points) {
    if (index < 0 || index >= _questions.length) return;
    if (points <= 0) return;
    _questions[index] = _questions[index].copyWith(points: points);
    _errorMessage = null;
    notifyListeners();
  }

  void updateAttachmentUrl(int index, String value) {
    if (index < 0 || index >= _questions.length) return;
    _questions[index] = _questions[index].copyWith(attachmentUrl: value);
    _errorMessage = null;
    notifyListeners();
  }

  void updateExplanation(int index, String value) {
    if (index < 0 || index >= _questions.length) return;
    _questions[index] = _questions[index].copyWith(explanation: value);
    _errorMessage = null;
    notifyListeners();
  }

  // --- MCQ & True/False ---

  void setAllowMultipleAnswers(int index, bool allow) {
    if (index < 0 || index >= _questions.length) return;
    final QuizDraftQuestion q = _questions[index];
    List<int> nextCorrect = List<int>.from(q.correctOptionIndices);
    if (!allow && nextCorrect.length > 1) {
      nextCorrect = <int>[nextCorrect.first];
    } else if (nextCorrect.isEmpty && q.options.isNotEmpty) {
      nextCorrect = <int>[0];
    }
    _questions[index] = q.copyWith(
      allowMultipleAnswers: allow,
      correctOptionIndices: nextCorrect,
    );
    _errorMessage = null;
    notifyListeners();
  }

  void addMcqOption(int index) {
    if (index < 0 || index >= _questions.length) return;
    final QuizDraftQuestion q = _questions[index];
    if (q.type != QuizQuestionType.mcq || q.options.length >= maxMcqOptions) {
      return;
    }
    _questions[index] = q.copyWith(options: <String>[...q.options, '']);
    _errorMessage = null;
    notifyListeners();
  }

  void removeMcqOption(int questionIndex, int optionIndex) {
    if (questionIndex < 0 || questionIndex >= _questions.length) return;
    final QuizDraftQuestion q = _questions[questionIndex];
    if (q.type != QuizQuestionType.mcq || q.options.length <= minMcqOptions) {
      return;
    }
    if (optionIndex < 0 || optionIndex >= q.options.length) return;

    final List<String> nextOptions = List<String>.from(q.options)
      ..removeAt(optionIndex);
    final List<int> nextCorrect = <int>[];
    for (final int idx in q.correctOptionIndices) {
      if (idx == optionIndex) continue;
      nextCorrect.add(idx > optionIndex ? idx - 1 : idx);
    }
    if (nextCorrect.isEmpty) {
      nextCorrect.add(0);
    }
    _questions[questionIndex] = q.copyWith(
      options: nextOptions,
      correctOptionIndices: nextCorrect,
    );
    _errorMessage = null;
    notifyListeners();
  }

  void updateOption(int questionIndex, int optionIndex, String value) {
    if (questionIndex < 0 || questionIndex >= _questions.length) return;
    final QuizDraftQuestion q = _questions[questionIndex];
    if (optionIndex < 0 || optionIndex >= q.options.length) return;
    final List<String> updatedOptions = List<String>.from(q.options);
    updatedOptions[optionIndex] = value;
    _questions[questionIndex] = q.copyWith(options: updatedOptions);
    _errorMessage = null;
    notifyListeners();
  }

  void markCorrectOption(int questionIndex, int optionIndex) =>
      toggleCorrectOption(questionIndex, optionIndex);

  void toggleCorrectOption(int questionIndex, int optionIndex) {
    if (questionIndex < 0 || questionIndex >= _questions.length) return;
    final QuizDraftQuestion q = _questions[questionIndex];
    if (optionIndex < 0 || optionIndex >= q.options.length) return;

    List<int> nextCorrect;
    if (q.type == QuizQuestionType.mcq && q.allowMultipleAnswers) {
      nextCorrect = List<int>.from(q.correctOptionIndices);
      if (nextCorrect.contains(optionIndex)) {
        if (nextCorrect.length > 1) {
          nextCorrect.remove(optionIndex);
        }
      } else {
        nextCorrect.add(optionIndex);
        nextCorrect.sort();
      }
    } else {
      nextCorrect = <int>[optionIndex];
    }

    _questions[questionIndex] = q.copyWith(correctOptionIndices: nextCorrect);
    _errorMessage = null;
    notifyListeners();
  }

  // --- Short Answer / Fill in the Blanks / Essay ---

  void insertBlankPlaceholder(int questionIndex) {
    if (questionIndex < 0 || questionIndex >= _questions.length) return;
    final QuizDraftQuestion q = _questions[questionIndex];
    final String trimmedRight = q.prompt.trimRight();
    final String nextPrompt = trimmedRight.isEmpty
        ? '___'
        : '$trimmedRight ___';
    QuizDraftQuestion updated = q.copyWith(prompt: nextPrompt);
    updated = _syncBlankAnswersCount(updated);
    _questions[questionIndex] = updated;
    _errorMessage = null;
    notifyListeners();
  }

  QuizDraftQuestion _syncBlankAnswersCount(QuizDraftQuestion q) {
    final int blanks = RegExp(r'_{2,}').allMatches(q.prompt).length;
    if (blanks <= 0) return q;
    final List<String> next = List<String>.generate(
      blanks,
      (int i) => i < q.acceptedAnswers.length ? q.acceptedAnswers[i] : '',
    );
    return q.copyWith(acceptedAnswers: next);
  }

  void addAcceptedAnswer(int questionIndex) {
    if (questionIndex < 0 || questionIndex >= _questions.length) return;
    final QuizDraftQuestion q = _questions[questionIndex];
    _questions[questionIndex] = q.copyWith(
      acceptedAnswers: <String>[...q.acceptedAnswers, ''],
    );
    _errorMessage = null;
    notifyListeners();
  }

  void removeAcceptedAnswer(int questionIndex, int answerIndex) {
    if (questionIndex < 0 || questionIndex >= _questions.length) return;
    final QuizDraftQuestion q = _questions[questionIndex];
    if (q.acceptedAnswers.length <= 1 ||
        answerIndex < 0 ||
        answerIndex >= q.acceptedAnswers.length) {
      return;
    }
    final List<String> next = List<String>.from(q.acceptedAnswers)
      ..removeAt(answerIndex);
    _questions[questionIndex] = q.copyWith(acceptedAnswers: next);
    _errorMessage = null;
    notifyListeners();
  }

  void updateAcceptedAnswer(int questionIndex, int answerIndex, String value) {
    if (questionIndex < 0 || questionIndex >= _questions.length) return;
    final QuizDraftQuestion q = _questions[questionIndex];
    if (answerIndex < 0 || answerIndex >= q.acceptedAnswers.length) return;
    final List<String> next = List<String>.from(q.acceptedAnswers);
    next[answerIndex] = value;
    _questions[questionIndex] = q.copyWith(acceptedAnswers: next);
    _errorMessage = null;
    notifyListeners();
  }

  void setCaseSensitive(int questionIndex, bool value) {
    if (questionIndex < 0 || questionIndex >= _questions.length) return;
    _questions[questionIndex] = _questions[questionIndex].copyWith(
      caseSensitive: value,
    );
    _errorMessage = null;
    notifyListeners();
  }

  void updateSampleAnswer(int questionIndex, String value) {
    if (questionIndex < 0 || questionIndex >= _questions.length) return;
    _questions[questionIndex] = _questions[questionIndex].copyWith(
      sampleAnswer: value,
    );
    _errorMessage = null;
    notifyListeners();
  }

  // --- Matching ---

  void addMatchingPair(int questionIndex) {
    if (questionIndex < 0 || questionIndex >= _questions.length) return;
    final QuizDraftQuestion q = _questions[questionIndex];
    _questions[questionIndex] = q.copyWith(
      matchingPairs: <QuizMatchingPair>[
        ...q.matchingPairs,
        const QuizMatchingPair(leftItem: '', rightItem: ''),
      ],
    );
    _errorMessage = null;
    notifyListeners();
  }

  void removeMatchingPair(int questionIndex, int pairIndex) {
    if (questionIndex < 0 || questionIndex >= _questions.length) return;
    final QuizDraftQuestion q = _questions[questionIndex];
    if (q.matchingPairs.length <= minMatchingPairs ||
        pairIndex < 0 ||
        pairIndex >= q.matchingPairs.length) {
      return;
    }
    final List<QuizMatchingPair> next = q.matchingPairs
        .map((QuizMatchingPair p) => p.copyWith())
        .toList()
      ..removeAt(pairIndex);
    _questions[questionIndex] = q.copyWith(matchingPairs: next);
    _errorMessage = null;
    notifyListeners();
  }

  void updateMatchingPair(
    int questionIndex,
    int pairIndex, {
    String? leftItem,
    String? rightItem,
  }) {
    if (questionIndex < 0 || questionIndex >= _questions.length) return;
    final QuizDraftQuestion q = _questions[questionIndex];
    if (pairIndex < 0 || pairIndex >= q.matchingPairs.length) return;
    final List<QuizMatchingPair> next = q.matchingPairs
        .map((QuizMatchingPair p) => p.copyWith())
        .toList();
    next[pairIndex] = next[pairIndex].copyWith(
      leftItem: leftItem,
      rightItem: rightItem,
    );
    _questions[questionIndex] = q.copyWith(matchingPairs: next);
    _errorMessage = null;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Preview Draft Snapshot (without saving yet or from current state)
  // ---------------------------------------------------------------------------

  QuizDraft buildCurrentDraft() {
    return QuizDraft(
      quizId: _quizId,
      title: _quizTitle.trim().isNotEmpty
          ? _quizTitle.trim()
          : '${_classSummary?.courseCode ?? 'Class'} Quick Check',
      description: _quizDescription.trim(),
      timeLimitSeconds: _timeLimitSeconds,
      passingScorePercent: _passingScorePercent,
      randomizeQuestions: _randomizeQuestions,
      randomizeOptions: _randomizeOptions,
      questions: _questions.map((QuizDraftQuestion q) => q.copyWith()).toList(),
    );
  }

  // ---------------------------------------------------------------------------
  // Save & Validation
  // ---------------------------------------------------------------------------

  Future<QuizEditorResult?> saveQuiz() async {
    final ClassSummary? summary = _classSummary;
    if (summary == null) {
      _errorMessage = 'Class details missing for this quiz.';
      notifyListeners();
      return null;
    }

    if (_quizTitle.trim().isEmpty) {
      _errorMessage = 'Enter a quiz title in Quiz Settings before saving.';
      notifyListeners();
      return null;
    }

    if (_questions.isEmpty) {
      _errorMessage = 'Add at least one question before saving.';
      notifyListeners();
      return null;
    }

    for (int i = 0; i < _questions.length; i++) {
      final String? issue = _questions[i].validate(i + 1);
      if (issue != null) {
        _activeQuestionIndex = i;
        _errorMessage = issue;
        notifyListeners();
        return null;
      }
    }

    _isSaving = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final List<QuizQuestion> convertedQuestions = List<QuizQuestion>.generate(
        _questions.length,
        (int i) => _questions[i].toQuizQuestion(i),
      );
      final Quiz savedQuiz = await _quizRepository.createQuizWithQuestions(
        quiz: Quiz(
          quizId: _quizId,
          sessionId: '',
          classId: summary.id,
          teacherId: summary.teacherId,
          title: _quizTitle.trim(),
          description: _quizDescription.trim(),
          questionCount: convertedQuestions.length,
          totalMarks: totalMarks,
          timeLimitSeconds: _timeLimitSeconds,
          passingScorePercent: _passingScorePercent,
          randomizeQuestions: _randomizeQuestions,
          randomizeOptions: _randomizeOptions,
        ),
        questions: convertedQuestions,
      );
      _quizId = savedQuiz.quizId;
      final QuizDraft draft = QuizDraft.fromSaved(
        quiz: savedQuiz,
        questions: convertedQuestions,
      );
      _isSaving = false;
      notifyListeners();
      return QuizEditorResult(
        quiz: savedQuiz,
        questions: convertedQuestions,
        draft: draft,
      );
    } catch (_) {
      _errorMessage = 'Unable to save quiz right now. Check connection and retry.';
      _isSaving = false;
      notifyListeners();
      return null;
    }
  }
}
