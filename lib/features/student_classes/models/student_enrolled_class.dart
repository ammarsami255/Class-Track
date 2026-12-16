import '../../attendance/models/attendance_session.dart';
import '../../class_details/models/enrolled_student.dart';
import '../../teacher_classes/models/class_summary.dart';

/// Combined view model item pairing a student's enrollment with live class and active session data.
class StudentEnrolledClass {
  final ClassSummary classSummary;
  final EnrolledStudent enrollment;
  final AttendanceSession? activeSession;

  const StudentEnrolledClass({
    required this.classSummary,
    required this.enrollment,
    this.activeSession,
  });

  /// Returns `true` while an active attendance session has not expired or been closed.
  bool get isSessionActive {
    if (activeSession != null) {
      return activeSession!.isActiveNow;
    }
    return classSummary.isSessionCurrentlyActive;
  }

  /// Effective countdown expiration timestamp when an active session is running.
  DateTime? get countdownExpiry =>
      activeSession?.expiryTime ?? classSummary.activeSessionExpiry;

  /// Formats active session remaining time as `MM:SS`, or `null` when idle/expired.
  String? get formattedRemainingTime {
    if (!isSessionActive) return null;
    if (activeSession != null) {
      final Duration diff = activeSession!.expiryTime.difference(DateTime.now());
      final int totalSeconds = diff.inMilliseconds <= 0
          ? 0
          : (diff.inMilliseconds + 999) ~/ 1000;
      final int minutes = totalSeconds ~/ 60;
      final int seconds = totalSeconds % 60;
      return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }
    return classSummary.formattedRemainingTime;
  }

  /// Displays `"Instructor · Section"` cleanly even if one part is blank.
  String get instructorAndSectionLabel {
    final String teacher = classSummary.teacherName.trim();
    final String section = classSummary.section.trim();
    if (teacher.isNotEmpty && section.isNotEmpty) {
      return '$teacher · $section';
    }
    if (teacher.isNotEmpty) return teacher;
    if (section.isNotEmpty) return section;
    return 'Join Code: ${classSummary.joinCode}';
  }

  /// Displays mode & radius metadata (e.g. `Mode 1 · 25m` or `Mode 2 · 50m`).
  String get sessionModeAndRadiusLabel {
    final AttendanceSession? session = activeSession;
    if (session == null) return 'Live session';
    final String modeLabel =
        session.mode == AttendanceSessionMode.locationRestrictedQuiz
        ? 'Mode 2'
        : 'Mode 1';
    return '$modeLabel · ${session.allowedRadius.round()}m';
  }
}
