import '../../../core/utils/firestore_helpers.dart';

/// Enrollment status for a student in a class.
enum EnrollmentStatus {
  active,
  dropped;

  static EnrollmentStatus fromStorage(String? value) {
    return value == 'dropped'
        ? EnrollmentStatus.dropped
        : EnrollmentStatus.active;
  }
}

/// Enrolled student entry matching the Firestore `enrollments/{classId}_{studentId}` schema.
class EnrolledStudent {
  final String id;
  final String classId;
  final String? userId;
  final String fullName;
  final String studentId;
  final int attendancePercent;
  final EnrollmentStatus status;
  final DateTime? enrolledAt;

  const EnrolledStudent({
    required this.id,
    this.classId = '',
    this.userId,
    required this.fullName,
    required this.studentId,
    required this.attendancePercent,
    this.status = EnrollmentStatus.active,
    this.enrolledAt,
  });

  String get attendanceLabel => '$attendancePercent% attendance';

  /// Matches a Firebase Auth UID across composite `classId_uid` doc IDs, `userId`, and legacy mock IDs.
  bool matchesUid(String uid) {
    if (uid.isEmpty) return false;
    if (userId != null && userId!.isNotEmpty) {
      return userId == uid;
    }
    if (id == uid) return true;
    if (classId.isNotEmpty && id == '${classId}_$uid') return true;
    return id.endsWith('_$uid');
  }

  EnrolledStudent copyWith({
    String? id,
    String? classId,
    String? userId,
    String? fullName,
    String? studentId,
    int? attendancePercent,
    EnrollmentStatus? status,
    DateTime? enrolledAt,
  }) {
    return EnrolledStudent(
      id: id ?? this.id,
      classId: classId ?? this.classId,
      userId: userId ?? this.userId,
      fullName: fullName ?? this.fullName,
      studentId: studentId ?? this.studentId,
      attendancePercent: attendancePercent ?? this.attendancePercent,
      status: status ?? this.status,
      enrolledAt: enrolledAt ?? this.enrolledAt,
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'enrollmentId': id,
      'classId': classId,
      if (userId != null && userId!.isNotEmpty) 'studentId': userId,
      'studentName': fullName,
      'studentAcademicId': studentId,
      'attendancePercent': attendancePercent,
      'status': status.name,
      if (enrolledAt != null) 'enrolledAt': enrolledAt!.toIso8601String(),
    };
  }

  factory EnrolledStudent.fromMap(
    Map<String, dynamic> map, {
    String? documentId,
  }) {
    final String? rawUid = map['studentId'] as String?;
    final String academicId =
        map['studentAcademicId'] as String? ?? rawUid ?? '';
    return EnrolledStudent(
      id:
          documentId ??
          map['enrollmentId'] as String? ??
          map['id'] as String? ??
          '',
      classId: map['classId'] as String? ?? '',
      userId: rawUid,
      fullName:
          map['studentName'] as String? ?? map['fullName'] as String? ?? '',
      studentId: academicId,
      attendancePercent: (map['attendancePercent'] as num?)?.toInt() ?? 100,
      status: EnrollmentStatus.fromStorage(map['status'] as String?),
      enrolledAt: parseFirestoreDateTime(map['enrolledAt']),
    );
  }
}
