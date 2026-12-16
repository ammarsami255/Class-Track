import '../../attendance/models/attendance_record.dart';
import '../../attendance/models/attendance_session.dart';
import '../../authentication/models/auth_user.dart';
import '../../class_details/models/enrolled_student.dart';
import '../../quiz/models/quiz.dart';
import '../../quiz/models/quiz_submission.dart';
import '../../teacher_classes/models/class_summary.dart';

/// Filter options shared by Teacher Session History (Screen 14)
/// and Student Class History (Screen 15).
enum ClassHistoryFilter { all, quiz, punchIn }

/// Formats a [DateTime] in local time as `MMM dd, yyyy` (e.g., `Dec 14, 2026`).
String formatHistoryDate(DateTime dateTime) {
  const List<String> months = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final DateTime local = dateTime.toLocal();
  final String month = months[local.month - 1];
  final String day = local.day.toString().padLeft(2, '0');
  return '$month $day, ${local.year}';
}

/// Formats a [DateTime] in local time as `HH:mm`.
String formatHistoryTimeHm(DateTime dateTime) {
  final DateTime local = dateTime.toLocal();
  final String hh = local.hour.toString().padLeft(2, '0');
  final String mm = local.minute.toString().padLeft(2, '0');
  return '$hh:$mm';
}

/// Formats a [DateTime] in local time as `HH:mm:ss`.
String formatHistoryTimeHms(DateTime dateTime) {
  final DateTime local = dateTime.toLocal();
  final String hh = local.hour.toString().padLeft(2, '0');
  final String mm = local.minute.toString().padLeft(2, '0');
  final String ss = local.second.toString().padLeft(2, '0');
  return '$hh:$mm:$ss';
}

/// Navigation arguments opening Feature 14 ([TeacherClassHistoryScreen]).
class TeacherClassHistoryArgs {
  final ClassSummary classSummary;
  final List<EnrolledStudent> enrolledRoster;
  final AuthUser? teacher;

  const TeacherClassHistoryArgs({
    required this.classSummary,
    this.enrolledRoster = const <EnrolledStudent>[],
    this.teacher,
  });
}

/// Single student row displayed in the expanded breakdown of Screen 14.
class TeacherSessionStudentBreakdown {
  final String studentName;
  final String studentAcademicId;
  final AttendanceRecordStatus status;
  final String detailLabel;

  const TeacherSessionStudentBreakdown({
    required this.studentName,
    required this.studentAcademicId,
    required this.status,
    required this.detailLabel,
  });
}

/// Aggregated summary & expandable breakdown for one session on Screen 14.
class TeacherSessionHistoryItem {
  final AttendanceSession session;
  final Quiz? quiz;
  final String title;
  final int presentCount;
  final int rejectedCount;
  final int absentCount;
  final int attendancePercent;
  final double? averageQuizEarnedMarks;
  final double? quizMaxMarks;
  final List<TeacherSessionStudentBreakdown> studentBreakdowns;

  const TeacherSessionHistoryItem({
    required this.session,
    this.quiz,
    required this.title,
    required this.presentCount,
    required this.rejectedCount,
    required this.absentCount,
    required this.attendancePercent,
    this.averageQuizEarnedMarks,
    this.quizMaxMarks,
    required this.studentBreakdowns,
  });

  bool get isQuizMode =>
      session.mode == AttendanceSessionMode.locationRestrictedQuiz;

  String get metadataLabel =>
      '${formatHistoryDate(session.startTime)} · '
      '${formatHistoryTimeHm(session.startTime)} · '
      '${session.allowedRadius.round()}m radius';

  String get countsSummaryLabel =>
      '$presentCount Present · $rejectedCount Rejected · $absentCount Absent';

  String get rightSummaryLabel {
    if (isQuizMode) {
      if (averageQuizEarnedMarks != null && quizMaxMarks != null) {
        return 'Avg ${formatQuizMarks(averageQuizEarnedMarks!)}/'
            '${formatQuizMarks(quizMaxMarks!)}';
      }
      if (session.isActiveNow) {
        return 'Quiz live';
      }
      return 'No quiz scores';
    }
    return '$attendancePercent%';
  }
}

/// Navigation arguments opening Feature 15 ([StudentClassHistoryScreen]).
class StudentClassHistoryArgs {
  final ClassSummary classSummary;
  final AuthUser student;

  const StudentClassHistoryArgs({
    required this.classSummary,
    required this.student,
  });
}

/// Single historical session entry for a student on Screen 15.
class StudentSessionHistoryItem {
  final AttendanceSession session;
  final Quiz? quiz;
  final AttendanceRecord? record;
  final QuizSubmission? submission;
  final String title;
  final AttendanceRecordStatus? effectiveStatus;

  const StudentSessionHistoryItem({
    required this.session,
    this.quiz,
    this.record,
    this.submission,
    required this.title,
    required this.effectiveStatus,
  });

  bool get isQuizMode =>
      session.mode == AttendanceSessionMode.locationRestrictedQuiz;

  bool get hasSubmittedQuiz => isQuizMode && submission != null;

  bool get isOngoingWithoutCheckIn =>
      record == null && session.isActiveNow;

  String get subtitleLabel {
    if (record != null) {
      return '${formatHistoryDate(record!.timestamp)} · '
          '${formatHistoryTimeHms(record!.timestamp)} · '
          '${record!.distance.round()}m';
    }
    if (session.isActiveNow) {
      return '${formatHistoryDate(session.startTime)} · '
          '${formatHistoryTimeHm(session.startTime)} · Session open';
    }
    return '${formatHistoryDate(session.startTime)} · '
        '${formatHistoryTimeHm(session.startTime)} · No check-in';
  }

  String get badgeLabel {
    if (isOngoingWithoutCheckIn) return 'ACTIVE';
    return switch (effectiveStatus) {
      AttendanceRecordStatus.present => 'PRESENT',
      AttendanceRecordStatus.rejected => 'REJECTED',
      AttendanceRecordStatus.absent || null => 'ABSENT',
    };
  }
}
