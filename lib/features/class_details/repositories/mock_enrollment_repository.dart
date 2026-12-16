import '../../../core/services/mock_classtrack_store.dart';
import '../../authentication/models/auth_user.dart';
import '../../teacher_classes/models/class_summary.dart';
import '../models/enrolled_student.dart';
import 'enrollment_repository.dart';

/// In-memory [EnrollmentRepository] backed by [MockClassTrackStore] for unit/widget tests.
class MockEnrollmentRepository implements EnrollmentRepository {
  final MockClassTrackStore _store;
  final Duration simulatedLatency;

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
    final List<String> result = <String>[];
    _store.rosterByClassId.forEach((String classId, List<EnrolledStudent> list) {
      if (list.any((EnrolledStudent s) => s.id == studentId)) {
        result.add(classId);
      }
    });
    return result;
  }

  @override
  Future<EnrolledStudent> joinClassByCode({
    required AuthUser student,
    required String joinCode,
  }) async {
    final String normalized = joinCode.trim().toUpperCase();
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
    if (roster.any((EnrolledStudent s) => s.id == enrollmentId)) {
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
    return created;
  }
}
