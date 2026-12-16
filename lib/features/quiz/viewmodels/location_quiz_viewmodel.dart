import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../../core/services/location_service.dart';
import '../../attendance/models/attendance_session.dart';
import '../../attendance/repositories/attendance_repository.dart';
import '../../authentication/models/auth_user.dart';
import '../../teacher_classes/models/class_summary.dart';
import '../models/quiz.dart';
import '../models/quiz_question.dart';
import '../models/quiz_submission.dart';
import '../repositories/firestore_quiz_repository.dart';
import '../repositories/quiz_repository.dart';

/// Arguments opening Screen 11 ([LocationQuizScreen]).
class LocationQuizArgs {
  final ClassSummary classSummary;
  final Quiz? quiz;
  final String? quizId;
  final List<QuizQuestion>? preloadedQuestions;
  final AttendanceSession? session;
  final AuthUser student;
  final bool isPreviewMode;

  const LocationQuizArgs({
    required this.classSummary,
    this.quiz,
    this.quizId,
    this.preloadedQuestions,
    this.session,
    required this.student,
    this.isPreviewMode = false,
  });
}

/// Arguments opening Screen 12 ([QuizResultScreen]).
class QuizResultArgs {
  final ClassSummary classSummary;
  final Quiz quiz;
  final List<QuizQuestion> questions;
  final QuizSubmission submission;
  final double? distanceMeters;
  final bool isPreviewMode;

  const QuizResultArgs({
    required this.classSummary,
    required this.quiz,
    required this.questions,
    required this.submission,
    this.distanceMeters,
    this.isPreviewMode = false,
  });
}

/// Display-ready option preserving canonical option index under option shuffling.
class DisplayedMcqOption {
  final int originalIndex;
  final String label;

  const DisplayedMcqOption({
    required this.originalIndex,
    required this.label,
  });
}

/// ViewModel powering dynamic student quiz taking across all 6 question types (Screen 11).
class LocationQuizViewModel extends ChangeNotifier {
  final QuizRepository _quizRepository;
  final AttendanceRepository _attendanceRepository;
  final LocationService _locationService;

  LocationQuizViewModel(
    this._quizRepository,
    this._attendanceRepository,
    this._locationService,
  );

  LocationQuizArgs? _args;
  Quiz? _quiz;
  List<QuizQuestion> _canonicalQuestions = <QuizQuestion>[];
  List<QuizQuestion> _displayedQuestions = <QuizQuestion>[];
  final Map<String, List<DisplayedMcqOption>> _displayedMcqOptionsByQuestion =
      <String, List<DisplayedMcqOption>>{};
  final Map<String, List<String>> _shuffledRightChoicesByQuestion =
      <String, List<String>>{};
  final Map<String, QuizQuestionAnswer> _answersByQuestionId =
      <String, QuizQuestionAnswer>{};

  bool _isLoading = false;
  bool _isSubmitting = false;
  String? _errorMessage;
  double? _distanceMeters;
  LocationReading? _studentLocation;
  String? _locationErrorMessage;
  int _remainingSeconds = 120;
  DateTime? _liveSessionExpiry;
  Timer? _countdownTimer;

  Quiz? get quiz => _quiz;
  List<QuizQuestion> get displayedQuestions =>
      List<QuizQuestion>.unmodifiable(_displayedQuestions);
  List<QuizQuestion> get canonicalQuestions =>
      List<QuizQuestion>.unmodifiable(_canonicalQuestions);
  bool get isLoading => _isLoading;
  bool get isSubmitting => _isSubmitting;
  String? get errorMessage => _errorMessage;
  double? get distanceMeters => _distanceMeters;
  String? get locationErrorMessage => _locationErrorMessage;
  int get remainingSeconds => _remainingSeconds;
  bool get isExpired => !_isPreviewMode && _remainingSeconds <= 0;
  bool get _isPreviewMode => _args?.isPreviewMode ?? false;

