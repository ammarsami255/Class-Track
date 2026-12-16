import 'package:flutter/foundation.dart';

import '../../attendance/models/attendance_record.dart';
import '../../attendance/models/attendance_session.dart';
import '../../attendance/repositories/attendance_repository.dart';
import '../../class_details/models/enrolled_student.dart';
import '../../class_details/repositories/enrollment_repository.dart';
import '../../quiz/models/quiz.dart';
import '../../quiz/models/quiz_submission.dart';
import '../../quiz/repositories/quiz_repository.dart';
import '../models/class_history_models.dart';

/// ViewModel powering Feature 14 — Teacher Class History (`14_teacher_class_history`).
class TeacherClassHistoryViewModel extends ChangeNotifier {
  final AttendanceRepository _attendanceRepository;
  final QuizRepository _quizRepository;
  final EnrollmentRepository _enrollmentRepository;

  TeacherClassHistoryViewModel(
    this._attendanceRepository,
    this._quizRepository,
    this._enrollmentRepository,
  );

  TeacherClassHistoryArgs? _args;
  List<TeacherSessionHistoryItem> _allSessions =
      const <TeacherSessionHistoryItem>[];
  ClassHistoryFilter _filter = ClassHistoryFilter.all;
  final Set<String> _expandedSessionIds = <String>{};

  bool _isLoading = false;
  String? _errorMessage;

  TeacherClassHistoryArgs? get args => _args;
  ClassHistoryFilter get filter => _filter;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  int get totalSessionsCount => _allSessions.length;
  int get quizSessionsCount =>
      _allSessions.where((TeacherSessionHistoryItem s) => s.isQuizMode).length;
  int get punchInSessionsCount =>
      _allSessions.where((TeacherSessionHistoryItem s) => !s.isQuizMode).length;

  List<TeacherSessionHistoryItem> get filteredSessions {
    return switch (_filter) {
      ClassHistoryFilter.all => _allSessions,
      ClassHistoryFilter.quiz => _allSessions
          .where((TeacherSessionHistoryItem s) => s.isQuizMode)
          .toList(growable: false),
      ClassHistoryFilter.punchIn => _allSessions
          .where((TeacherSessionHistoryItem s) => !s.isQuizMode)
          .toList(growable: false),
    };
  }

  /// Overall attendance rate across all historical/recorded sessions.
  int? get overallAttendancePercent {
    if (_allSessions.isEmpty) return null;
    int totalPresent = 0;
    int totalExpected = 0;
    for (final TeacherSessionHistoryItem item in _allSessions) {
      totalPresent += item.presentCount;
      totalExpected += item.presentCount + item.rejectedCount + item.absentCount;
    }
    if (totalExpected <= 0) return null;
    return ((totalPresent / totalExpected) * 100).round();
  }

  String get overallAttendanceLabel {
    final int? pct = overallAttendancePercent;
    return pct == null ? '—' : '$pct%';
  }

  /// Class-wide quiz average label across all Mode 2 submissions.
  String get overallQuizAvgLabel {
    final List<TeacherSessionHistoryItem> withQuizScores = _allSessions
        .where(
          (TeacherSessionHistoryItem s) =>
              s.averageQuizEarnedMarks != null && s.quizMaxMarks != null,
        )
        .toList(growable: false);
    if (withQuizScores.isEmpty) return '—';

    final double firstMax = withQuizScores.first.quizMaxMarks!;
    final bool sameScale = withQuizScores.every(
      (TeacherSessionHistoryItem s) =>
          (s.quizMaxMarks! - firstMax).abs() < 0.001,
    );

    if (sameScale && firstMax > 0) {
      final double avgEarned =
          withQuizScores.fold<double>(
            0.0,
            (double sum, TeacherSessionHistoryItem s) =>
                sum + s.averageQuizEarnedMarks!,
          ) /
          withQuizScores.length;
      return '${formatQuizMarks(avgEarned)} / ${formatQuizMarks(firstMax)}';
    }

    final double avgPct =
        withQuizScores.fold<double>(
          0.0,
          (double sum, TeacherSessionHistoryItem s) =>
              sum + ((s.averageQuizEarnedMarks! / s.quizMaxMarks!) * 100.0),
        ) /
        withQuizScores.length;
    return '${avgPct.round()}%';
  }

