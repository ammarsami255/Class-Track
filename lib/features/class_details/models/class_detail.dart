import '../../teacher_classes/models/class_summary.dart';
import 'enrolled_student.dart';

/// Full detail model for a class, combining class metadata, join/QR payload, and enrolled students.
class ClassDetail {
  final ClassSummary summary;
  final List<EnrolledStudent> enrolledStudents;

  const ClassDetail({
    required this.summary,
    required this.enrolledStudents,
  });

  String get qrPayload => summary.joinCode;

  String get shareMessage =>
      'Join ${summary.displayTitle} (${summary.section}) on ClassTrack using code: ${summary.joinCode}';

  String get sectionAndCountLabel =>
      '${summary.section} · ${summary.enrolledCount} Enrolled Students';

  String get totalLabel => '${summary.enrolledCount} total';

  String get teacherHeaderLabel =>
      '${summary.teacherName} · ${summary.teacherAcademicId}';
}