  bool get isWithinAllowedRadius {
    if (_isPreviewMode) return true;
    final AttendanceSession? session = _args?.session;
    if (session == null) return true;
    if (_distanceMeters == null) return false;
    return _distanceMeters! <= session.allowedRadius;
  }

  String get locationStatusLabel {
    if (_isPreviewMode) return 'Preview Mode · Scoring active';
    if (_locationErrorMessage != null) return _locationErrorMessage!;
    final AttendanceSession? session = _args?.session;
    if (session == null || _distanceMeters == null) {
      return 'Checking GPS distance...';
    }
    final int dist = _distanceMeters!.round();
    final int rad = session.allowedRadius.round();
    return isWithinAllowedRadius
        ? '${dist}m / ${rad}m · Inside area'
        : '${dist}m / ${rad}m · Outside allowed area';
  }

  String get formattedRemainingTime {
    final int safe = _remainingSeconds < 0 ? 0 : _remainingSeconds;
    final int mins = safe ~/ 60;
    final int secs = safe % 60;
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  int get answeredCount {
    int count = 0;
    for (final QuizQuestion q in _canonicalQuestions) {
      final QuizQuestionAnswer? ans = _answersByQuestionId[q.questionId];
      if (ans != null && ans.isAnsweredFor(q)) {
        count++;
      }
    }
    return count;
  }

  bool get isAllAnswered =>
      _canonicalQuestions.isNotEmpty &&
      answeredCount == _canonicalQuestions.length;

  String get progressLabel =>
      '$answeredCount of ${_canonicalQuestions.length} answered';

  List<DisplayedMcqOption> optionsFor(QuizQuestion question) {
    return _displayedMcqOptionsByQuestion[question.questionId] ??
        List<DisplayedMcqOption>.generate(
          question.options.length,
          (int i) =>
              DisplayedMcqOption(originalIndex: i, label: question.options[i]),
        );
  }

  List<String> matchingChoicesFor(QuizQuestion question) {
    return _shuffledRightChoicesByQuestion[question.questionId] ??
        question.matchingPairs
            .map((QuizMatchingPair p) => p.rightItem)
            .toList(growable: false);
  }

  QuizQuestionAnswer answerFor(QuizQuestion question) {
    return _answersByQuestionId[question.questionId] ??
        QuizQuestionAnswer(
          questionId: question.questionId,
          type: question.type,
          maxMarks: question.points,
        );
  }

  Future<void> initialize(LocationQuizArgs args) async {
    _countdownTimer?.cancel();
    _args = args;
    _isLoading = true;
    _isSubmitting = false;
    _errorMessage = null;
    _locationErrorMessage = null;
    _answersByQuestionId.clear();
    _displayedMcqOptionsByQuestion.clear();
    _shuffledRightChoicesByQuestion.clear();
    notifyListeners();

    try {
      Quiz? resolvedQuiz = args.quiz;
      if (resolvedQuiz == null && args.quizId != null) {
        resolvedQuiz = await _quizRepository.getQuiz(args.quizId!);
      }
      if (resolvedQuiz == null) {
        _errorMessage = 'Quiz not found.';
        _isLoading = false;
        notifyListeners();
        return;
      }

      final List<QuizQuestion> loadedQuestions =
          args.preloadedQuestions ??
          await _quizRepository.fetchQuizQuestions(resolvedQuiz.quizId);
      if (loadedQuestions.isEmpty) {
        _errorMessage = 'This quiz has no questions.';
        _isLoading = false;
        notifyListeners();
        return;
      }

      _quiz = resolvedQuiz;
      _canonicalQuestions = List<QuizQuestion>.unmodifiable(loadedQuestions);
      _displayedQuestions = List<QuizQuestion>.from(loadedQuestions);

      final math.Random random = math.Random();
      if (resolvedQuiz.randomizeQuestions && _displayedQuestions.length > 1) {
        _displayedQuestions.shuffle(random);
      }

      for (final QuizQuestion q in _displayedQuestions) {
        _answersByQuestionId[q.questionId] = QuizQuestionAnswer(
          questionId: q.questionId,
          type: q.type,
          maxMarks: q.points,
        );

        if (q.type == QuizQuestionType.mcq) {
          final List<DisplayedMcqOption> opts =
              List<DisplayedMcqOption>.generate(
                q.options.length,
                (int i) =>
                    DisplayedMcqOption(originalIndex: i, label: q.options[i]),
              );
          if (resolvedQuiz.randomizeOptions && opts.length > 1) {
            opts.shuffle(random);
          }
          _displayedMcqOptionsByQuestion[q.questionId] = opts;
        } else if (q.type == QuizQuestionType.trueFalse) {
          _displayedMcqOptionsByQuestion[q.questionId] =
              const <DisplayedMcqOption>[
                DisplayedMcqOption(originalIndex: 0, label: 'True'),
                DisplayedMcqOption(originalIndex: 1, label: 'False'),
              ];
        } else if (q.type == QuizQuestionType.matching) {
          final List<String> rightItems = q.matchingPairs
              .map((QuizMatchingPair p) => p.rightItem)
              .toList();
          if (rightItems.length > 1) {
            rightItems.shuffle(random);
          }
          _shuffledRightChoicesByQuestion[q.questionId] = rightItems;
        }
      }

      if (args.session != null && !args.isPreviewMode) {
        _liveSessionExpiry = args.session!.expiryTime;
        final Duration remaining = args.session!.expiryTime.difference(
          DateTime.now(),
        );
        _remainingSeconds = remaining.isNegative
            ? 0
            : (remaining.inMilliseconds + 999) ~/ 1000;
      } else {
        _liveSessionExpiry = null;
        _remainingSeconds = resolvedQuiz.timeLimitSeconds;
      }

      _startCountdownTimer();
      _isLoading = false;
      notifyListeners();

      if (!args.isPreviewMode && args.session != null) {
        await refreshLocation();
      }
    } catch (_) {
      _errorMessage = 'Unable to load quiz questions.';
      _isLoading = false;
      notifyListeners();
    }
  }

  void _startCountdownTimer() {
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_remainingSeconds <= 0) {
        _countdownTimer?.cancel();
        return;
      }
      int nextSeconds = _remainingSeconds - 1;
      if (_liveSessionExpiry != null && !_isPreviewMode) {
        final int wallMs = _liveSessionExpiry!
            .difference(DateTime.now())
            .inMilliseconds;
        final int wallSeconds = wallMs <= 0 ? 0 : (wallMs + 999) ~/ 1000;
        nextSeconds = math.min(nextSeconds, wallSeconds);
      }
      _remainingSeconds = nextSeconds < 0 ? 0 : nextSeconds;
      notifyListeners();
      if (_remainingSeconds <= 0) {
        _countdownTimer?.cancel();
      }
    });
  }

  Future<void> refreshLocation() async {
    final AttendanceSession? session = _args?.session;
    if (session == null || _isPreviewMode) return;

    _locationErrorMessage = null;
    try {
      final LocationReading reading = await _locationService.getCurrentLocation();
      _studentLocation = reading;
      _distanceMeters = session.teacherLocation.distanceMetersTo(
        reading.coordinates,
      );
    } on LocationException catch (e) {
      _locationErrorMessage = e.message;
    } catch (_) {
      _locationErrorMessage = 'Unable to verify GPS location.';
    }
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Student Answer Interactions
  // ---------------------------------------------------------------------------

  void selectOption(QuizQuestion question, int originalIndex) {
    final QuizQuestionAnswer current = answerFor(question);
    List<int> next;
    if (question.type == QuizQuestionType.mcq &&
        question.allowMultipleAnswers) {
      next = List<int>.from(current.selectedOptionIndices);
      if (next.contains(originalIndex)) {
        next.remove(originalIndex);
      } else {
        next.add(originalIndex);
        next.sort();
      }
    } else {
      next = <int>[originalIndex];
    }
    _answersByQuestionId[question.questionId] = current.copyWith(
      selectedOptionIndices: next,
    );
    _errorMessage = null;
    notifyListeners();
  }

  void updateTextAnswer(QuizQuestion question, String value) {
    final QuizQuestionAnswer current = answerFor(question);
    _answersByQuestionId[question.questionId] = current.copyWith(
      textAnswer: value,
    );
    _errorMessage = null;
    notifyListeners();
  }

  void updateBlankAnswer(
    QuizQuestion question,
    int blankIndex,
    String value,
  ) {
    final QuizQuestionAnswer current = answerFor(question);
    final int expected = question.blankCount > 0
        ? question.blankCount
        : question.acceptedAnswers.length;
    final int length = expected > blankIndex + 1 ? expected : blankIndex + 1;
    final List<String> updated = List<String>.generate(
      length,
      (int i) => i < current.blankAnswers.length ? current.blankAnswers[i] : '',
    );
    updated[blankIndex] = value;
    _answersByQuestionId[question.questionId] = current.copyWith(
      blankAnswers: updated,
    );
    _errorMessage = null;
    notifyListeners();
  }

  void updateMatchingSelection(
    QuizQuestion question,
    String leftItem,
    String? rightItem,
  ) {
    final QuizQuestionAnswer current = answerFor(question);
    final Map<String, String> next = Map<String, String>.from(
      current.matchingSelections,
    );
    if (rightItem == null || rightItem.isEmpty) {
      next.remove(leftItem);
    } else {
      next[leftItem] = rightItem;
    }
    _answersByQuestionId[question.questionId] = current.copyWith(
      matchingSelections: next,
    );
    _errorMessage = null;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Submit & Evaluate
  // ---------------------------------------------------------------------------

  Future<QuizResultArgs?> submitQuiz() async {
    final LocationQuizArgs? args = _args;
    final Quiz? activeQuiz = _quiz;
    if (args == null || activeQuiz == null) return null;

    if (!isAllAnswered) {
      _errorMessage = 'Please answer every question before submitting.';
      notifyListeners();
      return null;
    }

    if (isExpired) {
      _errorMessage = 'Session expired. Quiz submissions are closed.';
      notifyListeners();
      return null;
    }

    if (!args.isPreviewMode && args.session != null) {
      await refreshLocation();
      if (_locationErrorMessage != null) {
        _errorMessage = _locationErrorMessage;
        notifyListeners();
        return null;
      }
      if (!isWithinAllowedRadius) {
        _errorMessage =
            'Outside allowed area (${_distanceMeters?.round() ?? '--'}m / ${args.session!.allowedRadius.round()}m).';
        notifyListeners();
        return null;
      }
    }

    _isSubmitting = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final List<QuizQuestionAnswer> orderedAnswers = _canonicalQuestions
          .map((QuizQuestion q) => answerFor(q))
          .toList(growable: false);

      final QuizSubmission submission;
      if (args.isPreviewMode) {
        submission = buildEvaluatedSubmission(
          submissionId: 'preview_${args.student.uid}',
          quiz: activeQuiz,
          questions: _canonicalQuestions,
          student: args.student,
          questionAnswers: orderedAnswers,
        );
      } else {
        submission = await _quizRepository.submitQuizAnswers(
          quiz: activeQuiz,
          questions: _canonicalQuestions,
          student: args.student,
          questionAnswers: orderedAnswers,
        );

        if (args.session != null && _studentLocation != null) {
          await _attendanceRepository.submitAttendanceRecord(
            session: args.session!,
            student: args.student,
            studentLocation: _studentLocation!.coordinates,
            quizScore: submission.score,
            quizTotal: submission.totalQuestions,
          );
        }
      }

      _countdownTimer?.cancel();
      _isSubmitting = false;
      notifyListeners();

      return QuizResultArgs(
        classSummary: args.classSummary,
        quiz: activeQuiz,
        questions: _canonicalQuestions,
        submission: submission,
        distanceMeters: _distanceMeters,
        isPreviewMode: args.isPreviewMode,
      );
    } catch (_) {
      _errorMessage = 'Unable to submit quiz right now. Check connection and try again.';
      _isSubmitting = false;
      notifyListeners();
      return null;
    }
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }
}
