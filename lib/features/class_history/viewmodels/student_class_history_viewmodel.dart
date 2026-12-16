import 'package:flutter/foundation.dart';

import '../../attendance/models/attendance_record.dart';
import '../../attendance/models/attendance_session.dart';
import '../../attendance/repositories/attendance_repository.dart';
import '../../quiz/models/quiz.dart';
import '../../quiz/models/quiz_question.dart';
import '../../quiz/models/quiz_submission.dart';
import '../../quiz/repositories/quiz_repository.dart';
import '../../quiz/viewmodels/location_quiz_viewmodel.dart';
import '../models/class_history_models.dart';

/// ViewModel powering Feature 15 — Student Class History (`15_student_class_history`).
class StudentClassHistoryViewModel extends ChangeNotifier {
  final AttendanceRepository _attendanceRepository;
  final QuizRepository _quizRepository;

  StudentClassHistoryViewModel(
    this._attendanceRepository,
    this._quizRepository,
  );

  StudentClassHistoryArgs? _args;
  List<StudentSessionHistoryItem> _allItems =
      const <StudentSessionHistoryItem>[];
  ClassHistoryFilter _filter = ClassHistoryFilter.all;

  bool _isLoading = false;
  String? _errorMessage;
  String? _openingReviewSessionId;

  StudentClassHistoryArgs? get args => _args;
  ClassHistoryFilter get filter => _filter;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  String? get openingReviewSessionId => _openingReviewSessionId;

  int get totalSessionsCount => _allItems.length;
  int get quizSessionsCount =>
      _allItems.where((StudentSessionHistoryItem s) => s.isQuizMode).length;
  int get punchInSessionsCount =>
      _allItems.where((StudentSessionHistoryItem s) => !s.isQuizMode).length;

  List<StudentSessionHistoryItem> get filteredItems {
    return switch (_filter) {
      ClassHistoryFilter.all => _allItems,
      ClassHistoryFilter.quiz => _allItems
          .where((StudentSessionHistoryItem s) => s.isQuizMode)
          .toList(growable: false),
      ClassHistoryFilter.punchIn => _allItems
          .where((StudentSessionHistoryItem s) => !s.isQuizMode)
          .toList(growable: false),
    };
  }

  /// Completed or recorded session count excluding currently open sessions
  /// where the student has not checked in yet.
  int get countableSessionsCount {
    return _allItems
        .where((StudentSessionHistoryItem item) => !item.isOngoingWithoutCheckIn)
        .length;
  }

  int get attendedCount {
    return _allItems
        .where(
          (StudentSessionHistoryItem item) =>
              item.effectiveStatus == AttendanceRecordStatus.present,
        )
        .length;
  }

  int? get attendancePercent {
    final int total = countableSessionsCount;
    if (total <= 0) return null;
    return ((attendedCount / total) * 100).round();
  }

  String get attendanceSummaryLabel {
    final int total = countableSessionsCount;
    if (total <= 0) return '0 / 0 · —';
    final int pct = attendancePercent ?? 0;
    return '$attendedCount / $total · $pct%';
  }

  String get quizAverageSummaryLabel {
    final List<QuizSubmission> submissions = _allItems
        .map((StudentSessionHistoryItem i) => i.submission)
        .whereType<QuizSubmission>()
        .toList(growable: false);
    if (submissions.isEmpty) return '—';

    final double firstMax = submissions.first.totalMarks;
    final bool sameScale = submissions.every(
      (QuizSubmission s) => (s.totalMarks - firstMax).abs() < 0.001,
    );

    final double avgPct =
        submissions.fold<double>(
          0.0,
          (double sum, QuizSubmission s) => sum + s.percentage,
        ) /
        submissions.length;

    if (sameScale && firstMax > 0) {
      final double avgEarned =
          submissions.fold<double>(
            0.0,
            (double sum, QuizSubmission s) => sum + s.earnedMarks,
          ) /
          submissions.length;
      return '${formatQuizMarks(avgEarned)} / ${formatQuizMarks(firstMax)} · '
          '${avgPct.round()}%';
    }
    return '${avgPct.round()}%';
  }

