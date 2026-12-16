import '../../attendance/models/attendance_session.dart';
import '../../teacher_classes/models/class_summary.dart';

/// Combined student class item pairing enrolled class metadata, attendance %,
/// and an optional real-time active [AttendanceSession].
class StudentEnrolledClassItem {
  final ClassSummary summary;
  final int attendancePercent;
  final AttendanceSession? activeSession;

  const StudentEnrolledClassItem({
    required this.summary,
    required this.attendancePercent,
    this.activeSession,
  });

  bool get isSessionActive {
    if (activeSession != null) {
      return activeSession!.isActiveNow;
    }
    return summary.isSessionCurrentlyActive;
  }

  String? get formattedRemainingTime {
    if (!isSessionActive) return null;
    if (activeSession != null) {
      final int ms = activeSession!.expiryTime
          .difference(DateTime.now())
          .inMilliseconds;
      final int secs = ms <= 0 ? 0 : (ms + 999) ~/ 1000;
      final int m = secs ~/ 60;
      final int s = secs % 60;
      return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    }
    return summary.formattedRemainingTime;
  }

  String get sessionModeAndRadiusLabel {
    if (activeSession == null) return 'Active Session';
    final int modeNum =
        activeSession!.mode == AttendanceSessionMode.locationPunchIn ? 1 : 2;
    return 'Mode $modeNum · ${activeSession!.allowedRadius.round()}m';
  }
}