  bool isSessionExpanded(String sessionId) =>
      _expandedSessionIds.contains(sessionId);

  Future<void> loadHistory(TeacherClassHistoryArgs args) async {
    _args = args;
    _isLoading = true;
    _errorMessage = null;
    _expandedSessionIds.clear();
    notifyListeners();

    try {
      final String classId = args.classSummary.id;
      final String teacherId = args.classSummary.teacherId;

      final List<EnrolledStudent> roster = args.enrolledRoster.isNotEmpty
          ? args.enrolledRoster
          : await _enrollmentRepository.fetchClassEnrollments(
              classId: classId,
              teacherId: teacherId,
            );

      final List<AttendanceSession> sessions = await _attendanceRepository
          .fetchClassSessions(classId: classId, teacherId: teacherId);

      final List<TeacherSessionHistoryItem> items = await Future.wait(
        sessions.map((AttendanceSession session) async {
          final List<AttendanceRecord> records = await _attendanceRepository
              .fetchSessionAttendanceRecords(
                sessionId: session.sessionId,
                teacherId: teacherId,
              );

          Quiz? quiz;
          List<QuizSubmission> submissions = const <QuizSubmission>[];
          if (session.mode == AttendanceSessionMode.locationRestrictedQuiz) {
            final Future<Quiz?> quizFuture =
                session.quizId != null && session.quizId!.isNotEmpty
                ? _quizRepository.getQuiz(session.quizId!)
                : Future<Quiz?>.value(null);
            final Future<List<QuizSubmission>> subFuture = _quizRepository
                .fetchSessionQuizSubmissions(
                  sessionId: session.sessionId,
                  teacherId: teacherId,
                );
            final List<Object?> results = await Future.wait<Object?>(<Future<Object?>>[
              quizFuture,
              subFuture,
            ]);
            quiz = results[0] as Quiz?;
            submissions = results[1] as List<QuizSubmission>;
          }

          return _buildSessionItem(
            session: session,
            quiz: quiz,
            records: records,
            submissions: submissions,
            roster: roster,
          );
        }),
      );

      _allSessions = List<TeacherSessionHistoryItem>.unmodifiable(items);
      if (_allSessions.isNotEmpty) {
        _expandedSessionIds.add(_allSessions.first.session.sessionId);
      }
      _isLoading = false;
      notifyListeners();
    } catch (_) {
      _errorMessage = 'Unable to load class session history right now.';
      _allSessions = const <TeacherSessionHistoryItem>[];
      _isLoading = false;
      notifyListeners();
    }
  }

