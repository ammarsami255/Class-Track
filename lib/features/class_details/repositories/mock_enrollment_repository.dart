import 'dart:async';

import '../../../core/services/mock_classtrack_store.dart';
import '../../authentication/models/auth_user.dart';
import '../../teacher_classes/models/class_summary.dart';
import '../models/enrolled_student.dart';
import 'enrollment_repository.dart';

/// In-memory [EnrollmentRepository] backed by [MockClassTrackStore] for unit/widget tests.
class MockEnrollmentRepository implements EnrollmentRepository {
  final MockClassTrackStore _store;
  final Duration simulatedLatency;
  final StreamController<void> _updates = StreamController<void>.broadcast();

  MockEnrollmentRepository(
    this._store, {
    this.simulatedLatency = const Duration(milliseconds: 120),
  });

  @override
  Stream<List<EnrolledStudent>> watchClassEnrollments({
    required String classId,
    required String teacherId,
  }) async* {
    yield await fetchClassEnrollments(
      classId: classId,
      teacherId: teacherId,
    );
    await for (final _ in _updates.stream) {
      yield await fetchClassEnrollments(
        classId: classId,
        teacherId: teacherId,
      );
    }
  }

  @override
  Future<List<EnrolledStudent>> fetchClassEnrollments({
    required String classId,
    required String teacherId,
  }) async {
    if (simulatedLatency > Duration.zero) {
      await Future<void>.delayed(simulatedLatency);
    }
    return _store.rosterByClassId[classId] ?? const <EnrolledStudent>[];
  }

  @override
  Future<List<String>> fetchStudentEnrolledClassIds(String studentId) async {
    final List<EnrolledStudent> enrollments =
        await fetchStudentEnrollments(studentId);
    return enrollments
        .map((EnrolledStudent item) => item.classId)
        .toList(growable: false);
  }

  @override
  Future<List<EnrolledStudent>> fetchStudentEnrollments(
    String studentId,
  ) async {
    if (simulatedLatency > Duration.zero) {
      await Future<void>.delayed(simulatedLatency);
    }
    final List<EnrolledStudent> result = <EnrolledStudent>[];
    _store.rosterByClassId.forEach((String classId, List<EnrolledStudent> list) {
      for (final EnrolledStudent entry in list) {
        if (entry.status == EnrollmentStatus.active &&
            (entry.id == studentId || entry.id == '${classId}_$studentId')) {
          result.add(
            entry.classId.isEmpty
                ? EnrolledStudent(
                    id: entry.id,
                    classId: classId,
                    fullName: entry.fullName,
                    studentId: entry.studentId,
                    attendancePercent: entry.attendancePercent,
                    status: entry.status,
                    enrolledAt: entry.enrolledAt,
                  )
                : entry,
          );
        }
      }
    });
    return result;
  }

  @override
  Stream<List<EnrolledStudent>> watchStudentEnrollments(
    String studentId,
  ) async* {
    yield await fetchStudentEnrollments(studentId);
    await for (final _ in _updates.stream) {
      yield await fetchStudentEnrollments(studentId);
    }
  }

  @override
  Future<EnrolledStudent> joinClassByCode({
    required AuthUser student,
    required String joinCode,
  }) async {
    final String normalized = joinCode.trim().toUpperCase();
    if (normalized.isEmpty) {
      throw ArgumentError('Join code is required.');
    }
    final int classIdx = _store.classes.indexWhere(
      (ClassSummary c) => c.joinCode.toUpperCase() == normalized && c.isActive,
    );
    if (classIdx == -1) {
      throw StateError('No active class found for join code $normalized.');
    }

    final ClassSummary target = _store.classes[classIdx];
    final String enrollmentId = '${target.id}_${student.uid}';
    final List<EnrolledStudent> roster = List<EnrolledStudent>.from(
      _store.rosterByClassId[target.id] ?? const <EnrolledStudent>[],
    );
    if (roster.any(
      (EnrolledStudent s) => s.id == enrollmentId || s.id == student.uid,
    )) {
      throw StateError('You are already enrolled in this class.');
    }

    final EnrolledStudent created = EnrolledStudent(
      id: enrollmentId,
      classId: target.id,
      fullName: student.fullName,
      studentId: student.academicId,
      attendancePercent: 100,
      status: EnrollmentStatus.active,
      enrolledAt: DateTime.now(),
    );
    roster.insert(0, created);
    _store.rosterByClassId[target.id] = roster;
    _store.classes[classIdx] = target.copyWith(
      enrolledCount: target.enrolledCount + 1,
    );
    _updates.add(null);
    return created;
  }
}
