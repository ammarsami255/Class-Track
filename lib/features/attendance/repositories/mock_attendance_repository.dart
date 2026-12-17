import 'dart:async';

import '../../../core/services/mock_classtrack_store.dart';
import '../../authentication/models/auth_user.dart';
import '../../teacher_classes/models/class_summary.dart';
import '../models/attendance_record.dart';
import '../models/attendance_session.dart';
import '../models/geo_point_data.dart';
import 'attendance_repository.dart';

/// In-memory [AttendanceRepository] for offline unit/widget testing.
class MockAttendanceRepository implements AttendanceRepository {
  final MockClassTrackStore? _store;

  MockAttendanceRepository([this._store]);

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
    if (_store != null) {
      final int idx = _store.classes.indexWhere(
        (ClassSummary c) => c.id == classId,
      );
      if (idx != -1) {
        _store.classes[idx] = _store.classes[idx].copyWith(
          hasActiveSession: true,
          activeSessionId: session.sessionId,
          activeSessionExpiry: session.expiryTime,
        );
        _store.notifyChanged();
      }
    }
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
    if (_store != null) {
      final int idx = _store.classes.indexWhere(
        (ClassSummary c) => c.id == classId,
      );
      if (idx != -1) {
        _store.classes[idx] = _store.classes[idx].copyWith(
          hasActiveSession: false,
        );
        _store.notifyChanged();
      }
    }
    _updates.add(null);
  }

  /// Seeds a session directly into memory for offline history tests.
  void seedSession(AttendanceSession session) {
    _sessions[session.sessionId] = session;
    _updates.add(null);
  }

  /// Seeds an attendance record directly into memory for offline history tests.
  void seedRecord(AttendanceRecord record) {
    final List<AttendanceRecord> current = List<AttendanceRecord>.from(
      _recordsBySession[record.sessionId] ?? const <AttendanceRecord>[],
    );
    current.removeWhere((AttendanceRecord r) => r.recordId == record.recordId);
    current.add(record);
    current.sort(
      (AttendanceRecord a, AttendanceRecord b) =>
          b.timestamp.compareTo(a.timestamp),
    );
    _recordsBySession[record.sessionId] = current;
    _updates.add(null);
  }

  @override
  Future<AttendanceSession?> getSession(String sessionId) async {
    return _sessions[sessionId];
  }

  @override
  Future<List<AttendanceSession>> fetchClassSessions({
    required String classId,
    required String teacherId,
  }) async {
    final List<AttendanceSession> list = _sessions.values
        .where(
          (AttendanceSession s) =>
              s.classId == classId && s.teacherId == teacherId,
        )
        .toList();
    list.sort(
      (AttendanceSession a, AttendanceSession b) =>
          b.startTime.compareTo(a.startTime),
    );
    return List<AttendanceSession>.unmodifiable(list);
  }

  @override
  Stream<AttendanceSession?> watchSession(String sessionId) {
    return Stream<AttendanceSession?>.multi((
      MultiStreamController<AttendanceSession?> controller,
    ) {
      final StreamSubscription<void> sub = _updates.stream.listen((_) {
        if (!controller.isClosed) {
          controller.add(_sessions[sessionId]);
        }
      });
      controller.onCancel = sub.cancel;
      controller.add(_sessions[sessionId]);
    });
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
  Future<List<AttendanceRecord>> fetchSessionAttendanceRecords({
    required String sessionId,
    required String teacherId,
  }) async {
    final List<AttendanceRecord> list =
        (_recordsBySession[sessionId] ?? const <AttendanceRecord>[])
            .where((AttendanceRecord r) => r.teacherId == teacherId)
            .toList();
    list.sort(
      (AttendanceRecord a, AttendanceRecord b) =>
          b.timestamp.compareTo(a.timestamp),
    );
    return List<AttendanceRecord>.unmodifiable(list);
  }

  @override
  Future<List<AttendanceRecord>> fetchStudentClassAttendanceRecords({
    required String classId,
    required String studentId,
  }) async {
    final List<AttendanceRecord> list = _recordsBySession.values
        .expand((List<AttendanceRecord> records) => records)
        .where(
          (AttendanceRecord r) =>
              r.classId == classId && r.studentId == studentId,
        )
        .toList();
    list.sort(
      (AttendanceRecord a, AttendanceRecord b) =>
          b.timestamp.compareTo(a.timestamp),
    );
    return List<AttendanceRecord>.unmodifiable(list);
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

  @override
  Future<void> updateStudentQuizScore({
    required String sessionId,
    required String studentId,
    required int quizScore,
    required int quizTotal,
  }) async {
    final String recordId = '${sessionId}_$studentId';
    final List<AttendanceRecord> current = List<AttendanceRecord>.from(
      _recordsBySession[sessionId] ?? const <AttendanceRecord>[],
    );
    final int idx = current.indexWhere(
      (AttendanceRecord r) => r.recordId == recordId,
    );
    if (idx < 0) return;
    final AttendanceRecord existing = current[idx];
    current[idx] = AttendanceRecord(
      recordId: existing.recordId,
      sessionId: existing.sessionId,
      classId: existing.classId,
      teacherId: existing.teacherId,
      studentId: existing.studentId,
      studentName: existing.studentName,
      studentAcademicId: existing.studentAcademicId,
      timestamp: existing.timestamp,
      studentLocation: existing.studentLocation,
      distance: existing.distance,
      status: existing.status,
      quizScore: quizScore,
      quizTotal: quizTotal,
    );
    _recordsBySession[sessionId] = current;
    _updates.add(null);
  }
}
