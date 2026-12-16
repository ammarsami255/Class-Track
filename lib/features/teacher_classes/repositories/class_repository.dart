import '../../authentication/models/auth_user.dart';
import '../models/class_summary.dart';

/// Repository contract for managing Firestore `classes` and `join_codes`.
abstract interface class ClassRepository {
  Stream<List<ClassSummary>> watchTeacherClasses(String teacherId);

  Future<List<ClassSummary>> fetchTeacherClasses(String teacherId);

  Stream<ClassSummary?> watchClassById(String classId);

  Future<ClassSummary?> getClassById(String classId);

  Future<ClassSummary?> findClassByJoinCode(String joinCode);

  Future<ClassSummary> createClass({
    required AuthUser teacher,
    required String courseCode,
    required String courseName,
    required String section,
  });
}
