import '../../authentication/models/auth_user.dart';
import '../models/attendance_record.dart';
import '../models/attendance_session.dart';
import '../models/geo_point_data.dart';

/// Repository contract for attendance sessions and live student check-in records.
abstract interface class AttendanceRepository {
  Future<AttendanceSession> startSession({
    required String classId,
    required AuthUser teacher,
    required AttendanceSessionMode mode,
    required GeoPointData teacherLocation,
    required double allowedRadius,
    required Duration duration,
    String? quizId,
  });

  Future<void> closeSession({
    required String sessionId,
    required String classId,
  });

  Future<AttendanceSession?> getSession(String sessionId);

  Stream<AttendanceSession?> watchSession(String sessionId);

  Stream<List<AttendanceRecord>> watchSessionAttendanceRecords({
    required String sessionId,
    required String teacherId,
  });

  Future<AttendanceRecord?> getStudentSessionRecord({
    required String sessionId,
    required String studentId,
  });

  Future<AttendanceRecord> submitAttendanceRecord({
    required AttendanceSession session,
    required AuthUser student,
    required GeoPointData studentLocation,
    int? quizScore,
    int? quizTotal,
  });
}
