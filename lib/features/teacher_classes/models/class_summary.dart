import '../../../core/utils/firestore_helpers.dart';

/// Summary model matching the Firestore `classes/{classId}` schema.
class ClassSummary {
  final String id;
  final String courseCode;
  final String courseName;
  final String section;
  final String description;
  final String joinCode;
  final int enrolledCount;
  final bool isActive;
  final bool hasActiveSession;
  final String? activeSessionId;
  final DateTime? activeSessionExpiry;
  final Duration? activeSessionRemaining;
  final String teacherId;
  final String teacherName;
  final String teacherAcademicId;
  final DateTime? createdAt;

  const ClassSummary({
    required this.id,
    required this.courseCode,
    required this.courseName,
    required this.section,
    this.description = '',
    required this.joinCode,
    required this.enrolledCount,
    this.isActive = true,
    required this.hasActiveSession,
    this.activeSessionId,
    this.activeSessionExpiry,
    this.activeSessionRemaining,
    required this.teacherId,
    required this.teacherName,
    required this.teacherAcademicId,
    this.createdAt,
  });

  String get displayTitle => '$courseCode · $courseName';

  String get subtitle => '$section · Join Code: $joinCode';

  String get enrolledCountLabel => '$enrolledCount students';

  /// Returns `true` while an active session has time remaining relative to now.
  bool get isSessionCurrentlyActive {
    if (!hasActiveSession) return false;
    if (activeSessionRemaining != null) {
      return activeSessionRemaining! > Duration.zero;
    }
    if (activeSessionExpiry != null) {
      return activeSessionExpiry!.isAfter(DateTime.now());
    }
    return true;
  }

  /// Formats active remaining time as `MM:SS` with zero padding (e.g. `01:18`).
  String? get formattedRemainingTime {
    if (!isSessionCurrentlyActive) return null;
    final Duration? remaining = _resolvedRemaining();
    if (remaining == null) return null;
    final int totalSeconds = remaining.inMilliseconds <= 0
        ? 0
        : (remaining.inMilliseconds + 999) ~/ 1000;
    final int minutes = totalSeconds ~/ 60;
    final int seconds = totalSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  Duration? _resolvedRemaining() {
    if (activeSessionRemaining != null) return activeSessionRemaining;
    if (activeSessionExpiry != null) {
      final Duration diff = activeSessionExpiry!.difference(DateTime.now());
      return diff.isNegative ? Duration.zero : diff;
    }
    return null;
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'classId': id,
      'courseCode': courseCode,
      'name': courseName,
      'description': description.isNotEmpty ? description : section,
      'section': section,
      'joinCode': joinCode,
      'enrolledCount': enrolledCount,
      'isActive': isActive,
      'hasActiveSession': hasActiveSession,
      'activeSessionId': activeSessionId,
      if (activeSessionExpiry != null)
        'activeSessionExpiry': activeSessionExpiry!.toIso8601String(),
      'activeSessionRemainingSeconds': activeSessionRemaining?.inSeconds,
      'teacherId': teacherId,
      'teacherName': teacherName,
      'teacherAcademicId': teacherAcademicId,
      if (createdAt != null) 'createdAt': createdAt!.toIso8601String(),
    };
  }

  factory ClassSummary.fromMap(Map<String, dynamic> map, {String? documentId}) {
    final int? remainingSeconds = map['activeSessionRemainingSeconds'] as int?;
    final DateTime? expiry = parseFirestoreDateTime(map['activeSessionExpiry']);
    final String? sessionId = map['activeSessionId'] as String?;
    final bool activeFlag =
        map['hasActiveSession'] as bool? ??
        (sessionId != null &&
            (expiry == null || expiry.isAfter(DateTime.now())));
    final String resolvedSection =
        map['section'] as String? ?? map['description'] as String? ?? '';

    return ClassSummary(
      id: documentId ?? map['classId'] as String? ?? map['id'] as String? ?? '',
      courseCode: map['courseCode'] as String? ?? '',
      courseName:
          map['name'] as String? ?? map['courseName'] as String? ?? '',
      section: resolvedSection,
      description: map['description'] as String? ?? resolvedSection,
      joinCode: map['joinCode'] as String? ?? '',
      enrolledCount: (map['enrolledCount'] as num?)?.toInt() ?? 0,
      isActive: map['isActive'] as bool? ?? true,
      hasActiveSession: activeFlag,
      activeSessionId: sessionId,
      activeSessionExpiry: expiry,
      activeSessionRemaining: remainingSeconds != null
          ? Duration(seconds: remainingSeconds)
          : null,
      teacherId: map['teacherId'] as String? ?? '',
      teacherName: map['teacherName'] as String? ?? '',
      teacherAcademicId: map['teacherAcademicId'] as String? ?? '',
      createdAt: parseFirestoreDateTime(map['createdAt']),
    );
  }

  ClassSummary copyWith({
    String? id,
    String? courseCode,
    String? courseName,
    String? section,
    String? description,
    String? joinCode,
    int? enrolledCount,
    bool? isActive,
    bool? hasActiveSession,
    String? activeSessionId,
    DateTime? activeSessionExpiry,
    Duration? activeSessionRemaining,
    String? teacherId,
    String? teacherName,
    String? teacherAcademicId,
    DateTime? createdAt,
  }) {
    return ClassSummary(
      id: id ?? this.id,
      courseCode: courseCode ?? this.courseCode,
      courseName: courseName ?? this.courseName,
      section: section ?? this.section,
      description: description ?? this.description,
      joinCode: joinCode ?? this.joinCode,
      enrolledCount: enrolledCount ?? this.enrolledCount,
      isActive: isActive ?? this.isActive,
      hasActiveSession: hasActiveSession ?? this.hasActiveSession,
      activeSessionId: activeSessionId ?? this.activeSessionId,
      activeSessionExpiry: activeSessionExpiry ?? this.activeSessionExpiry,
      activeSessionRemaining:
          activeSessionRemaining ?? this.activeSessionRemaining,
      teacherId: teacherId ?? this.teacherId,
      teacherName: teacherName ?? this.teacherName,
      teacherAcademicId: teacherAcademicId ?? this.teacherAcademicId,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
