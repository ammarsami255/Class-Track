import '../../authentication/models/auth_user.dart';
import '../models/enrolled_student.dart';

/// Repository contract for managing class enrollments (`enrollments/{classId}_{studentId}`).
abstract interface class EnrollmentRepository {
  Stream<List<EnrolledStudent>> watchClassEnrollments({
    required String classId,
    required String teacherId,
  });

  Future<List<EnrolledStudent>> fetchClassEnrollments({
    required String classId,
    required String teacherId,
  });

  Future<List<String>> fetchStudentEnrolledClassIds(String studentId);

  Future<List<EnrolledStudent>> fetchStudentEnrollments(String studentId);

  Stream<List<EnrolledStudent>> watchStudentEnrollments(String studentId);

  Future<EnrolledStudent> joinClassByCode({
    required AuthUser student,
    required String joinCode,
  });
}
