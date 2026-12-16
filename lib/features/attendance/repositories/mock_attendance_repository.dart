import 'dart:async';

import '../../authentication/models/auth_user.dart';
import '../models/attendance_record.dart';
import '../models/attendance_session.dart';
import '../models/geo_point_data.dart';
import 'attendance_repository.dart';

/// In-memory [AttendanceRepository] for offline unit/widget testing.
class MockAttendanceRepository implements AttendanceRepository {
  final Map<String, AttendanceSession> _sessions =
      <String, AttendanceSession>{};
  final Map<String, List<AttendanceRecord>> _recordsBySession =
      <String, List<AttendanceRecord>>{};
  final StreamController<void> _updates = StreamController<void>.broadcast();

  @override
  Future<AttendanceSession> startSession({
    required String classId,
    required AuthUser teacher,
    required AttendanceSessionMode mode,
    required GeoPointData teacherLocation,
    required double allowedRadius,
    required Duration duration,
    String? quizId,
  }) async {
    final DateTime now = DateTime.now();
    final AttendanceSession session = AttendanceSession(
      sessionId: 'session_${now.microsecondsSinceEpoch}',
      classId: classId,
      teacherId: teacher.uid,
      mode: mode,
      teacherLocation: teacherLocation,
      allowedRadius: allowedRadius,
      startTime: now,
      expiryTime: now.add(duration),
      status: AttendanceSessionStatus.active,
      quizId: quizId,
    );
    _sessions[session.sessionId] = session;
    _updates.add(null);
    return session;
  }

  @override
  Future<void> closeSession({
    required String sessionId,
    required String classId,
  }) async {
    final AttendanceSession? existing = _sessions[sessionId];
    if (existing == null) return;
    _sessions[sessionId] = AttendanceSession(
      sessionId: existing.sessionId,
      classId: existing.classId,
      teacherId: existing.teacherId,
      mode: existing.mode,
      teacherLocation: existing.teacherLocation,
      allowedRadius: existing.allowedRadius,
      startTime: existing.startTime,
      expiryTime: existing.expiryTime,
      status: AttendanceSessionStatus.closed,
      quizId: existing.quizId,
    );
    _updates.add(null);
  }

  @override
  Future<AttendanceSession?> getSession(String sessionId) async {
    return _sessions[sessionId];
  }

  @override
  Stream<AttendanceSession?> watchSession(String sessionId) async* {
    yield _sessions[sessionId];
    await for (final _ in _updates.stream) {
      yield _sessions[sessionId];
    }
  }

  @override
  Stream<List<AttendanceRecord>> watchSessionAttendanceRecords({
    required String sessionId,
    required String teacherId,
  }) async* {
    yield List<AttendanceRecord>.unmodifiable(
      _recordsBySession[sessionId] ?? const <AttendanceRecord>[],
    );
    await for (final _ in _updates.stream) {
      yield List<AttendanceRecord>.unmodifiable(
        _recordsBySession[sessionId] ?? const <AttendanceRecord>[],
      );
    }
  }

  @override
  Future<AttendanceRecord?> getStudentSessionRecord({
    required String sessionId,
    required String studentId,
  }) async {
    final String recordId = '${sessionId}_$studentId';
    for (final AttendanceRecord r
        in _recordsBySession[sessionId] ?? const <AttendanceRecord>[]) {
      if (r.recordId == recordId) return r;
    }
    return null;
  }

  @override
  Future<AttendanceRecord> submitAttendanceRecord({
    required AttendanceSession session,
    required AuthUser student,
    required GeoPointData studentLocation,
    int? quizScore,
    int? quizTotal,
  }) async {
    final String recordId = '${session.sessionId}_${student.uid}';
    final List<AttendanceRecord> current = List<AttendanceRecord>.from(
      _recordsBySession[session.sessionId] ?? const <AttendanceRecord>[],
    );
    if (current.any((AttendanceRecord r) => r.recordId == recordId)) {
      throw StateError('Duplicate attendance submission for session.');
    }

    final double distance =
        session.teacherLocation.distanceMetersTo(studentLocation);
    final AttendanceRecordStatus status = distance <= session.allowedRadius
        ? AttendanceRecordStatus.present
        : AttendanceRecordStatus.rejected;

    final AttendanceRecord record = AttendanceRecord(
      recordId: recordId,
      sessionId: session.sessionId,
      classId: session.classId,
      teacherId: session.teacherId,
      studentId: student.uid,
      studentName: student.fullName,
      studentAcademicId: student.academicId,
      timestamp: DateTime.now(),
      studentLocation: studentLocation,
      distance: distance,
      status: status,
      quizScore: quizScore,
      quizTotal: quizTotal,
    );
    current.insert(0, record);
    _recordsBySession[session.sessionId] = current;
    _updates.add(null);
    return record;
  }
}
