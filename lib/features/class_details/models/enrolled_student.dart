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
  final String fullName;
  final String studentId;
  final int attendancePercent;
  final EnrollmentStatus status;
  final DateTime? enrolledAt;

  const EnrolledStudent({
    required this.id,
    this.classId = '',
    required this.fullName,
    required this.studentId,
    required this.attendancePercent,
    this.status = EnrollmentStatus.active,
    this.enrolledAt,
  });

  String get attendanceLabel => '$attendancePercent% attendance';

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'enrollmentId': id,
      'classId': classId,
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
    return EnrolledStudent(
      id:
          documentId ??
          map['enrollmentId'] as String? ??
          map['id'] as String? ??
          '',
      classId: map['classId'] as String? ?? '',
      fullName:
          map['studentName'] as String? ?? map['fullName'] as String? ?? '',
      studentId:
          map['studentAcademicId'] as String? ??
          map['studentId'] as String? ??
          '',
      attendancePercent: (map['attendancePercent'] as num?)?.toInt() ?? 100,
      status: EnrollmentStatus.fromStorage(map['status'] as String?),
      enrolledAt: parseFirestoreDateTime(map['enrolledAt']),
    );
  }
}
