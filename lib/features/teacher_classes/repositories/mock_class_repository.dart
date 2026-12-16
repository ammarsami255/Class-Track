import '../../../core/services/mock_classtrack_store.dart';
import '../../authentication/models/auth_user.dart';
import '../models/class_summary.dart';
import 'class_repository.dart';

/// In-memory [ClassRepository] backed by [MockClassTrackStore] for unit/widget tests.
class MockClassRepository implements ClassRepository {
  final MockClassTrackStore _store;
  final Duration simulatedLatency;

  MockClassRepository(
    this._store, {
    this.simulatedLatency = const Duration(milliseconds: 160),
  });

  @override
  Stream<List<ClassSummary>> watchTeacherClasses(String teacherId) async* {
    yield await fetchTeacherClasses(teacherId);
    await for (final _ in _store.updates.stream) {
      yield await fetchTeacherClasses(teacherId);
    }
  }

  @override
  Future<List<ClassSummary>> fetchTeacherClasses(String teacherId) async {
    if (simulatedLatency > Duration.zero) {
      await Future<void>.delayed(simulatedLatency);
    }
    return _store.classes
        .where((ClassSummary c) => c.teacherId == teacherId)
        .toList(growable: false);
  }

  @override
  Stream<ClassSummary?> watchClassById(String classId) async* {
    yield await getClassById(classId);
    await for (final _ in _store.updates.stream) {
      yield await getClassById(classId);
    }
  }

  @override
  Future<ClassSummary?> getClassById(String classId) async {
    if (simulatedLatency > Duration.zero) {
      await Future<void>.delayed(simulatedLatency);
    }
    for (final ClassSummary item in _store.classes) {
      if (item.id == classId) return item;
    }
    return null;
  }

  @override
  Future<ClassSummary?> findClassByJoinCode(String joinCode) async {
    final String normalized = joinCode.trim().toUpperCase();
    for (final ClassSummary item in _store.classes) {
      if (item.joinCode.toUpperCase() == normalized && item.isActive) {
        return item;
      }
    }
    return null;
  }

  @override
  Future<ClassSummary> createClass({
    required AuthUser teacher,
    required String courseCode,
    required String courseName,
    required String section,
  }) async {
    if (simulatedLatency > Duration.zero) {
      await Future<void>.delayed(simulatedLatency);
    }

    final String normalizedCode = courseCode.trim().toUpperCase();
    final String normalizedName = courseName.trim();
    final String normalizedSection = section.trim();
    final String joinCode = _store.generateNextJoinCode();

    final ClassSummary created = ClassSummary(
      id: 'class_${DateTime.now().microsecondsSinceEpoch}',
      courseCode: normalizedCode,
      courseName: normalizedName,
      section: normalizedSection,
      description: normalizedSection,
      joinCode: joinCode,
      enrolledCount: 0,
      isActive: true,
      hasActiveSession: false,
      teacherId: teacher.uid,
      teacherName: teacher.fullName,
      teacherAcademicId: teacher.academicId,
      createdAt: DateTime.now(),
    );

    _store.classes.insert(0, created);
    _store.notifyChanged();
    return created;
  }
}