  TeacherSessionHistoryItem _buildSessionItem({
    required AttendanceSession session,
    required Quiz? quiz,
    required List<AttendanceRecord> records,
    required List<QuizSubmission> submissions,
    required List<EnrolledStudent> roster,
  }) {
    final bool isQuiz =
        session.mode == AttendanceSessionMode.locationRestrictedQuiz;
    final String title = isQuiz
        ? ((quiz != null && quiz.title.trim().isNotEmpty)
              ? quiz.title
              : 'Location Quiz Session')
        : 'Location Punch-In';

    final int presentCount = records
        .where((AttendanceRecord r) => r.status == AttendanceRecordStatus.present)
        .length;
    final int rejectedCount = records
        .where(
          (AttendanceRecord r) => r.status == AttendanceRecordStatus.rejected,
        )
        .length;

    final List<AttendanceRecord> checkedInRecords = records
        .where((AttendanceRecord r) => r.status != AttendanceRecordStatus.absent)
        .toList(growable: false);
    final Set<String> checkedInIds = checkedInRecords
        .map((AttendanceRecord r) => r.studentId)
        .toSet();

    final List<EnrolledStudent> missingStudents = roster
        .where(
          (EnrolledStudent s) =>
              !checkedInIds.any((String uid) => s.matchesUid(uid)),
        )
        .toList(growable: false);

    final List<AttendanceRecord> explicitAbsentRecords = records
        .where((AttendanceRecord r) => r.status == AttendanceRecordStatus.absent)
        .toList(growable: false);

    final int absentCount = missingStudents.isNotEmpty
        ? missingStudents.length
        : explicitAbsentRecords.length;

    final int denom = presentCount + rejectedCount + absentCount;
    final int attendancePercent =
        denom <= 0 ? 0 : ((presentCount / denom) * 100).round();

    double? averageQuizEarnedMarks;
    double? quizMaxMarks;
    if (isQuiz && !session.isActiveNow && submissions.isNotEmpty) {
      final double totalEarned = submissions.fold<double>(
        0.0,
        (double sum, QuizSubmission s) => sum + s.earnedMarks,
      );
      averageQuizEarnedMarks = totalEarned / submissions.length;
      if (quiz != null && quiz.totalMarks > 0) {
        quizMaxMarks = quiz.totalMarks;
      } else if (submissions.first.totalMarks > 0) {
        quizMaxMarks = submissions.first.totalMarks;
      } else {
        quizMaxMarks = 5.0;
      }
    }

    final Map<String, QuizSubmission> submissionsByStudent =
        <String, QuizSubmission>{
          for (final QuizSubmission s in submissions) s.studentId: s,
        };

    final List<TeacherSessionStudentBreakdown> breakdowns =
        <TeacherSessionStudentBreakdown>[];

    for (final AttendanceRecord record in checkedInRecords) {
      final QuizSubmission? sub = submissionsByStudent[record.studentId];
      final String detailLabel;
      if (record.status == AttendanceRecordStatus.rejected) {
        detailLabel = '${record.distance.round()}m · REJECTED';
      } else if (isQuiz && sub != null && !session.isActiveNow) {
        detailLabel =
            '${formatQuizMarks(sub.earnedMarks)}/${formatQuizMarks(sub.totalMarks)} · PRESENT';
      } else {
        detailLabel = '${record.distance.round()}m · PRESENT';
      }
      breakdowns.add(
        TeacherSessionStudentBreakdown(
          studentName: record.studentName,
          studentAcademicId: record.studentAcademicId,
          status: record.status,
          detailLabel: detailLabel,
        ),
      );
    }

    if (missingStudents.isNotEmpty) {
      for (final EnrolledStudent absentStudent in missingStudents) {
        breakdowns.add(
          TeacherSessionStudentBreakdown(
            studentName: absentStudent.fullName,
            studentAcademicId: absentStudent.studentId,
            status: AttendanceRecordStatus.absent,
            detailLabel: 'No check-in · ABSENT',
          ),
        );
      }
    } else {
      for (final AttendanceRecord absentRecord in explicitAbsentRecords) {
        breakdowns.add(
          TeacherSessionStudentBreakdown(
            studentName: absentRecord.studentName,
            studentAcademicId: absentRecord.studentAcademicId,
            status: AttendanceRecordStatus.absent,
            detailLabel: 'No check-in · ABSENT',
          ),
        );
      }
    }

    return TeacherSessionHistoryItem(
      session: session,
      quiz: quiz,
      title: title,
      presentCount: presentCount,
      rejectedCount: rejectedCount,
      absentCount: absentCount,
      attendancePercent: attendancePercent,
      averageQuizEarnedMarks: averageQuizEarnedMarks,
      quizMaxMarks: quizMaxMarks,
      studentBreakdowns: List<TeacherSessionStudentBreakdown>.unmodifiable(
        breakdowns,
      ),
    );
  }

  void setFilter(ClassHistoryFilter filter) {
    if (_filter == filter) return;
    _filter = filter;
    notifyListeners();
  }

  void toggleSessionExpanded(String sessionId) {
    if (_expandedSessionIds.contains(sessionId)) {
      _expandedSessionIds.remove(sessionId);
    } else {
      _expandedSessionIds.add(sessionId);
    }
    notifyListeners();
  }
}
