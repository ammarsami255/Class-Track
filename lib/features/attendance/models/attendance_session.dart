import '../../../core/utils/firestore_helpers.dart';
import 'geo_point_data.dart';

enum AttendanceSessionMode {
  locationPunchIn,
  locationRestrictedQuiz;

  String get storageValue => switch (this) {
    AttendanceSessionMode.locationPunchIn => 'location_punch_in',
    AttendanceSessionMode.locationRestrictedQuiz => 'location_restricted_quiz',
  };

  static AttendanceSessionMode fromStorage(String? value) {
    return value == 'location_restricted_quiz'
        ? AttendanceSessionMode.locationRestrictedQuiz
        : AttendanceSessionMode.locationPunchIn;
  }
}

enum AttendanceSessionStatus {
  active,
  closed,
  expired;

  static AttendanceSessionStatus fromStorage(String? value) {
    return switch (value) {
      'closed' => AttendanceSessionStatus.closed,
      'expired' => AttendanceSessionStatus.expired,
      _ => AttendanceSessionStatus.active,
    };
  }
}

/// Firestore `attendance_sessions/{sessionId}` document model.
class AttendanceSession {
  final String sessionId;
  final String classId;
  final String teacherId;
  final AttendanceSessionMode mode;
  final GeoPointData teacherLocation;
  final double allowedRadius;
  final DateTime startTime;
  final DateTime expiryTime;
  final AttendanceSessionStatus status;
  final String? quizId;

  const AttendanceSession({
    required this.sessionId,
    required this.classId,
    required this.teacherId,
    required this.mode,
    required this.teacherLocation,
    required this.allowedRadius,
    required this.startTime,
    required this.expiryTime,
    required this.status,
    this.quizId,
  });

  bool get isActiveNow =>
      status == AttendanceSessionStatus.active &&
      DateTime.now().isBefore(expiryTime);

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'sessionId': sessionId,
      'classId': classId,
      'teacherId': teacherId,
      'mode': mode.storageValue,
      'teacherLocation': teacherLocation.toMap(),
      'allowedRadius': allowedRadius,
      'startTime': startTime.toIso8601String(),
      'expiryTime': expiryTime.toIso8601String(),
      'status': status.name,
      if (quizId != null) 'quizId': quizId,
    };
  }

  factory AttendanceSession.fromMap(
    Map<String, dynamic> map, {
    String? documentId,
  }) {
    final Map<String, dynamic> locationMap =
        (map['teacherLocation'] as Map<dynamic, dynamic>? ?? <dynamic, dynamic>{})
            .cast<String, dynamic>();
    return AttendanceSession(
      sessionId: documentId ?? map['sessionId'] as String? ?? '',
      classId: map['classId'] as String? ?? '',
      teacherId: map['teacherId'] as String? ?? '',
      mode: AttendanceSessionMode.fromStorage(map['mode'] as String?),
      teacherLocation: GeoPointData.fromMap(locationMap),
      allowedRadius: (map['allowedRadius'] as num?)?.toDouble() ?? 50.0,
      startTime: parseFirestoreDateTime(map['startTime']) ?? DateTime.now(),
      expiryTime: parseFirestoreDateTime(map['expiryTime']) ?? DateTime.now(),
      status: AttendanceSessionStatus.fromStorage(map['status'] as String?),
      quizId: map['quizId'] as String?,
    );
  }
}
