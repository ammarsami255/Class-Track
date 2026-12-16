import '../../../core/utils/firestore_helpers.dart';
import 'geo_point_data.dart';

enum AttendanceRecordStatus {
  present,
  rejected,
  absent;

  static AttendanceRecordStatus fromStorage(String? value) {
    return switch (value) {
      'present' => AttendanceRecordStatus.present,
      'rejected' => AttendanceRecordStatus.rejected,
      _ => AttendanceRecordStatus.absent,
    };
  }
}

/// Firestore `attendance_records/{sessionId}_{studentId}` document model.
class AttendanceRecord {
  final String recordId;
  final String sessionId;
  final String classId;
  final String teacherId;
  final String studentId;
  final String studentName;
  final String studentAcademicId;
  final DateTime timestamp;
  final GeoPointData studentLocation;
  final double distance;
  final AttendanceRecordStatus status;
  final int? quizScore;
  final int? quizTotal;

  const AttendanceRecord({
    required this.recordId,
    required this.sessionId,
    required this.classId,
    required this.teacherId,
    required this.studentId,
    required this.studentName,
    required this.studentAcademicId,
    required this.timestamp,
    required this.studentLocation,
    required this.distance,
    required this.status,
    this.quizScore,
    this.quizTotal,
  });

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'recordId': recordId,
      'sessionId': sessionId,
      'classId': classId,
      'teacherId': teacherId,
      'studentId': studentId,
      'studentName': studentName,
      'studentAcademicId': studentAcademicId,
      'timestamp': timestamp.toIso8601String(),
      'studentLocation': studentLocation.toMap(),
      'distance': distance,
      'status': status.name,
      if (quizScore != null) 'quizScore': quizScore,
      if (quizTotal != null) 'quizTotal': quizTotal,
    };
  }

  factory AttendanceRecord.fromMap(
    Map<String, dynamic> map, {
    String? documentId,
  }) {
    final Map<String, dynamic> locationMap =
        (map['studentLocation'] as Map<dynamic, dynamic>? ?? <dynamic, dynamic>{})
            .cast<String, dynamic>();
    return AttendanceRecord(
      recordId: documentId ?? map['recordId'] as String? ?? '',
      sessionId: map['sessionId'] as String? ?? '',
      classId: map['classId'] as String? ?? '',
      teacherId: map['teacherId'] as String? ?? '',
      studentId: map['studentId'] as String? ?? '',
      studentName: map['studentName'] as String? ?? '',
      studentAcademicId: map['studentAcademicId'] as String? ?? '',
      timestamp: parseFirestoreDateTime(map['timestamp']) ?? DateTime.now(),
      studentLocation: GeoPointData.fromMap(locationMap),
      distance: (map['distance'] as num?)?.toDouble() ?? 0.0,
      status: AttendanceRecordStatus.fromStorage(map['status'] as String?),
      quizScore: (map['quizScore'] as num?)?.toInt(),
      quizTotal: (map['quizTotal'] as num?)?.toInt(),
    );
  }
}