  Future<void> loadHistory(StudentClassHistoryArgs args) async {
    _args = args;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final String classId = args.classSummary.id;
      final String teacherId = args.classSummary.teacherId;
      final String studentId = args.student.uid;

      final List<Object> results = await Future.wait<Object>(<Future<Object>>[
        _attendanceRepository.fetchClassSessions(
          classId: classId,
          teacherId: teacherId,
        ),
        _attendanceRepository.fetchStudentClassAttendanceRecords(
          classId: classId,
          studentId: studentId,
        ),
        _quizRepository.fetchStudentClassSubmissions(
          classId: classId,
          studentId: studentId,
        ),
      ]);

      final List<AttendanceSession> sessions =
          results[0] as List<AttendanceSession>;
      final List<AttendanceRecord> records =
          results[1] as List<AttendanceRecord>;
      final List<QuizSubmission> submissions =
          results[2] as List<QuizSubmission>;

      final Map<String, AttendanceRecord> recordsBySession =
          <String, AttendanceRecord>{
            for (final AttendanceRecord r in records) r.sessionId: r,
          };
      final Map<String, QuizSubmission> submissionsBySession =
          <String, QuizSubmission>{
            for (final QuizSubmission s in submissions) s.sessionId: s,
          };

      final Set<String> quizIds = <String>{
        for (final AttendanceSession s in sessions)
          if (s.quizId != null && s.quizId!.isNotEmpty) s.quizId!,
        for (final QuizSubmission sub in submissions)
          if (sub.quizId.isNotEmpty) sub.quizId,
      };

      final Map<String, Quiz> quizzesById = <String, Quiz>{};
      await Future.wait(
        quizIds.map((String qid) async {
          try {
            final Quiz? quiz = await _quizRepository.getQuiz(qid);
            if (quiz != null) quizzesById[qid] = quiz;
          } catch (_) {
            // Non-fatal: falls back to 'Location Quiz Session'.
          }
        }),
      );

      final List<StudentSessionHistoryItem> items = sessions.map((
        AttendanceSession session,
      ) {
        final AttendanceRecord? record = recordsBySession[session.sessionId];
        final QuizSubmission? submission =
            submissionsBySession[session.sessionId];
        final String? resolvedQuizId =
            (session.quizId != null && session.quizId!.isNotEmpty)
            ? session.quizId
            : submission?.quizId;
        final Quiz? quiz = resolvedQuizId != null
            ? quizzesById[resolvedQuizId]
            : null;
        final bool isQuiz =
            session.mode == AttendanceSessionMode.locationRestrictedQuiz;

        final String title = isQuiz
            ? ((quiz != null && quiz.title.trim().isNotEmpty)
                  ? quiz.title
                  : 'Location Quiz Session')
            : 'Location Punch-In';

        final AttendanceRecordStatus? effectiveStatus = record != null
            ? record.status
            : (session.isActiveNow ? null : AttendanceRecordStatus.absent);

        return StudentSessionHistoryItem(
          session: session,
          quiz: quiz,
          record: record,
          submission: submission,
          title: title,
          effectiveStatus: effectiveStatus,
        );
      }).toList(growable: false);

      _allItems = List<StudentSessionHistoryItem>.unmodifiable(items);
      _isLoading = false;
      notifyListeners();
    } catch (_) {
      _errorMessage = 'Unable to load your class history right now.';
      _allItems = const <StudentSessionHistoryItem>[];
      _isLoading = false;
      notifyListeners();
    }
  }

  void setFilter(ClassHistoryFilter filter) {
    if (_filter == filter) return;
    _filter = filter;
    notifyListeners();
  }

  /// Loads the [Quiz] and [List<QuizQuestion>] needed to open Screen 12 ([QuizResultScreen])
  /// for a completed quiz submission in this student's class history.
  Future<QuizResultArgs?> prepareQuizReview(
    StudentSessionHistoryItem item,
  ) async {
    final QuizSubmission? submission = item.submission;
    final StudentClassHistoryArgs? currentArgs = _args;
    if (submission == null || currentArgs == null) return null;

    _openingReviewSessionId = item.session.sessionId;
    notifyListeners();

    try {
      final Quiz quiz =
          item.quiz ??
          (await _quizRepository.getQuiz(submission.quizId)) ??
          Quiz(
            quizId: submission.quizId,
            sessionId: submission.sessionId,
            classId: submission.classId,
            teacherId: submission.teacherId,
            title: item.title,
            questionCount: submission.totalQuestions,
            totalMarks: submission.totalMarks,
            passingScorePercent: submission.passingScorePercent,
          );

      final List<QuizQuestion> questions = await _quizRepository
          .fetchQuizQuestions(submission.quizId);

      _openingReviewSessionId = null;
      notifyListeners();

      return QuizResultArgs(
        classSummary: currentArgs.classSummary,
        quiz: quiz,
        questions: questions,
        submission: submission,
        distanceMeters: item.record?.distance,
      );
    } catch (_) {
      _openingReviewSessionId = null;
      notifyListeners();
      return null;
    }
  }
}
